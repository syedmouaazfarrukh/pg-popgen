/* Mouaaz: public run API for genotype construction, distance and GIN.
 * SQL positions are absolute/inclusive; offsets below are relative/0-based.
 * Genotype pointers must be fully detoasted. Iterators borrow their input;
 * the input must outlive the iterator. Builders allocate in the current memory
 * context; finish transfers a new palloc'd value to the caller and frees scratch.
 * No consumer should depend on run byte layout: use these helpers.
 */

 
#ifndef POPGEN_GENOTYPE_H
#define POPGEN_GENOTYPE_H


#include "postgres.h" //PostgreSQL: Provides core types and definitions, such as `int32`.
#include "fmgr.h" //PostgreSQL: Provides the C-function interface and argument/return macros.
#include "region.h" //YANIS: Defines `GenomicRegion`, which holds the chromosome, start and end.

//GENOTYPE_UNKNOWN is a constant value used to represent an unknown genotype.
#define GENOTYPE_UNKNOWN 3 


//GenotypeRun is a struct that holds the value and length of a genotype run.
typedef struct GenotypeRun
{
    int32 value;                 /* 0,1,2, or GENOTYPE_UNKNOWN */
    int32 length;                /* strictly positive */
} GenotypeRun;


//Genotype is a struct that holds the region, number of runs, and runs.
typedef struct Genotype
{
    int32 vl_len_;          // PostgreSQL’s variable-length storage header
    GenomicRegion region;   // YANIS: The region of the genotype. (C -> Start -> End)
    int32 nruns;            // The number of runs in the genotype.
    GenotypeRun runs[FLEXIBLE_ARRAY_MEMBER]; // The runs of the genotype.
} Genotype;


//GENOTYPE_HDRSZ is a constant value used to represent the header size of a genotype.
#define GENOTYPE_HDRSZ offsetof(Genotype, runs)

//DatumGetGenotypeP is a function that returns a pointer to a genotype.
#define DatumGetGenotypeP(x) ((Genotype *) PG_DETOAST_DATUM(x))

//PG_GETARG_GENOTYPE_P is a macro that returns a pointer to a genotype.
#define PG_GETARG_GENOTYPE_P(n) DatumGetGenotypeP(PG_GETARG_DATUM(n))



//genotype_region is a function that returns the region of a genotype.
static inline void genotype_region(
    const Genotype *g, 
    GenomicRegion *out)
    { 
        *out = g->region; 
    }


//genotype_length is a function that returns the length of a genotype.
static inline int32 genotype_length(
    const Genotype *g)
    { 
        return region_length(&g->region); 
    }


//GenotypeIter is a struct that holds the source, index, and offset of a genotype iterator.
typedef struct GenotypeIter
{
    const Genotype *source;
    int32 index;
    int32 offset;
} GenotypeIter;


//genotype_iter_init is a function that initializes a genotype iterator.
static inline void genotype_iter_init(
    GenotypeIter *it, 
    const Genotype *g)
    { 
        it->source = g; 
        it->index = 0; 
        it->offset = 0; 
    }

/* Returns false at end. Copies run value/length and its starting offset. */
static inline bool genotype_iter_next(
    GenotypeIter *it, 
    int32 *offset,
    int32 *value, 
    int32 *length)
    
    {
        const GenotypeRun *run;
        if (it->index >= it->source->nruns)
            return false;

        // Gets the run from the source.
        run = &it->source->runs[it->index++];
        
        // Sets the offset, value, and length of the run.
        *offset = it->offset;
        *value = run->value;
        *length = run->length;

        // Increments the offset by the length of the run.
        it->offset += run->length;

        // Returns true if there is a next run, false otherwise.
        return true;
    }


//GenotypeBuilder is a struct that holds the region, runs, capacity, number of runs, and length.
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
