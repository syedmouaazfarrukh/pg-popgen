 // the reference(dna) aggregate: most common letter per position.   
#include "postgres.h"
#include "fmgr.h"
#include "utils/builtins.h"
#include "utils/memutils.h"
#include "libpq/pqformat.h"
#include "varatt.h"

#include "aggregates.h"
#include "region.h"
#include "dna.h"

 //
 // State: the region (fixed from the first input) and four uint32 counts per
 // position, laid out as counts[pos*4 + code] with code in {0=A,1=C,2=G,3=T}.
// A position that stays at 0+0+0+0 means no copy was readable there and
 // reference_final emits N.
   
typedef struct ReferenceState
{
	GenomicRegion	region;
	int32			length;
	uint32		   *counts;
} ReferenceState;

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

	 // Aggregate context check   
	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "reference_trans must be called in an aggregate context");

	 // NULL input: keep state unchanged   
	if (PG_ARGISNULL(1))
	{
		if (PG_ARGISNULL(0))
			PG_RETURN_NULL();
		PG_RETURN_POINTER(PG_GETARG_POINTER(0));
	}

	d = PG_GETARG_DNA_P(1);
	dna_region(d, &r);
	len = dna_length(d);

	if (PG_ARGISNULL(0))
	{
		 // First row: allocate state in aggregate context   
		MemoryContext oldctx = MemoryContextSwitchTo(aggctx);
		state = (ReferenceState *) palloc0(sizeof(ReferenceState));
		state->region = r;
		state->length = len;
		state->counts = (uint32 *) palloc0(((Size) len) * 4 * sizeof(uint32));
		MemoryContextSwitchTo(oldctx);
	}
	else
	{
		state = (ReferenceState *) PG_GETARG_POINTER(0);
		 // Region must match   
		if (!region_equals(&state->region, &r))
			ereport(ERROR,
					(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
					 errmsg("reference(dna): all input copies must cover the same region")));
	}

	 // Count letters per position; N does not vote   
	dna_iter_init(&it, d);
	for (i = 0; i < len; i++)
	{
		int code = dna_iter_next(&it);
		if (code != DNA_N)
			state->counts[((Size) i) * 4 + code]++;
	}

	PG_RETURN_POINTER(state);
}

PG_FUNCTION_INFO_V1(reference_final);
Datum
reference_final(PG_FUNCTION_ARGS)
{
	ReferenceState *state;
	uint8		   *codes;
	Dna			   *result;
	int32			i;

	if (PG_ARGISNULL(0))
		PG_RETURN_NULL();

	state = (ReferenceState *) PG_GETARG_POINTER(0);
	codes = (uint8 *) palloc(state->length);

	 // Winning letter per position; ties A > C > G > T; N if all zero   
	for (i = 0; i < state->length; i++)
	{
		uint32	   *c = &state->counts[((Size) i) * 4];
		uint32		best = c[DNA_A];
		int			bestcode = DNA_A;

		if (c[DNA_C] > best) { best = c[DNA_C]; bestcode = DNA_C; }
		if (c[DNA_G] > best) { best = c[DNA_G]; bestcode = DNA_G; }
		if (c[DNA_T] > best) { best = c[DNA_T]; bestcode = DNA_T; }

		if (best == 0)
			bestcode = DNA_N;

		codes[i] = (uint8) bestcode;
	}

	result = dna_from_codes(&state->region, codes);
	pfree(codes);
	PG_RETURN_DNA_P(result);
}

PG_FUNCTION_INFO_V1(reference_combine);
Datum
reference_combine(PG_FUNCTION_ARGS)
{
	MemoryContext	aggctx;
	ReferenceState *s1, *s2;
	Size			n, i;

	if (!AggCheckCallContext(fcinfo, &aggctx))
		elog(ERROR, "reference_combine must be called in an aggregate context");

	 // s2 NULL: keep s1   
	if (PG_ARGISNULL(1))
	{
		if (PG_ARGISNULL(0))
			PG_RETURN_NULL();
		PG_RETURN_POINTER(PG_GETARG_POINTER(0));
	}

	s2 = (ReferenceState *) PG_GETARG_POINTER(1);

	if (PG_ARGISNULL(0))
	{
		 // Deep copy s2 into our context   
		MemoryContext oldctx = MemoryContextSwitchTo(aggctx);

		s1 = (ReferenceState *) palloc0(sizeof(ReferenceState));
		s1->region = s2->region;
		s1->length = s2->length;
		s1->counts = (uint32 *) palloc(((Size) s1->length) * 4 * sizeof(uint32));
		memcpy(s1->counts, s2->counts, ((Size) s1->length) * 4 * sizeof(uint32));

		MemoryContextSwitchTo(oldctx);
		PG_RETURN_POINTER(s1);
	}

	s1 = (ReferenceState *) PG_GETARG_POINTER(0);

	if (!region_equals(&s1->region, &s2->region))
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("reference(dna): combine saw two states with different regions")));

	 // Add counts cell by cell   
	n = ((Size) s1->length) * 4;
	for (i = 0; i < n; i++)
		s1->counts[i] += s2->counts[i];

	PG_RETURN_POINTER(s1);
}

PG_FUNCTION_INFO_V1(reference_serialize);
Datum
reference_serialize(PG_FUNCTION_ARGS)
{
	ReferenceState *state = (ReferenceState *) PG_GETARG_POINTER(0);
	StringInfoData	buf;

	pq_begintypsend(&buf);
	pq_sendint32(&buf, state->region.chrom);
	pq_sendint32(&buf, state->region.start);
	pq_sendint32(&buf, state->region.end);
	pq_sendint32(&buf, state->length);
	pq_sendbytes(&buf, (char *) state->counts,
				 ((Size) state->length) * 4 * sizeof(uint32));

	PG_RETURN_BYTEA_P(pq_endtypsend(&buf));
}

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

	 // Read header   
	region.chrom = pq_getmsgint(&buf, 4);
	region.start = pq_getmsgint(&buf, 4);
	region.end   = pq_getmsgint(&buf, 4);
	length       = pq_getmsgint(&buf, 4);
	countsize    = ((Size) length) * 4 * sizeof(uint32);

	 // Allocate state in aggregate context   
	oldctx = MemoryContextSwitchTo(aggctx);
	state = (ReferenceState *) palloc0(sizeof(ReferenceState));
	state->region = region;
	state->length = length;
	state->counts = (uint32 *) palloc(countsize);
	MemoryContextSwitchTo(oldctx);

	memcpy(state->counts, pq_getmsgbytes(&buf, countsize), countsize);

	pq_getmsgend(&buf);
	pfree(buf.data);

	PG_RETURN_POINTER(state);
}