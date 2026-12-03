/* Mouaaz: public run API for genotype construction, distance and GIN.
 * SQL positions are absolute/inclusive; offsets below are relative/0-based.
 * Genotype pointers must be fully detoasted. Iterators borrow their input;
 * the input must outlive the iterator. Builders allocate in the current memory
 * context; finish transfers a new palloc'd value to the caller and frees scratch.
 * No consumer should depend on run byte layout: use these helpers.
 */
#ifndef POPGEN_GENOTYPE_H
#define POPGEN_GENOTYPE_H
#include "postgres.h"
#include "fmgr.h"
#include "region.h"

#define GENOTYPE_UNKNOWN 3

typedef struct GenotypeRun
{
    int32 value;                 /* 0,1,2, or GENOTYPE_UNKNOWN */
    int32 length;                /* strictly positive */
} GenotypeRun;

typedef struct Genotype
{
    int32 vl_len_;
    GenomicRegion region;
    int32 nruns;
    GenotypeRun runs[FLEXIBLE_ARRAY_MEMBER];
} Genotype;

#define GENOTYPE_HDRSZ offsetof(Genotype, runs)
#define DatumGetGenotypeP(x) ((Genotype *) PG_DETOAST_DATUM(x))
#define PG_GETARG_GENOTYPE_P(n) DatumGetGenotypeP(PG_GETARG_DATUM(n))

static inline void genotype_region(const Genotype *g, GenomicRegion *out)
{ *out = g->region; }
static inline int32 genotype_length(const Genotype *g)
{ return region_length(&g->region); }

typedef struct GenotypeIter
{
    const Genotype *source;
    int32 index;
    int32 offset;
} GenotypeIter;

static inline void genotype_iter_init(GenotypeIter *it, const Genotype *g)
{ it->source = g; it->index = 0; it->offset = 0; }

/* Returns false at end. Copies run value/length and its starting offset. */
static inline bool genotype_iter_next(GenotypeIter *it, int32 *offset,
                                      int32 *value, int32 *length)
{
    const GenotypeRun *run;
    if (it->index >= it->source->nruns)
        return false;
    run = &it->source->runs[it->index++];
    *offset = it->offset;
    *value = run->value;
    *length = run->length;
    it->offset += run->length;
    return true;
}

typedef struct GenotypeBuilder
{
    GenomicRegion region;
    GenotypeRun *runs;
    int32 capacity;
    int32 nruns;
    int32 length;
} GenotypeBuilder;

extern void genotype_builder_init(GenotypeBuilder *b, const GenomicRegion *r);
/* Appends a positive-length run, merges equal neighbours, rejects overflow. */
extern void genotype_builder_append(GenotypeBuilder *b, int32 value, int32 length);
/* Requires exact region coverage; consumes builder (do not reuse after finish). */
extern Genotype *genotype_builder_finish(GenotypeBuilder *b);
/* Exact truth predicate, shared by SQL @> and any GIN heap recheck. */
extern bool genotype_matches(const Genotype *g, const Genotype *pattern);
#endif
