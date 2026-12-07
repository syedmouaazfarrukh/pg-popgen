// dna.h -- a region plus one letter (A, C, G, T or N) per position.
 
#ifndef POPGEN_DNA_H
#define POPGEN_DNA_H

#include "postgres.h"
#include "fmgr.h"

#include "region.h"

 // Letter codes used by every helper.  Codes 0..3 are what is stored in `bases`.  
#define DNA_A 0
#define DNA_C 1
#define DNA_G 2
#define DNA_T 3
#define DNA_N 4

typedef struct DnaNRun
{
	int32		off;			 // first offset of the run (0-based)  
	int32		len;			 // number of N, >= 1  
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
	int32		vl_len_;		 // varlena header  
	DnaHeader	h;
	 // DnaNRun nruns[];
} Dna;

#define DNA_HDRSZ			((Size) sizeof(DnaHeader))	 // bytes after varlena header  
#define DNA_NRUNS(d)		((DnaNRun *) ((char *) (d) + VARHDRSZ + DNA_HDRSZ))
#define DNA_BASES(d)		((uint8 *) (DNA_NRUNS(d) + (d)->h.nnruns))
#define DNA_LENGTH(d)		((d)->h.end - (d)->h.start + 1)
#define DNA_BASES_BYTES(n)	(((Size) (n) + 3) / 4)

#define DatumGetDnaP(X)		((Dna *) PG_DETOAST_DATUM(X))
#define PG_GETARG_DNA_P(n)	DatumGetDnaP(PG_GETARG_DATUM(n))
#define PG_RETURN_DNA_P(x)	PG_RETURN_POINTER(x)

 // Region of a detoasted value (copied into *out).  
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

 // Map one letter (either case) to its code; returns -1 for anything else.  
extern int	dna_letter_code(char c);

 // The letter for a code 0..4: "ACGTN"[code].  
extern const char dna_code_letter[5];

 // build a value from an array of codes (0..4), one per position of *r.  
extern Dna *dna_from_codes(const GenomicRegion *r, const uint8 *codes);

 // Decode n codes (0..4) starting at offset `from` into out[0..n-1].
extern void dna_decode(const Dna *d, int32 from, int32 n, uint8 *out);

 // Code (0..4) of one position offset
extern int	dna_code_at(const Dna *d, int32 off);

 //Sequential reader: yields the code of each position in order, O(1) per step,  
typedef struct DnaIter
{
	const uint8 *bases;
	const DnaNRun *runs;
	int32		nruns;
	int32		run;			 // index of the next N run not yet passed  
	int32		pos;			 // next offset to return  
} DnaIter;

// for iteration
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

 // Slice of a (possibly toasted) dna Datum over region r
extern Dna *dna_fetch_slice(Datum datum, const GenomicRegion *r);

#endif							   
