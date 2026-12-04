/*
 * reference.c -- the reference(dna) aggregate: most common letter per position.
 *
 * Owner: Luqman.
 */
#include "postgres.h"
#include "fmgr.h"
#include "utils/builtins.h"
#include "utils/memutils.h"
#include "libpq/pqformat.h"
#include "varatt.h"
#include "aggregates.h"
#include "region.h"
#include "dna.h"

/* ---------- Petit "hello" gardé pour sanity check ---------- */
PG_FUNCTION_INFO_V1(reference_hello);
Datum
reference_hello(PG_FUNCTION_ARGS)
{
	PG_RETURN_TEXT_P(cstring_to_text("hello from Luqman's reference skeleton"));
}

/* ---------- L'agrégat reference ---------- */

/* La "feuille de dépouillement" : région + tableau de compteurs. */
typedef struct ReferenceState
{
	GenomicRegion	region;		// chrom + start + end, figée à la 1re ligne
	int32			length;		// nombre de positions (= region.end - region.start + 1)
	uint32		   *counts;		// tableau de length*4 entiers : counts[pos*4 + code]
} ReferenceState;

/*
 * reference_trans(state internal, s dna) -> state internal
 *
 * Appelée par PostgreSQL pour chaque ligne du groupe.
 */
PG_FUNCTION_INFO_V1(reference_trans);
Datum
reference_trans(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	ReferenceState *state;
	Dna			   *d;
	GenomicRegion	r;
	DnaIter			it;
	int32			i, len;

	// ← Vérification de sécurité + récupération du "sac mémoire" agrégat
	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "reference_trans must be called in an aggregate context");

	// ← Cas trivial : la séquence est NULL, on renvoie l'état tel quel
	if (PG_ARGISNULL(1))
	{
		if (PG_ARGISNULL(0))
			PG_RETURN_NULL();
		PG_RETURN_POINTER(PG_GETARG_POINTER(0));
	}

	// ← On récupère la séquence d'entrée + sa région + sa longueur
	d = PG_GETARG_DNA_P(1);
	dna_region(d, &r);
	len = dna_length(d);

	if (PG_ARGISNULL(0))
	{
		// ← Cas 1 : 1re ligne, on crée l'état dans le "sac mémoire" agrégat
		MemoryContext oldctx = MemoryContextSwitchTo(aggctx);
		state = (ReferenceState *) palloc0(sizeof(ReferenceState));
		state->region = r;								// on fige la région
		state->length = len;
		state->counts = (uint32 *) palloc0(((Size) len) * 4 * sizeof(uint32));
		MemoryContextSwitchTo(oldctx);
	}
	else
	{
		// ← Cas 2 : ligne suivante, on récupère l'état existant
		state = (ReferenceState *) PG_GETARG_POINTER(0);
		// ← ... et on vérifie que la région est identique
		if (!region_equals(&state->region, &r))
			ereport(ERROR,
					(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
					 errmsg("reference(dna): all input copies must cover the same region")));
	}

	// ← Partie "métier" : on parcourt la séquence et on compte
	dna_iter_init(&it, d);
	for (i = 0; i < len; i++)
	{
		int code = dna_iter_next(&it);		// 0=A, 1=C, 2=G, 3=T, 4=N
		if (code != DNA_N)					// les N ne votent pas
			state->counts[((Size) i) * 4 + code]++;
	}

	PG_RETURN_POINTER(state);
}

/*
 * reference_final(state internal) -> dna
 *
 * Appelée une fois à la fin. Choisit la lettre gagnante à chaque position
 * et construit la séquence dna finale.
 */
PG_FUNCTION_INFO_V1(reference_final);
Datum
reference_final(PG_FUNCTION_ARGS)
{
	ReferenceState *state;
	uint8		   *codes;
	Dna			   *result;
	int32			i;

	// ← Aucune ligne n'a été vue dans ce groupe
	if (PG_ARGISNULL(0))
		PG_RETURN_NULL();

	state = (ReferenceState *) PG_GETARG_POINTER(0);

	// ← Tableau temporaire de la lettre gagnante à chaque position
	codes = (uint8 *) palloc(state->length);

	for (i = 0; i < state->length; i++)
	{
		uint32	   *c = &state->counts[((Size) i) * 4];
		uint32		best = c[DNA_A];
		int			bestcode = DNA_A;

		// ← Compare dans l'ordre C, G, T ; remplace seulement si STRICTEMENT >
		//   donc en cas d'égalité, A reste champion (puis C, puis G, puis T)
		if (c[DNA_C] > best) { best = c[DNA_C]; bestcode = DNA_C; }
		if (c[DNA_G] > best) { best = c[DNA_G]; bestcode = DNA_G; }
		if (c[DNA_T] > best) { best = c[DNA_T]; bestcode = DNA_T; }

		// ← 0+0+0+0 = aucune copie n'a pu être lue → N
		if (best == 0)
			bestcode = DNA_N;

		codes[i] = (uint8) bestcode;
	}

	// ← Utilise le builder de YANIS pour fabriquer le dna résultat
	result = dna_from_codes(&state->region, codes);
	pfree(codes);
	PG_RETURN_DNA_P(result);
}

/*
 * reference_combine(state1 internal, state2 internal) -> internal
 *
 * Appelée pour fusionner 2 états partiels (plan parallèle). Pour reference,
 * c'est juste l'addition des compteurs case par case.
 */
PG_FUNCTION_INFO_V1(reference_combine);
Datum
reference_combine(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	ReferenceState *s1, *s2;
	Size			n;
	Size			i;

	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "reference_combine must be called in an aggregate context");

	// ← Cas simple : s2 est NULL → on renvoie s1 (NULL ou pas)
	if (PG_ARGISNULL(1))
	{
		if (PG_ARGISNULL(0))
			PG_RETURN_NULL();
		PG_RETURN_POINTER(PG_GETARG_POINTER(0));
	}

	s2 = (ReferenceState *) PG_GETARG_POINTER(1);

	if (PG_ARGISNULL(0))
	{
		// ← s1 est NULL : on fait une copie profonde de s2 dans NOTRE sac mémoire
		MemoryContext	oldctx = MemoryContextSwitchTo(aggctx);

		s1 = (ReferenceState *) palloc0(sizeof(ReferenceState));
		s1->region = s2->region;
		s1->length = s2->length;
		s1->counts = (uint32 *) palloc(((Size) s1->length) * 4 * sizeof(uint32));
		memcpy(s1->counts, s2->counts, ((Size) s1->length) * 4 * sizeof(uint32));

		MemoryContextSwitchTo(oldctx);
		PG_RETURN_POINTER(s1);
	}

	// ← Cas normal : les 2 états existent
	s1 = (ReferenceState *) PG_GETARG_POINTER(0);

	if (!region_equals(&s1->region, &s2->region))
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("reference(dna): combine saw two states with different regions")));

	// ← Addition case par case
	n = ((Size) s1->length) * 4;
	for (i = 0; i < n; i++)
		s1->counts[i] += s2->counts[i];

	PG_RETURN_POINTER(s1);
}

/*
 * reference_serialize(state internal) -> bytea
 *
 * Convertit l'état C en octets, pour envoyer à un autre worker.
 */
PG_FUNCTION_INFO_V1(reference_serialize);
Datum
reference_serialize(PG_FUNCTION_ARGS)
{
	ReferenceState *state;
	StringInfoData	buf;

	state = (ReferenceState *) PG_GETARG_POINTER(0);

	pq_begintypsend(&buf);
	pq_sendint32(&buf, state->region.chrom);
	pq_sendint32(&buf, state->region.start);
	pq_sendint32(&buf, state->region.end);
	pq_sendint32(&buf, state->length);
	pq_sendbytes(&buf, (char *) state->counts,
				 ((Size) state->length) * 4 * sizeof(uint32));

	PG_RETURN_BYTEA_P(pq_endtypsend(&buf));
}

/*
 * reference_deserialize(bytes bytea, dummy internal) -> internal
 *
 * Lit les octets et reconstruit un ReferenceState dans le sac mémoire agrégat.
 */
PG_FUNCTION_INFO_V1(reference_deserialize);
Datum
reference_deserialize(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	MemoryContext	oldctx;
	ReferenceState *state;
	bytea		   *sstate;
	StringInfoData	buf;
	GenomicRegion	region;
	int32			length;
	Size			countsize;

	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "reference_deserialize must be called in an aggregate context");

	sstate = PG_GETARG_BYTEA_P(0);

	initStringInfo(&buf);
	appendBinaryStringInfo(&buf, VARDATA(sstate), VARSIZE(sstate) - VARHDRSZ);

	// ← On relit l'entête (ne fait aucune allocation mémoire)
	region.chrom = pq_getmsgint(&buf, 4);
	region.start = pq_getmsgint(&buf, 4);
	region.end	 = pq_getmsgint(&buf, 4);
	length		 = pq_getmsgint(&buf, 4);
	countsize	 = ((Size) length) * 4 * sizeof(uint32);

	// ← On alloue l'état dans le sac mémoire agrégat
	oldctx = MemoryContextSwitchTo(aggctx);
	state = (ReferenceState *) palloc0(sizeof(ReferenceState));
	state->region = region;
	state->length = length;
	state->counts = (uint32 *) palloc(countsize);
	MemoryContextSwitchTo(oldctx);

	// ← Puis on copie les compteurs
	memcpy(state->counts, pq_getmsgbytes(&buf, countsize), countsize);

	pq_getmsgend(&buf);
	pfree(buf.data);

	PG_RETURN_POINTER(state);
}