/*
 * region.h -- genomic_region: a chromosome and an inclusive interval of positions.
 *
 * Owner: YANIS.  Consumers: dna.c (YANIS), genotype*.c (Mouaaz), aggregates (Luqman),
 * GIN (Harry).
 *
 * SQL text form:  '2:1000-2000'  (chromosome 2, positions 1000..2000, both included)
 *                 '2:7'          (one position, the same value as '2:7-7')
 *
 * Coordinate contract (shared by the whole team)
 *   - SQL positions are absolute, 1-based and inclusive.
 *   - Helpers that take an "offset" use 0-based offsets relative to region.start:
 *         offset = position - region.start,   0 <= offset < region_length(r)
 *   - A region does not know its species. Two regions on "chromosome 2" of two
 *     different species compare as equal; the query must join on species.
 *
 * Storage: fixed 12 bytes, passed by reference, int4 alignment.  No varlena header,
 * because every value has the same size.
 *
 * Invariants of every stored value (checked by region_parse and region_make):
 *   chrom >= 1, 1 <= start <= end.
 */
#ifndef POPGEN_REGION_H
#define POPGEN_REGION_H

#include "postgres.h"
#include "fmgr.h"

typedef struct GenomicRegion
{
	int32		chrom;			/* chromosome number, >= 1 */
	int32		start;			/* first position, >= 1 */
	int32		end;			/* last position, >= start (inclusive) */
} GenomicRegion;

#define DatumGetGenomicRegionP(X)	((GenomicRegion *) DatumGetPointer(X))
#define GenomicRegionPGetDatum(X)	PointerGetDatum(X)
#define PG_GETARG_GENOMIC_REGION_P(n) DatumGetGenomicRegionP(PG_GETARG_DATUM(n))
#define PG_RETURN_GENOMIC_REGION_P(x) return GenomicRegionPGetDatum(x)

/* Number of positions of r.  Never overflows: start >= 1 so end - start + 1 <= INT32_MAX. */
static inline int32
region_length(const GenomicRegion *r)
{
	return r->end - r->start + 1;
}

/* Same chromosome and at least one position in common (shared endpoints count). */
static inline bool
region_overlaps(const GenomicRegion *a, const GenomicRegion *b)
{
	return a->chrom == b->chrom && a->start <= b->end && b->start <= a->end;
}

/* a contains b: same chromosome and every position of b is in a. */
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

/* Total order (chrom, start, end), used by the btree operator class. */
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

/*
 * Parse "c:s-e" or "c:s" starting at *str.  On success fills *out, sets *endptr to the
 * first character after the region and returns true.  On a syntax/range error it
 * raises an ERROR whose message names the whole input `whole` (for clear messages).
 * Leading spaces are skipped; whatever follows the region is left to the caller.
 */
extern void region_parse(const char *str, const char **endptr,
						 const char *whole, const char *typname,
						 GenomicRegion *out);

/* Validate and fill a region; raises an ERROR if the invariants do not hold. */
extern void region_make(int32 chrom, int32 start, int32 end, GenomicRegion *out);

/* Canonical text: "c:s-e", or "c:s" when start == end.  Result is palloc'd. */
extern char *region_to_cstring(const GenomicRegion *r);

/* Append the canonical text to a StringInfo (used by dna_out / genotype_out). */
struct StringInfoData;
extern void region_append(struct StringInfoData *buf, const GenomicRegion *r);

/* Raise an ERROR unless `inner` lies inside `outer` (used by every substr). */
extern void region_check_inside(const GenomicRegion *outer, const GenomicRegion *inner);

#endif							/* POPGEN_REGION_H */
