/*
 * dna.h -- the dna type: a region plus one letter (A, C, G, T or N) per position.
 *
 * Owner: YANIS.  Consumers: genotype_build.c (Mouaaz), reference.c (Luqman).
 *
 * SQL text form: '2:1001-1007 GATTACA'  (region, one space, the letters; input is
 * case-insensitive, output is upper case).
 *
 * ---------------------------------------------------------------------------
 * Storage layout (varlena, STORAGE = external, so slices are read from TOAST
 * without decompressing anything):
 *
 *   offset (in VARDATA)   field
 *   0                      int32 chrom   \
 *   4                      int32 start    |  DnaHeader, 16 bytes, fixed
 *   8                      int32 end      |
 *   12                     int32 nnruns  /   number of runs of N
 *   16                     DnaNRun nruns[nnruns]   8 bytes each, sorted, disjoint,
 *                                                  never adjacent (maximal runs)
 *   16 + 8*nnruns          uint8  bases[(len + 3) / 4]   2 bits per position
 *
 * Bases are 2-bit codes A=0, C=1, G=2, T=3, four per byte, position offset i
 * (0-based, relative to start) in byte i/4, bits 2*(i%4) .. 2*(i%4)+1.
 * A position covered by an N run stores code 0 in `bases` and is read as N.
 * The encoding is canonical (unused bits and N positions are 0, runs maximal),
 * so two equal sequences have identical bytes and dna = dna can use memcmp.
 *
 * Why: 2 bits/letter is 4x smaller than text; N is rare in practice (~1.6 % of
 * the course data, ~34 runs per chromosome copy), so an exception list of N runs
 * costs far less than a third bit per letter.  The position of any letter is
 * computable from its offset, so length() reads 16 bytes and substr() reads
 * only the header, the N-run table and the bytes it needs.
 * Worst case: many isolated N (e.g. alternating ANAN...) cost 8 bytes per N.
 * ---------------------------------------------------------------------------
 *
 * Memory contract for the helpers below
 *   - A `const Dna *` argument must be fully detoasted (PG_GETARG_DNA_P does it).
 *   - Functions returning Dna * return a new palloc'd value in the current memory
 *     context; the caller owns it.
 *   - Offsets are 0-based relative to the region start (see region.h).
 */
#ifndef POPGEN_DNA_H
#define POPGEN_DNA_H

#include "postgres.h"
#include "fmgr.h"

#include "region.h"

/* Letter codes used by every helper.  Codes 0..3 are what is stored in `bases`. */
#define DNA_A 0
#define DNA_C 1
#define DNA_G 2
#define DNA_T 3
#define DNA_N 4

typedef struct DnaNRun
{
	int32		off;			/* first offset of the run (0-based) */
	int32		len;			/* number of N, >= 1 */
} DnaNRun;

typedef struct DnaHeader
{
	int32		chrom;
	int32		start;
	int32		end;
	int32		nnruns;
} DnaHeader;

typedef struct Dna
{
	int32		vl_len_;		/* varlena header (do not touch directly) */
	DnaHeader	h;
	/* DnaNRun nruns[]; uint8 bases[]; follow */
} Dna;

#define DNA_HDRSZ			((Size) sizeof(DnaHeader))	/* bytes after varlena header */
#define DNA_NRUNS(d)		((DnaNRun *) ((char *) (d) + VARHDRSZ + DNA_HDRSZ))
#define DNA_BASES(d)		((uint8 *) (DNA_NRUNS(d) + (d)->h.nnruns))
#define DNA_LENGTH(d)		((d)->h.end - (d)->h.start + 1)
#define DNA_BASES_BYTES(n)	(((Size) (n) + 3) / 4)

#define DatumGetDnaP(X)		((Dna *) PG_DETOAST_DATUM(X))
#define PG_GETARG_DNA_P(n)	DatumGetDnaP(PG_GETARG_DATUM(n))
#define PG_RETURN_DNA_P(x)	PG_RETURN_POINTER(x)

/* Region of a detoasted value (copied into *out). */
static inline void
dna_region(const Dna *d, GenomicRegion *out)
{
	out->chrom = d->h.chrom;
	out->start = d->h.start;
	out->end = d->h.end;
}

static inline int32
dna_length(const Dna *d)
{
	return DNA_LENGTH(d);
}

/* Map one letter (either case) to its code; returns -1 for anything else. */
extern int	dna_letter_code(char c);

/* The letter for a code 0..4: "ACGTN"[code]. */
extern const char dna_code_letter[5];

/*
 * Build a value from an array of codes (0..4), one per position of *r.
 * This is the builder used by the reference aggregate's final function.
 */
extern Dna *dna_from_codes(const GenomicRegion *r, const uint8 *codes);

/*
 * Decode n codes (0..4) starting at offset `from` into out[0..n-1].
 * Raises an ERROR if [from, from+n) is outside the value.  O(n + log nnruns).
 */
extern void dna_decode(const Dna *d, int32 from, int32 n, uint8 *out);

/* Code (0..4) of one position offset.  O(log nnruns); use dna_decode or the
 * iterator for loops. */
extern int	dna_code_at(const Dna *d, int32 off);

/*
 * Sequential reader: yields the code of each position in order, O(1) per step,
 * without allocating.  Typical use (genotype construction, reference counting):
 *
 *     DnaIter it;
 *     dna_iter_init(&it, d);
 *     for (i = 0; i < dna_length(d); i++)
 *         code = dna_iter_next(&it);
 */
typedef struct DnaIter
{
	const uint8 *bases;
	const DnaNRun *runs;
	int32		nruns;
	int32		run;			/* index of the next N run not yet passed */
	int32		pos;			/* next offset to return */
} DnaIter;

static inline void
dna_iter_init(DnaIter *it, const Dna *d)
{
	it->bases = DNA_BASES(d);
	it->runs = DNA_NRUNS(d);
	it->nruns = d->h.nnruns;
	it->run = 0;
	it->pos = 0;
}

static inline int
dna_iter_next(DnaIter *it)
{
	int32		i = it->pos++;

	while (it->run < it->nruns &&
		   it->runs[it->run].off + it->runs[it->run].len <= i)
		it->run++;
	if (it->run < it->nruns && it->runs[it->run].off <= i)
		return DNA_N;
	return (it->bases[i >> 2] >> ((i & 3) << 1)) & 3;
}

/*
 * Slice of a (possibly toasted) dna Datum over region r, reading only the bytes
 * that are needed (header, N-run table, and the bases of r).  r must lie inside
 * the value's region, otherwise an ERROR is raised.  Used by substr(dna, region).
 */
extern Dna *dna_fetch_slice(Datum datum, const GenomicRegion *r);

#endif							/* POPGEN_DNA_H */
