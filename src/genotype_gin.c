#include "postgres.h"
#include "genotype.h"
#include "access/gin.h"
#include "utils/memutils.h"

/* One GIN key: (chromosome, absolute position, value 1 or 2) packed in 64 bits. */
static inline int64
genotype_gin_key(int32 chrom, int32 pos, int32 value)
{
    return ((int64) chrom << 33) | ((int64) pos << 2) | (int64) value;
}

/* Number of GIN keys of a stored genotype: one per position whose value is 1 or 2. */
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
        if (value == 1 || value == 2)
            n += length;
    }
    return n;
}

PG_FUNCTION_INFO_V1(genotype_gin_extract_value);

Datum
genotype_gin_extract_value(PG_FUNCTION_ARGS)
{
    Genotype   *g = PG_GETARG_GENOTYPE_P(0);
    int32      *nkeys = (int32 *) PG_GETARG_POINTER(1);
    int64       total = genotype_gin_count_keys(g);
    Datum      *keys;
    int64       k = 0;
    GenotypeIter it;
    int32       offset;
    int32       value;
    int32       length;

    if (total > MaxAllocSize / sizeof(Datum))
        ereport(ERROR,
                (errcode(ERRCODE_PROGRAM_LIMIT_EXCEEDED),
                 errmsg("genotype has too many non-zero positions for the GIN index")));

    *nkeys = (int32) total;
    if (total == 0)
        PG_RETURN_POINTER(NULL);

    keys = (Datum *) palloc(total * sizeof(Datum));

    genotype_iter_init(&it, g);
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        if (value == 1 || value == 2)
        {
            for (int32 i = 0; i < length; i++)
            {
                keys[k++] = Int64GetDatum(genotype_gin_key(g->region.chrom, g->region.start + offset + i, value));
            }
        }
    }

    PG_RETURN_POINTER(keys);
    Assert(k == total);
}