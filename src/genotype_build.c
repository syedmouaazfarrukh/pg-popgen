/* Mouaaz: two DNA copies plus reference -> maximal genotype runs, directly.
 * Readers borrow fully detoasted DNA. Builder owns scratch in current context.
 * No expanded genotype text or array is constructed.
 */
#include "postgres.h"
#include "fmgr.h"
#include "miscadmin.h"
#include "varatt.h"
#include "dna.h"
#include "genotype.h"

PG_FUNCTION_INFO_V1(genotype_build);
Datum
genotype_build(PG_FUNCTION_ARGS)
{
    Dna *a = PG_GETARG_DNA_P(0);
    Dna *b = PG_GETARG_DNA_P(1);
    Dna *ref = PG_GETARG_DNA_P(2);
    GenomicRegion ar, br, rr;
    DnaIter ai, bi, ri;
    GenotypeBuilder builder;
    Genotype *result;
    int32 i, n;
    dna_region(a, &ar); dna_region(b, &br); dna_region(ref, &rr);
    if (!region_equals(&ar, &br) || !region_equals(&ar, &rr))
        ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                       errmsg("genotype copies and reference must cover the same region")));
    n = dna_length(a);
    dna_iter_init(&ai, a); dna_iter_init(&bi, b); dna_iter_init(&ri, ref);
    genotype_builder_init(&builder, &ar);
    for (i = 0; i < n; i++)
    {
        int ac = dna_iter_next(&ai);
        int bc = dna_iter_next(&bi);
        int rc = dna_iter_next(&ri);
        int value;
        if ((i & 4095) == 0) CHECK_FOR_INTERRUPTS();
        /* The project specifies ? whenever either copy is unreadable.
         * Apply that rule before validating a manually supplied reference. */
        if (ac == DNA_N || bc == DNA_N)
            value = GENOTYPE_UNKNOWN;
        /* A real species reference cannot be N when both copies are readable.
         * This explicit invalid-reference policy is outside the normal pipeline. */
        else if (rc == DNA_N)
            ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                           errmsg("reference is N at position %d but both copies are readable", ar.start + i)));
        else
            value = (ac != rc) + (bc != rc);
        genotype_builder_append(&builder, value, 1);
    }
    result = genotype_builder_finish(&builder);
    PG_FREE_IF_COPY(a, 0); PG_FREE_IF_COPY(b, 1); PG_FREE_IF_COPY(ref, 2);
    PG_RETURN_POINTER(result);
}
