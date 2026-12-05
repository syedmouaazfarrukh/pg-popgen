/*
 * genetic_distance.c -- genetic_distance(genotype, genotype) aggregate.
 *
 * Owner: Luqman.
 *
 * Distance = sum(|g1 - g2|) / (2 * N) where N is the number of positions
 * at which both g1 and g2 are known (not ?). Walks runs, never positions.
 */
#include "postgres.h"
#include "fmgr.h"
#include "utils/memutils.h"
#include "libpq/pqformat.h"
#include "varatt.h"

#include "aggregates.h"
#include "region.h"
#include "genotype.h"

/* État : juste 2 accumulateurs. */
typedef struct DistanceState
{
	int64	numerator;	/* somme des |g1 - g2| sur positions connues des 2 côtés */
	int64	count;		/* nombre de positions connues des 2 côtés */
} DistanceState;

/*
 * genetic_distance_trans(state internal, g1 genotype, g2 genotype) -> internal
 */
PG_FUNCTION_INFO_V1(genetic_distance_trans);
Datum
genetic_distance_trans(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	DistanceState  *state;
	Genotype	   *g1, *g2;
	GenomicRegion	r1, r2;
	GenotypeIter	it1, it2;
	int32			off1, off2, val1, val2, len1, len2;
	int32			rem1 = 0, rem2 = 0;
	int32			pos = 0, total_len;

	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "genetic_distance_trans must be called in an aggregate context");

	// ← Un des 2 génotypes est NULL : on renvoie l'état tel quel
	if (PG_ARGISNULL(1) || PG_ARGISNULL(2))
	{
		if (PG_ARGISNULL(0))
			PG_RETURN_NULL();
		PG_RETURN_POINTER(PG_GETARG_POINTER(0));
	}

	g1 = PG_GETARG_GENOTYPE_P(1);
	g2 = PG_GETARG_GENOTYPE_P(2);
	genotype_region(g1, &r1);
	genotype_region(g2, &r2);

	// ← Les 2 génotypes doivent couvrir la même région
	if (!region_equals(&r1, &r2))
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("genetic_distance: both genotypes must cover the same region")));

	// ← 1re ligne : créer l'état à zéro
	if (PG_ARGISNULL(0))
	{
		MemoryContext oldctx = MemoryContextSwitchTo(aggctx);
		state = (DistanceState *) palloc0(sizeof(DistanceState));
		MemoryContextSwitchTo(oldctx);
	}
	else
	{
		state = (DistanceState *) PG_GETARG_POINTER(0);
	}

	// ← Parcours parallèle des 2 flux de runs
	total_len = genotype_length(g1);
	genotype_iter_init(&it1, g1);
	genotype_iter_init(&it2, g2);

	while (pos < total_len)
	{
		int32 overlap;

		// ← Épuisé d'un côté ? Fetch le prochain run
		if (rem1 == 0)
		{
			genotype_iter_next(&it1, &off1, &val1, &len1);
			rem1 = len1;
		}
		if (rem2 == 0)
		{
			genotype_iter_next(&it2, &off2, &val2, &len2);
			rem2 = len2;
		}

		overlap = rem1 < rem2 ? rem1 : rem2;

		// ← Compte seulement si les 2 valeurs sont connues
		if (val1 != GENOTYPE_UNKNOWN && val2 != GENOTYPE_UNKNOWN)
		{
			int32 diff = val1 - val2;
			if (diff < 0) diff = -diff;
			state->count     += overlap;
			state->numerator += (int64) overlap * diff;
		}

		rem1 -= overlap;
		rem2 -= overlap;
		pos  += overlap;
	}

	PG_RETURN_POINTER(state);
}

/*
 * genetic_distance_final(state internal) -> float8
 *
 * numerator / (2 * count), ou NULL si aucune position connue des 2 côtés.
 */
PG_FUNCTION_INFO_V1(genetic_distance_final);
Datum
genetic_distance_final(PG_FUNCTION_ARGS)
{
	DistanceState *state;

	if (PG_ARGISNULL(0))
		PG_RETURN_NULL();

	state = (DistanceState *) PG_GETARG_POINTER(0);

	if (state->count == 0)
		PG_RETURN_NULL();

	PG_RETURN_FLOAT8((double) state->numerator / (2.0 * (double) state->count));
}

/*
 * genetic_distance_combine(s1 internal, s2 internal) -> internal
 * Addition des 2 accumulateurs.
 */
PG_FUNCTION_INFO_V1(genetic_distance_combine);
Datum
genetic_distance_combine(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	DistanceState  *s1, *s2;

	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "genetic_distance_combine must be called in an aggregate context");

	// ← s2 vide → renvoie s1 tel quel (peut être NULL)
	if (PG_ARGISNULL(1))
	{
		if (PG_ARGISNULL(0))
			PG_RETURN_NULL();
		PG_RETURN_POINTER(PG_GETARG_POINTER(0));
	}

	s2 = (DistanceState *) PG_GETARG_POINTER(1);

	// ← s1 vide → copie s2 dans notre sac mémoire
	if (PG_ARGISNULL(0))
	{
		MemoryContext oldctx = MemoryContextSwitchTo(aggctx);
		s1 = (DistanceState *) palloc(sizeof(DistanceState));
		*s1 = *s2;
		MemoryContextSwitchTo(oldctx);
		PG_RETURN_POINTER(s1);
	}

	// ← Les 2 existent : on additionne
	s1 = (DistanceState *) PG_GETARG_POINTER(0);
	s1->numerator += s2->numerator;
	s1->count     += s2->count;
	PG_RETURN_POINTER(s1);
}

/*
 * genetic_distance_serialize(state internal) -> bytea
 */
PG_FUNCTION_INFO_V1(genetic_distance_serialize);
Datum
genetic_distance_serialize(PG_FUNCTION_ARGS)
{
	DistanceState  *state = (DistanceState *) PG_GETARG_POINTER(0);
	StringInfoData	buf;

	pq_begintypsend(&buf);
	pq_sendint64(&buf, state->numerator);
	pq_sendint64(&buf, state->count);
	PG_RETURN_BYTEA_P(pq_endtypsend(&buf));
}

/*
 * genetic_distance_deserialize(bytes bytea, dummy internal) -> internal
 */
PG_FUNCTION_INFO_V1(genetic_distance_deserialize);
Datum
genetic_distance_deserialize(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	MemoryContext	oldctx;
	DistanceState  *state;
	bytea		   *sstate;
	StringInfoData	buf;
	int64			numerator, count;

	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "genetic_distance_deserialize must be called in an aggregate context");

	sstate = PG_GETARG_BYTEA_P(0);
	initStringInfo(&buf);
	appendBinaryStringInfo(&buf, VARDATA(sstate), VARSIZE(sstate) - VARHDRSZ);

	numerator = pq_getmsgint64(&buf);
	count     = pq_getmsgint64(&buf);
	pq_getmsgend(&buf);
	pfree(buf.data);

	oldctx = MemoryContextSwitchTo(aggctx);
	state = (DistanceState *) palloc(sizeof(DistanceState));
	state->numerator = numerator;
	state->count     = count;
	MemoryContextSwitchTo(oldctx);

	PG_RETURN_POINTER(state);
}