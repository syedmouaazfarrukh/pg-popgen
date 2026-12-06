#include "postgres.h"
#include "genotype.h"
#include "miscadmin.h"
#include "access/gin.h"
#include "access/stratnum.h"
#include "utils/memutils.h"

/* Strategy number of the operator genotype @> genotype in the GIN operator class. */
#define GENOTYPE_GIN_CONTAINS_STRATEGY 1

/* One GIN key: (chromosome, absolute position, value 1 or 2) packed in 64 bits:
 * [ chromosome : 31 bits | position : 31 bits | value : 2 bits ]. */
static inline int64
genotype_gin_key(int32 chrom, int32 pos, int32 value)
{
    return (int64) (((uint64) chrom << 33) |
                    ((uint64) pos << 2) |
                    (uint64) value);
}

/* Number of GIN keys of a genotype: one per position whose value is 1 or 2. */
static int64
genotype_gin_count_keys(const Genotype *g)
{
    GenotypeIter it;
    int32        offset;
    int32        value;
    int32        length;
    int64        n = 0;

    genotype_iter_init(&it, g);
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        CHECK_FOR_INTERRUPTS();
        if (value == 1 || value == 2)
            n += length;
    }
    return n;
}

/*
 * Keys of a genotype, used for stored values and for query patterns alike.
 * Sets *nkeys and returns NULL when there is no key.
 */
static Datum *
genotype_gin_extract_keys(const Genotype *g, int32 *nkeys)
{
    int64        total = genotype_gin_count_keys(g);
    Datum       *keys;
    int64        k = 0;
    GenotypeIter it;
    int32        offset;
    int32        value;
    int32        length;

    if (total > MaxAllocSize / sizeof(Datum))
        ereport(ERROR,
                (errcode(ERRCODE_PROGRAM_LIMIT_EXCEEDED),
                 errmsg("genotype has too many non-zero positions for the GIN index")));

    *nkeys = (int32) total;
    if (total == 0)
        return NULL;

    keys = (Datum *) palloc(total * sizeof(Datum));

    genotype_iter_init(&it, g);
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        CHECK_FOR_INTERRUPTS();
        if (value == 1 || value == 2)
        {
            for (int32 i = 0; i < length; i++)
            {
                if ((i & 4095) == 0) CHECK_FOR_INTERRUPTS();
                keys[k++] = Int64GetDatum(genotype_gin_key(g->region.chrom,
                                                           g->region.start + offset + i,
                                                           value));
            }
        }
    }

    Assert(k == total);
    return keys;
}

/* GIN support function 2: extractValue(genotype, internal, internal) */
PG_FUNCTION_INFO_V1(genotype_gin_extract_value);

Datum
genotype_gin_extract_value(PG_FUNCTION_ARGS)
{
    Genotype   *g = PG_GETARG_GENOTYPE_P(0);
    int32      *nkeys = (int32 *) PG_GETARG_POINTER(1);

    Datum      *keys = genotype_gin_extract_keys(g, nkeys);

    PG_FREE_IF_COPY(g, 0);
    PG_RETURN_POINTER(keys);
}

/*
 * GIN support function 3: extractQuery.
 * A pattern with no key (only 0 and ?) cannot narrow the search, so the whole
 * index must be scanned: GIN_SEARCH_MODE_ALL. The recheck then decides.
 */
PG_FUNCTION_INFO_V1(genotype_gin_extract_query);

Datum
genotype_gin_extract_query(PG_FUNCTION_ARGS)
{
    Genotype       *query = PG_GETARG_GENOTYPE_P(0);
    int32          *nkeys = (int32 *) PG_GETARG_POINTER(1);
    StrategyNumber  strategy = PG_GETARG_UINT16(2);
    int32          *searchMode = (int32 *) PG_GETARG_POINTER(6);
    Datum          *keys;

    if (strategy != GENOTYPE_GIN_CONTAINS_STRATEGY)
        elog(ERROR, "unrecognized genotype GIN strategy number: %d", (int) strategy);

    keys = genotype_gin_extract_keys(query, nkeys);
    *searchMode = (*nkeys == 0) ? GIN_SEARCH_MODE_ALL : GIN_SEARCH_MODE_DEFAULT;

    PG_FREE_IF_COPY(query, 0);

    PG_RETURN_POINTER(keys);
}

/*
 * GIN support function 4: consistent.
 * The keys only prove that every required 1 or 2 is present. Required zeros,
 * region bounds and exact meaning are checked by the recheck, so *recheck is
 * always true.
 */
PG_FUNCTION_INFO_V1(genotype_gin_consistent);

Datum
genotype_gin_consistent(PG_FUNCTION_ARGS)
{
    bool       *check = (bool *) PG_GETARG_POINTER(0);
    int32       nkeys = PG_GETARG_INT32(3);
    bool       *recheck = (bool *) PG_GETARG_POINTER(5);

    *recheck = true;
    for (int32 i = 0; i < nkeys; i++)
    {
        if ((i & 4095) == 0) CHECK_FOR_INTERRUPTS();
        if (!check[i])
            PG_RETURN_BOOL(false);
    }
    PG_RETURN_BOOL(true);
}
