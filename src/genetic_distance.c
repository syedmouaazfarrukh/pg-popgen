/* genetic_distance(genotype, genotype) aggregate.
 * Distance = sum(|g1 - g2|) / (2 * N) where N is the number of positions at
 * which both g1 and g2 are known (not ?). Walks runs, never positions.
 */
#include "postgres.h"
#include "fmgr.h"
#include "utils/memutils.h"
#include "libpq/pqformat.h"
#include "varatt.h"

#include "aggregates.h"
#include "region.h"
#include "genotype.h"

/* State: numerator accumulates |g1 - g2| and count the jointly-known positions. */
typedef struct DistanceState
{
	int64	numerator;
	int64	count;
} DistanceState;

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

	/* Aggregate context check */
	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "genetic_distance_trans must be called in an aggregate context");

	/* NULL input: keep state unchanged */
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

	/* Both genotypes must cover the same region */
	if (!region_equals(&r1, &r2))
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("genetic_distance: both genotypes must cover the same region")));

	if (PG_ARGISNULL(0))
	{
		/* First row: allocate state in aggregate context */
		MemoryContext oldctx = MemoryContextSwitchTo(aggctx);
		state = (DistanceState *) palloc0(sizeof(DistanceState));
		MemoryContextSwitchTo(oldctx);
	}
	else
	{
		state = (DistanceState *) PG_GETARG_POINTER(0);
	}

	/* Walk the two run streams in lockstep, processing overlaps */
	total_len = genotype_length(g1);
	genotype_iter_init(&it1, g1);
	genotype_iter_init(&it2, g2);

	while (pos < total_len)
	{
		int32 overlap;

		/* Fetch next run on the exhausted side */
		if (rem1 == 0)
		{
			if (!genotype_iter_next(&it1, &off1, &val1, &len1))
				elog(ERROR, "genetic_distance: first genotype runs end before its region");
			rem1 = len1;
		}
		if (rem2 == 0)
		{
			if (!genotype_iter_next(&it2, &off2, &val2, &len2))
				elog(ERROR, "genetic_distance: second genotype runs end before its region");
			rem2 = len2;
		}

		overlap = rem1 < rem2 ? rem1 : rem2;

		/* Accumulate only where both values are known */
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

PG_FUNCTION_INFO_V1(genetic_distance_final);
Datum
genetic_distance_final(PG_FUNCTION_ARGS)
{
	DistanceState *state;

	if (PG_ARGISNULL(0))
		PG_RETURN_NULL();

	state = (DistanceState *) PG_GETARG_POINTER(0);

	/* No jointly-known position: distance is undefined */
	if (state->count == 0)
		PG_RETURN_NULL();

	PG_RETURN_FLOAT8((double) state->numerator / (2.0 * (double) state->count));
}

PG_FUNCTION_INFO_V1(genetic_distance_combine);
Datum
genetic_distance_combine(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	DistanceState  *s1, *s2;

	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "genetic_distance_combine must be called in an aggregate context");

	/* s2 NULL: keep s1 */
	if (PG_ARGISNULL(1))
	{
		if (PG_ARGISNULL(0))
			PG_RETURN_NULL();
		PG_RETURN_POINTER(PG_GETARG_POINTER(0));
	}

	s2 = (DistanceState *) PG_GETARG_POINTER(1);

	if (PG_ARGISNULL(0))
	{
		/* Deep copy s2 into our context */
		MemoryContext oldctx = MemoryContextSwitchTo(aggctx);
		s1 = (DistanceState *) palloc(sizeof(DistanceState));
		*s1 = *s2;
		MemoryContextSwitchTo(oldctx);
		PG_RETURN_POINTER(s1);
	}

	/* Both present: sum the accumulators */
	s1 = (DistanceState *) PG_GETARG_POINTER(0);
	s1->numerator += s2->numerator;
	s1->count     += s2->count;
	PG_RETURN_POINTER(s1);
}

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

	/* Read 2 int64 accumulators */
	numerator = pq_getmsgint64(&buf);
	count     = pq_getmsgint64(&buf);
	pq_getmsgend(&buf);
	pfree(buf.data);

	/* Allocate state in aggregate context */
	oldctx = MemoryContextSwitchTo(aggctx);
	state = (DistanceState *) palloc(sizeof(DistanceState));
	state->numerator = numerator;
	state->count     = count;
	MemoryContextSwitchTo(oldctx);

	PG_RETURN_POINTER(state);
}
