/*
 * dna.c -- the dna type: 2-bit packed letters plus a list of N runs.
 *
 * Owner: YANIS.  The layout and the helper contracts are described in include/dna.h.
 *
 * The functions that must not unpack the whole sequence (length, region, substr)
 * never call PG_DETOAST_DATUM on their argument: they use
 * PG_DETOAST_DATUM_SLICE, which for a value stored out of line (TOAST) fetches only
 * the chunks covering the requested byte range.  The type is declared with
 * STORAGE = external so that TOAST never compresses it: a compressed value would
 * have to be decompressed from its beginning to reach any slice.
 */
#include "postgres.h"

#include "access/detoast.h"
#include "fmgr.h"
#include "lib/stringinfo.h"
#include "utils/builtins.h"
#include "utils/memutils.h"
#if PG_VERSION_NUM >= 160000
#include "varatt.h"
#endif

#include "dna.h"
#include "region.h"

const char	dna_code_letter[5] = {'A', 'C', 'G', 'T', 'N'};

int
dna_letter_code(char c)
{
	switch (c)
	{
		case 'A':
		case 'a':
			return DNA_A;
		case 'C':
		case 'c':
			return DNA_C;
		case 'G':
		case 'g':
			return DNA_G;
		case 'T':
		case 't':
			return DNA_T;
		case 'N':
		case 'n':
			return DNA_N;
		default:
			return -1;
	}
}

/* ------------------------------------------------------------------------
 * Building values
 * ------------------------------------------------------------------------ */

/* Allocate a zeroed value for region r with room for nnruns N runs. */
static Dna *
dna_alloc(const GenomicRegion *r, int32 nnruns)
{
	int32		len = region_length(r);
	Size		size = VARHDRSZ + DNA_HDRSZ + (Size) nnruns * sizeof(DnaNRun)
		+ DNA_BASES_BYTES(len);
	Dna		   *d;

	if (!AllocSizeIsValid(size))
		ereport(ERROR,
				(errcode(ERRCODE_PROGRAM_LIMIT_EXCEEDED),
				 errmsg("dna value over %s is too large", region_to_cstring(r))));
	d = (Dna *) palloc0(size);
	SET_VARSIZE(d, size);
	d->h.chrom = r->chrom;
	d->h.start = r->start;
	d->h.end = r->end;
	d->h.nnruns = nnruns;
	return d;
}

/*
 * Build from letters (already checked to be exactly region_length(r) long).
 * Two passes: the first validates the letters and counts the N runs (so the
 * value is allocated once, at its final size), the second packs.
 * `what` is used in the error message ("input" text for dna_in).
 */
static Dna *
dna_from_letters(const GenomicRegion *r, const char *s, int32 n, const char *what)
{
	int32		nnruns = 0;
	bool		in_n = false;
	int32		i;
	Dna		   *d;
	DnaNRun    *runs;
	uint8	   *bases;
	int32		k = -1;

	for (i = 0; i < n; i++)
	{
		int			c = dna_letter_code(s[i]);

		if (c < 0)
			ereport(ERROR,
					(errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
					 errmsg("invalid letter \"%c\" at position %d of %s",
							s[i], r->start + i, what),
					 errhint("DNA letters are A, C, G, T and N (any case).")));
		if (c == DNA_N && !in_n)
			nnruns++;
		in_n = (c == DNA_N);
	}

	d = dna_alloc(r, nnruns);
	runs = DNA_NRUNS(d);
	bases = DNA_BASES(d);
	in_n = false;
	for (i = 0; i < n; i++)
	{
		int			c = dna_letter_code(s[i]);

		if (c == DNA_N)
		{
			if (!in_n)
			{
				k++;
				runs[k].off = i;
				runs[k].len = 0;
			}
			runs[k].len++;
			in_n = true;
		}
		else
		{
			bases[i >> 2] |= (uint8) (c << ((i & 3) << 1));
			in_n = false;
		}
	}
	return d;
}

Dna *
dna_from_codes(const GenomicRegion *r, const uint8 *codes)
{
	int32		n = region_length(r);
	int32		nnruns = 0;
	int32		i;
	int32		k = -1;
	Dna		   *d;
	DnaNRun    *runs;
	uint8	   *bases;

	for (i = 0; i < n; i++)
	{
		if (codes[i] > DNA_N)
			elog(ERROR, "dna_from_codes: invalid code %d at offset %d", codes[i], i);
		if (codes[i] == DNA_N && (i == 0 || codes[i - 1] != DNA_N))
			nnruns++;
	}

	d = dna_alloc(r, nnruns);
	runs = DNA_NRUNS(d);
	bases = DNA_BASES(d);
	for (i = 0; i < n; i++)
	{
		if (codes[i] == DNA_N)
		{
			if (i == 0 || codes[i - 1] != DNA_N)
			{
				k++;
				runs[k].off = i;
				runs[k].len = 0;
			}
			runs[k].len++;
		}
		else
			bases[i >> 2] |= (uint8) (codes[i] << ((i & 3) << 1));
	}
	return d;
}

/* ------------------------------------------------------------------------
 * Reading values
 * ------------------------------------------------------------------------ */

/* Index of the first run that ends after offset `off` (nruns if none). */
static int32
first_run_ending_after(const DnaNRun *runs, int32 nruns, int32 off)
{
	int32		lo = 0,
				hi = nruns;

	while (lo < hi)
	{
		int32		mid = lo + (hi - lo) / 2;

		if (runs[mid].off + runs[mid].len <= off)
			lo = mid + 1;
		else
			hi = mid;
	}
	return lo;
}

int
dna_code_at(const Dna *d, int32 off)
{
	const DnaNRun *runs = DNA_NRUNS(d);
	int32		k;

	if (off < 0 || off >= DNA_LENGTH(d))
		elog(ERROR, "dna_code_at: offset %d outside 0..%d", off, DNA_LENGTH(d) - 1);
	k = first_run_ending_after(runs, d->h.nnruns, off);
	if (k < d->h.nnruns && runs[k].off <= off)
		return DNA_N;
	return (DNA_BASES(d)[off >> 2] >> ((off & 3) << 1)) & 3;
}

void
dna_decode(const Dna *d, int32 from, int32 n, uint8 *out)
{
	const uint8 *bases = DNA_BASES(d);
	const DnaNRun *runs = DNA_NRUNS(d);
	int32		i;
	int32		k;

	if (from < 0 || n < 0 || (int64) from + n > DNA_LENGTH(d))
		elog(ERROR, "dna_decode: offsets %d..%d outside 0..%d",
			 from, from + n - 1, DNA_LENGTH(d) - 1);

	for (i = 0; i < n; i++)
	{
		int32		p = from + i;

		out[i] = (bases[p >> 2] >> ((p & 3) << 1)) & 3;
	}
	/* overlay the N runs that intersect [from, from + n) */
	for (k = first_run_ending_after(runs, d->h.nnruns, from);
		 k < d->h.nnruns && runs[k].off < from + n; k++)
	{
		int32		a = Max(runs[k].off, from);
		int32		b = Min(runs[k].off + runs[k].len, from + n);

		memset(out + (a - from), DNA_N, b - a);
	}
}

/*
 * Fetch `len` bytes of the value at byte offset `off` (counted after the varlena
 * header), reading from TOAST only what is needed.  Returns a 4-byte-header
 * varlena whose VARDATA holds those bytes (aligned, palloc'd).
 */
static struct varlena *
fetch_bytes(Datum datum, int32 off, int32 len)
{
	struct varlena *v = PG_DETOAST_DATUM_SLICE(datum, off, len);

	if (VARSIZE(v) - VARHDRSZ < (Size) len)
		elog(ERROR, "corrupted dna value: expected %d bytes at offset %d", len, off);
	return v;
}

static void
fetch_header(Datum datum, DnaHeader *h)
{
	struct varlena *v = fetch_bytes(datum, 0, DNA_HDRSZ);

	memcpy(h, VARDATA(v), DNA_HDRSZ);
	if ((Pointer) v != DatumGetPointer(datum))
		pfree(v);
}

Dna *
dna_fetch_slice(Datum datum, const GenomicRegion *r)
{
	DnaHeader	h;
	GenomicRegion whole;
	int32		off0,
				n,
				nout = 0,
				k,
				byte_from,
				byte_count,
				shift,
				j;
	struct varlena *runs_v = NULL;
	struct varlena *bases_v;
	const DnaNRun *runs = NULL;
	const uint8 *src;
	DnaNRun    *out_runs;
	uint8	   *dst;
	Dna		   *res;
	Size		out_bytes;

	fetch_header(datum, &h);
	whole.chrom = h.chrom;
	whole.start = h.start;
	whole.end = h.end;
	region_check_inside(&whole, r);

	off0 = r->start - h.start;
	n = region_length(r);

	/* N runs: the table is small (a few hundred bytes); read it and keep the
	 * runs that intersect [off0, off0 + n). */
	if (h.nnruns > 0)
	{
		runs_v = fetch_bytes(datum, DNA_HDRSZ, h.nnruns * (int32) sizeof(DnaNRun));
		runs = (const DnaNRun *) VARDATA(runs_v);
		for (k = first_run_ending_after(runs, h.nnruns, off0);
			 k < h.nnruns && runs[k].off < off0 + n; k++)
			nout++;
	}

	/* the bytes holding the bases of [off0, off0 + n), plus one for the shift */
	byte_from = off0 >> 2;
	byte_count = (int32) (DNA_BASES_BYTES((Size) off0 + n) - byte_from);
	bases_v = fetch_bytes(datum,
						  DNA_HDRSZ + h.nnruns * (int32) sizeof(DnaNRun) + byte_from,
						  byte_count);
	src = (const uint8 *) VARDATA(bases_v);

	res = dna_alloc(r, nout);
	out_runs = DNA_NRUNS(res);
	dst = DNA_BASES(res);

	if (nout > 0)
	{
		j = 0;
		for (k = first_run_ending_after(runs, h.nnruns, off0);
			 k < h.nnruns && runs[k].off < off0 + n; k++)
		{
			int32		a = Max(runs[k].off, off0);
			int32		b = Min(runs[k].off + runs[k].len, off0 + n);

			out_runs[j].off = a - off0;
			out_runs[j].len = b - a;
			j++;
		}
	}

	/* copy the 2-bit codes, realigning them so that offset off0 becomes 0 */
	out_bytes = DNA_BASES_BYTES(n);
	shift = (off0 & 3) << 1;
	if (shift == 0)
		memcpy(dst, src, out_bytes);
	else
	{
		for (j = 0; j < (int32) out_bytes; j++)
		{
			uint8		lo = src[j] >> shift;
			uint8		hi = (j + 1 < byte_count) ? (uint8) (src[j + 1] << (8 - shift)) : 0;

			dst[j] = lo | hi;
		}
	}
	/* keep the encoding canonical: clear bits after the last position */
	if (n & 3)
		dst[out_bytes - 1] &= (uint8) ((1 << ((n & 3) << 1)) - 1);

	if (runs_v)
		pfree(runs_v);
	pfree(bases_v);
	return res;
}

/* ------------------------------------------------------------------------
 * Type input / output
 * ------------------------------------------------------------------------ */

PG_FUNCTION_INFO_V1(dna_in);
Datum
dna_in(PG_FUNCTION_ARGS)
{
	char	   *str = PG_GETARG_CSTRING(0);
	GenomicRegion r;
	const char *p;
	const char *letters;
	Size		n;

	region_parse(str, &p, str, "dna", &r);
	if (*p != ' ' && *p != '\t')
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
				 errmsg("invalid input syntax for type dna: \"%s\"", str),
				 errhint("Expected a region, a space and the letters, "
						 "e.g. '2:1001-1007 GATTACA'.")));
	while (*p == ' ' || *p == '\t')
		p++;
	letters = p;
	while (*p && *p != ' ' && *p != '\t' && *p != '\n' && *p != '\r')
		p++;
	n = p - letters;
	while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r')
		p++;
	if (*p != '\0')
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
				 errmsg("invalid input syntax for type dna: unexpected text after the letters")));
	if (n != (Size) region_length(&r))
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("dna region %s has %d positions but %zu letters were given",
						region_to_cstring(&r), region_length(&r), n)));

	PG_RETURN_DNA_P(dna_from_letters(&r, letters, (int32) n, "the dna input"));
}

PG_FUNCTION_INFO_V1(dna_out);
Datum
dna_out(PG_FUNCTION_ARGS)
{
	Dna		   *d = PG_GETARG_DNA_P(0);
	int32		n = DNA_LENGTH(d);
	StringInfoData buf;
	DnaIter		it;
	int32		i;
	char	   *p;

	GenomicRegion r;

	dna_region(d, &r);
	initStringInfo(&buf);
	region_append(&buf, &r);
	appendStringInfoChar(&buf, ' ');
	enlargeStringInfo(&buf, n);
	p = buf.data + buf.len;
	dna_iter_init(&it, d);
	for (i = 0; i < n; i++)
		p[i] = dna_code_letter[dna_iter_next(&it)];
	buf.len += n;
	buf.data[buf.len] = '\0';
	PG_RETURN_CSTRING(buf.data);
}

/* ------------------------------------------------------------------------
 * SQL functions
 * ------------------------------------------------------------------------ */

/* dna(r genomic_region, letters text) -> dna */
PG_FUNCTION_INFO_V1(dna_make);
Datum
dna_make(PG_FUNCTION_ARGS)
{
	GenomicRegion *r = PG_GETARG_GENOMIC_REGION_P(0);
	text	   *t = PG_GETARG_TEXT_PP(1);
	Size		n = VARSIZE_ANY_EXHDR(t);

	if (n != (Size) region_length(r))
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("dna region %s has %d positions but %zu letters were given",
						region_to_cstring(r), region_length(r), n)));
	PG_RETURN_DNA_P(dna_from_letters(r, VARDATA_ANY(t), (int32) n, "the letters"));
}

/* region(dna) -> genomic_region: reads the 16-byte header only */
PG_FUNCTION_INFO_V1(dna_region_fn);
Datum
dna_region_fn(PG_FUNCTION_ARGS)
{
	DnaHeader	h;
	GenomicRegion *r = palloc(sizeof(GenomicRegion));

	fetch_header(PG_GETARG_DATUM(0), &h);
	r->chrom = h.chrom;
	r->start = h.start;
	r->end = h.end;
	PG_RETURN_GENOMIC_REGION_P(r);
}

/* length(dna) -> int: reads the 16-byte header only */
PG_FUNCTION_INFO_V1(dna_length_fn);
Datum
dna_length_fn(PG_FUNCTION_ARGS)
{
	DnaHeader	h;

	fetch_header(PG_GETARG_DATUM(0), &h);
	PG_RETURN_INT32(h.end - h.start + 1);
}

/* substr(dna, r genomic_region) -> dna: reads only the bytes of r */
PG_FUNCTION_INFO_V1(dna_substr);
Datum
dna_substr(PG_FUNCTION_ARGS)
{
	PG_RETURN_DNA_P(dna_fetch_slice(PG_GETARG_DATUM(0),
									PG_GETARG_GENOMIC_REGION_P(1)));
}

/* get(dna, pos int) -> text: the letter at an absolute position (one-letter slice) */
PG_FUNCTION_INFO_V1(dna_get);
Datum
dna_get(PG_FUNCTION_ARGS)
{
	DnaHeader	h;
	int32		pos = PG_GETARG_INT32(1);
	GenomicRegion r;
	Dna		   *one;
	char		c;

	fetch_header(PG_GETARG_DATUM(0), &h);
	if (pos < h.start || pos > h.end)
		PG_RETURN_NULL();
	r.chrom = h.chrom;
	r.start = pos;
	r.end = pos;
	one = dna_fetch_slice(PG_GETARG_DATUM(0), &r);
	c = dna_code_letter[dna_code_at(one, 0)];
	PG_RETURN_TEXT_P(cstring_to_text_with_len(&c, 1));
}

/* dna = dna: same region and same letters.  The encoding is canonical, so the
 * bytes can be compared directly. */
static bool
dna_equal_internal(FunctionCallInfo fcinfo)
{
	Datum		a = PG_GETARG_DATUM(0);
	Datum		b = PG_GETARG_DATUM(1);
	Dna		   *da,
			   *db;

	if (toast_raw_datum_size(a) != toast_raw_datum_size(b))
		return false;
	da = DatumGetDnaP(a);
	db = DatumGetDnaP(b);
	return VARSIZE(da) == VARSIZE(db) &&
		memcmp(VARDATA(da), VARDATA(db), VARSIZE(da) - VARHDRSZ) == 0;
}

PG_FUNCTION_INFO_V1(dna_eq);
Datum
dna_eq(PG_FUNCTION_ARGS)
{
	PG_RETURN_BOOL(dna_equal_internal(fcinfo));
}

PG_FUNCTION_INFO_V1(dna_ne);
Datum
dna_ne(PG_FUNCTION_ARGS)
{
	PG_RETURN_BOOL(!dna_equal_internal(fcinfo));
}
