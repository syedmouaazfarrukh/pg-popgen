/* Mouaaz: genotype run storage and operations. Only text output expands runs.
 * Storage: varlena header, region, run count, (value,length) int32 pairs.
 * All constructed values have positive maximal runs covering exactly the region.
 */
#include "postgres.h"
#include <ctype.h>
#include "fmgr.h"
#include "funcapi.h"
#include "lib/stringinfo.h"
#include "miscadmin.h"
#include "utils/builtins.h"
#include "utils/memutils.h"
#include "varatt.h"
#include "genotype.h"

static const char symbols[] = "012?";

// EXAMPLE
// SELECT genotype(
//     '1:1-3 AGN'::dna,
//     '1:1-3 GGG'::dna,
//     '1:1-3 AAA'::dna
// );

// 
void
genotype_builder_init(GenotypeBuilder *b, const GenomicRegion *r)
{
    region_make(r->chrom, r->start, r->end, &b->region);
    b->capacity = 0;
    b->nruns = 0;
    b->length = 0;
    b->runs = NULL;
}

void
genotype_builder_append(GenotypeBuilder *b, int32 value, int32 length)
{
    if (value < 0 || value > GENOTYPE_UNKNOWN || length <= 0 || length > region_length(&b->region) - b->length)
        ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                       errmsg("invalid genotype run or region coverage")));

    if (b->nruns > 0 && b->runs[b->nruns - 1].value == value)
        b->runs[b->nruns - 1].length += length;
    
    else
    {
        if (b->nruns == b->capacity)
        {
            Size maxruns = (MaxAllocSize - GENOTYPE_HDRSZ) / sizeof(GenotypeRun);
            Size capacity = b->capacity ? (Size) b->capacity * 2 : 16;
            capacity = Min(capacity, maxruns);
            if (capacity <= (Size) b->nruns)
                ereport(ERROR, (errcode(ERRCODE_PROGRAM_LIMIT_EXCEEDED),
                               errmsg("genotype has too many runs")));
            b->runs = b->runs ? repalloc(b->runs, capacity * sizeof(GenotypeRun))
                             : palloc(capacity * sizeof(GenotypeRun));
            b->capacity = (int32) capacity;
        }
        b->runs[b->nruns].value = value;
        b->runs[b->nruns].length = length;
        b->nruns++;
    }
    b->length += length;
}

Genotype *
genotype_builder_finish(GenotypeBuilder *b)
{
    Size size;
    Genotype *g;
    if (b->length != region_length(&b->region))
        ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                       errmsg("genotype length does not match its region")));
    size = GENOTYPE_HDRSZ + (Size) b->nruns * sizeof(GenotypeRun);
    g = palloc0(size);
    SET_VARSIZE(g, size);
    g->region = b->region;
    g->nruns = b->nruns;
    memcpy(g->runs, b->runs, (Size) b->nruns * sizeof(GenotypeRun));
    pfree(b->runs);
    b->runs = NULL;
    b->capacity = b->nruns = b->length = 0;
    return g;
}

PG_FUNCTION_INFO_V1(genotype_in);
Datum
genotype_in(PG_FUNCTION_ARGS)
{
    const char *input = PG_GETARG_CSTRING(0);
    const char *p;
    const char *letters;
    const char *end;
    GenomicRegion r;
    GenotypeBuilder b;
    int32 i = 0;
    int32 n;
    region_parse(input, &p, input, "genotype", &r);
    if (!isspace((unsigned char) *p))
        ereport(ERROR, (errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
                       errmsg("genotype requires a space between region and values")));
    while (isspace((unsigned char) *p)) p++;
    letters = p;
    while (*p && !isspace((unsigned char) *p)) p++;
    end = p;
    while (isspace((unsigned char) *p)) p++;
    n = region_length(&r);
    if (*p || end - letters != n)
        ereport(ERROR, (errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
                       errmsg("genotype requires exactly one value per region position")));
    genotype_builder_init(&b, &r);
    while (i < n)
    {
        int32 begin = i;
        char c = letters[i];
        int32 value;
        CHECK_FOR_INTERRUPTS();
        if (c == '?') value = GENOTYPE_UNKNOWN;
        else if (c >= '0' && c <= '2') value = c - '0';
        else
            ereport(ERROR, (errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
                           errmsg("invalid genotype value \"%c\" at position %d", c, r.start + i)));
        do
        {
            i++;
            if ((i & 4095) == 0) CHECK_FOR_INTERRUPTS();
        } while (i < n && letters[i] == c);
        genotype_builder_append(&b, value, i - begin);
    }
    PG_RETURN_POINTER(genotype_builder_finish(&b));
}

PG_FUNCTION_INFO_V1(genotype_out);
Datum
genotype_out(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);
    char *prefix = region_to_cstring(&g->region);
    Size plen = strlen(prefix);
    Size n = genotype_length(g);
    char *out;
    char *p;
    int32 i;
    if (n > MaxAllocSize - plen - 2)
        ereport(ERROR, (errcode(ERRCODE_PROGRAM_LIMIT_EXCEEDED),
                       errmsg("genotype text output is too large")));
    out = palloc(plen + n + 2);
    memcpy(out, prefix, plen);
    out[plen] = ' ';
    p = out + plen + 1;
    for (i = 0; i < g->nruns; i++)
    {
        CHECK_FOR_INTERRUPTS();
        memset(p, symbols[g->runs[i].value], g->runs[i].length);
        p += g->runs[i].length;
    }
    *p = '\0';
    pfree(prefix);
    PG_FREE_IF_COPY(g, 0);
    PG_RETURN_CSTRING(out);
}

/* Fetch just the fixed header for region()/length(), including toasted inputs. */
static GenomicRegion
genotype_fetch_region(Datum datum)
{
    struct varlena *slice = PG_DETOAST_DATUM_SLICE(datum, 0, sizeof(GenomicRegion));
    GenomicRegion r;
    memcpy(&r, VARDATA(slice), sizeof(r));
    pfree(slice);
    return r;
}

PG_FUNCTION_INFO_V1(genotype_region_fn);
Datum
genotype_region_fn(PG_FUNCTION_ARGS)
{
    GenomicRegion *r = palloc(sizeof(GenomicRegion));
    *r = genotype_fetch_region(PG_GETARG_DATUM(0));
    PG_RETURN_POINTER(r);
}

PG_FUNCTION_INFO_V1(genotype_length_fn);
Datum
genotype_length_fn(PG_FUNCTION_ARGS)
{
    GenomicRegion r = genotype_fetch_region(PG_GETARG_DATUM(0));
    PG_RETURN_INT32(region_length(&r));
}

PG_FUNCTION_INFO_V1(genotype_get);
Datum
genotype_get(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);
    int32 pos = PG_GETARG_INT32(1);
    int32 offset, value, length;
    int32 answer = GENOTYPE_UNKNOWN;
    GenotypeIter it;
    if (pos < g->region.start || pos > g->region.end)
    {
        PG_FREE_IF_COPY(g, 0);
        PG_RETURN_NULL();      /* documented: same policy as YANIS's get(dna,pos) */
    }
    pos -= g->region.start;
    genotype_iter_init(&it, g);
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        if (pos < offset + length) { answer = value; break; }
        CHECK_FOR_INTERRUPTS();
    }
    PG_FREE_IF_COPY(g, 0);
    if (answer == GENOTYPE_UNKNOWN) PG_RETURN_NULL();
    PG_RETURN_INT16((int16) answer);
}

PG_FUNCTION_INFO_V1(genotype_substr);
Datum
genotype_substr(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);
    GenomicRegion *r = PG_GETARG_GENOMIC_REGION_P(1);
    GenotypeBuilder b;
    GenotypeIter it;
    Genotype *result;
    int32 from, until, offset, value, length;
    region_check_inside(&g->region, r);
    from = r->start - g->region.start;
    until = r->end - g->region.start + 1;    /* exclusive relative endpoint */
    genotype_builder_init(&b, r);
    genotype_iter_init(&it, g);
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        int32 left = Max(from, offset);
        int32 right = Min(until, offset + length);
        if (left < right) genotype_builder_append(&b, value, right - left);
        if (offset + length >= until) break;
        CHECK_FOR_INTERRUPTS();
    }
    result = genotype_builder_finish(&b);
    PG_FREE_IF_COPY(g, 0);
    PG_RETURN_POINTER(result);
}

PG_FUNCTION_INFO_V1(genotype_counts);
Datum
genotype_counts(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);
    int64 sums[4] = {0, 0, 0, 0};
    Datum values[4];
    bool nulls[4] = {false, false, false, false};
    TupleDesc desc;
    HeapTuple tuple;
    GenotypeIter it;
    int32 offset, value, length;
    int i;
    if (get_call_result_type(fcinfo, NULL, &desc) != TYPEFUNC_COMPOSITE)
        ereport(ERROR, (errmsg("counts requires a composite result type")));
    desc = BlessTupleDesc(desc);
    genotype_iter_init(&it, g);
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        sums[value] += length;
        CHECK_FOR_INTERRUPTS();
    }
    for (i = 0; i < 4; i++) values[i] = Int64GetDatum(sums[i]);
    tuple = heap_form_tuple(desc, values, nulls);
    PG_FREE_IF_COPY(g, 0);
    PG_RETURN_DATUM(HeapTupleGetDatum(tuple));
}

/* Walk two run streams at aligned relative coordinates. No per-position work. */
bool
genotype_matches(const Genotype *g, const Genotype *pattern)
{
    int32 gi = 0, pi = 0;
    int32 gend;
    int32 pos, end;
    int32 premaining;
    if (!region_contains(&g->region, &pattern->region)) return false;
    pos = pattern->region.start - g->region.start;
    end = pattern->region.end - g->region.start + 1;
    gend = g->runs[0].length;
    while (gend <= pos)
    {
        gi++;
        gend += g->runs[gi].length;
        CHECK_FOR_INTERRUPTS();
    }
    premaining = pattern->runs[0].length;
    while (pos < end)
    {
        int32 overlap = Min(gend - pos, premaining);
        int32 wanted = pattern->runs[pi].value;
        if (wanted != GENOTYPE_UNKNOWN && wanted != g->runs[gi].value)
            return false;
        pos += overlap;
        premaining -= overlap;
        if (pos == end) break;
        if (pos == gend) { gi++; gend += g->runs[gi].length; }
        if (premaining == 0) { pi++; premaining = pattern->runs[pi].length; }
        CHECK_FOR_INTERRUPTS();
    }
    return true;
}

PG_FUNCTION_INFO_V1(genotype_contains);
Datum
genotype_contains(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);
    Genotype *p = PG_GETARG_GENOTYPE_P(1);
    bool result = genotype_matches(g, p);
    PG_FREE_IF_COPY(g, 0);
    PG_FREE_IF_COPY(p, 1);
    PG_RETURN_BOOL(result);
}
