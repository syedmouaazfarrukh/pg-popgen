// genomic_region: a chromosome and an inclusive interval of positions.

#ifndef POPGEN_REGION_H
#define POPGEN_REGION_H

#include "postgres.h"
#include "fmgr.h"

typedef struct GenomicRegion
{
	int32		chrom;			// chromosome number, >= 1  
	int32		start;			// first position, >= 1  
	int32		end;			// last position, >= start (inclusive)  
} GenomicRegion;

#define DatumGetGenomicRegionP(X)	((GenomicRegion *) DatumGetPointer(X))
#define GenomicRegionPGetDatum(X)	PointerGetDatum(X)
#define PG_GETARG_GENOMIC_REGION_P(n) DatumGetGenomicRegionP(PG_GETARG_DATUM(n))
#define PG_RETURN_GENOMIC_REGION_P(x) return GenomicRegionPGetDatum(x)

// Number of positions of r.  Never overflows: start >= 1 so end - start + 1 <= INT32_MAX.  
static inline int32
region_length(const GenomicRegion *r)
{
	return r->end - r->start + 1;
}

// Same chromosome and at least one position in common (shared endpoints count).  
static inline bool
region_overlaps(const GenomicRegion *a, const GenomicRegion *b)
{
	return a->chrom == b->chrom && a->start <= b->end && b->start <= a->end;
}

// a contains b: same chromosome and every position of b is in a.  
static inline bool
region_contains(const GenomicRegion *a, const GenomicRegion *b)
{
	return a->chrom == b->chrom && a->start <= b->start && b->end <= a->end;
}

static inline bool
region_equals(const GenomicRegion *a, const GenomicRegion *b)
{
	return a->chrom == b->chrom && a->start == b->start && a->end == b->end;
}

// Total order (chrom, start, end), used by the btree operator class.  
static inline int
region_cmp_internal(const GenomicRegion *a, const GenomicRegion *b)
{
	if (a->chrom != b->chrom)
		return a->chrom < b->chrom ? -1 : 1;
	if (a->start != b->start)
		return a->start < b->start ? -1 : 1;
	if (a->end != b->end)
		return a->end < b->end ? -1 : 1;
	return 0;
}

// region parsing for iterations  
extern void region_parse(const char *str, const char **endptr,
						 const char *whole, const char *typname,
						 GenomicRegion *out);

// Validate and fill a region raises an ERROR if the invariants do not hold.  
extern void region_make(int32 chrom, int32 start, int32 end, GenomicRegion *out);

// Canonical text: "c:s-e", or "c:s" when start == end.  
extern char *region_to_cstring(const GenomicRegion *r);

// Append the canonical text to a StringInfo (used by dna_out / genotype_out).  
struct StringInfoData;
extern void region_append(struct StringInfoData *buf, const GenomicRegion *r);

// Raise an ERROR unless `inner` lies inside `outer` (used by every substr).  
extern void region_check_inside(const GenomicRegion *outer, const GenomicRegion *inner);

#endif	  
