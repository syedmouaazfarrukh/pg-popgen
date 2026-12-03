/*
 * genomic_region.c -- the genomic_region type: input/output, accessors, operators.
 *
 * Owner: YANIS.  See include/region.h for the representation and the coordinate
 * contract.
 */
#include "postgres.h"

#include <ctype.h>
#include <limits.h>

#include "common/hashfn.h"
#include "fmgr.h"
#include "libpq/pqformat.h"
#include "utils/builtins.h"

#include "region.h"

/* ------------------------------------------------------------------------
 * C helpers (shared with dna.c and the other modules)
 * ------------------------------------------------------------------------ */

/*
 * Read one positive decimal integer (no sign, no spaces) that fits in int32.
 * Returns false if there is no digit or if the value overflows.
 */
static bool
parse_int32(const char **p, int32 *out)
{
	const char *s = *p;
	int64		v = 0;

	if (!isdigit((unsigned char) *s))
		return false;
	while (isdigit((unsigned char) *s))
	{
		v = v * 10 + (*s - '0');
		if (v > PG_INT32_MAX)
			return false;
		s++;
	}
	*out = (int32) v;
	*p = s;
	return true;
}

void
region_make(int32 chrom, int32 start, int32 end, GenomicRegion *out)
{
	if (chrom < 1)
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("chromosome number must be at least 1, got %d", chrom)));
	if (start < 1)
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("region start must be at least 1, got %d", start)));
	if (start > end)
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("region start %d exceeds its end %d", start, end)));
	out->chrom = chrom;
	out->start = start;
	out->end = end;
}

void
region_parse(const char *str, const char **endptr, const char *whole,
			 const char *typname, GenomicRegion *out)
{
	const char *p = str;
	int32		chrom,
				start,
				end;

	while (*p == ' ' || *p == '\t')
		p++;

	if (!parse_int32(&p, &chrom) || *p != ':')
		goto syntax;
	p++;
	if (!parse_int32(&p, &start))
		goto syntax;
	if (*p == '-')
	{
		p++;
		if (!parse_int32(&p, &end))
			goto syntax;
	}
	else
		end = start;			/* '2:7' is '2:7-7' */

	if (chrom == 0 || start == 0 || start > end)
	{
		if (start > end)
			ereport(ERROR,
					(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
					 errmsg("invalid %s \"%s\": start %d exceeds end %d",
							typname, whole, start, end)));
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("invalid %s \"%s\": chromosome and positions start at 1",
						typname, whole)));
	}

	out->chrom = chrom;
	out->start = start;
	out->end = end;
	*endptr = p;
	return;

syntax:
	ereport(ERROR,
			(errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
			 errmsg("invalid input syntax for type %s: \"%s\"", typname, whole),
			 errhint("Expected chromosome:start-end or chromosome:position, "
					 "with positive integers, e.g. '2:1000-2000' or '2:7'.")));
}

void
region_append(StringInfo buf, const GenomicRegion *r)
{
	if (r->start == r->end)
		appendStringInfo(buf, "%d:%d", r->chrom, r->start);
	else
		appendStringInfo(buf, "%d:%d-%d", r->chrom, r->start, r->end);
}

char *
region_to_cstring(const GenomicRegion *r)
{
	StringInfoData buf;

	initStringInfo(&buf);
	region_append(&buf, r);
	return buf.data;
}

void
region_check_inside(const GenomicRegion *outer, const GenomicRegion *inner)
{
	if (!region_contains(outer, inner))
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("region %s is not inside region %s",
						region_to_cstring(inner), region_to_cstring(outer))));
}

/* ------------------------------------------------------------------------
 * Type input / output
 * ------------------------------------------------------------------------ */

PG_FUNCTION_INFO_V1(genomic_region_in);
Datum
genomic_region_in(PG_FUNCTION_ARGS)
{
	char	   *str = PG_GETARG_CSTRING(0);
	GenomicRegion *r = palloc(sizeof(GenomicRegion));
	const char *end;

	region_parse(str, &end, str, "genomic_region", r);
	while (*end == ' ' || *end == '\t')
		end++;
	if (*end != '\0')
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
				 errmsg("invalid input syntax for type genomic_region: \"%s\"", str),
				 errdetail("Unexpected text after the region.")));
	PG_RETURN_GENOMIC_REGION_P(r);
}

PG_FUNCTION_INFO_V1(genomic_region_out);
Datum
genomic_region_out(PG_FUNCTION_ARGS)
{
	GenomicRegion *r = PG_GETARG_GENOMIC_REGION_P(0);

	PG_RETURN_CSTRING(region_to_cstring(r));
}

/* Binary I/O (COPY ... BINARY): three int4, validated again on receive. */
PG_FUNCTION_INFO_V1(genomic_region_recv);
Datum
genomic_region_recv(PG_FUNCTION_ARGS)
{
	StringInfo	buf = (StringInfo) PG_GETARG_POINTER(0);
	GenomicRegion *r = palloc(sizeof(GenomicRegion));
	int32		chrom = pq_getmsgint(buf, 4);
	int32		start = pq_getmsgint(buf, 4);
	int32		end = pq_getmsgint(buf, 4);

	region_make(chrom, start, end, r);
	PG_RETURN_GENOMIC_REGION_P(r);
}

PG_FUNCTION_INFO_V1(genomic_region_send);
Datum
genomic_region_send(PG_FUNCTION_ARGS)
{
	GenomicRegion *r = PG_GETARG_GENOMIC_REGION_P(0);
	StringInfoData buf;

	pq_begintypsend(&buf);
	pq_sendint32(&buf, r->chrom);
	pq_sendint32(&buf, r->start);
	pq_sendint32(&buf, r->end);
	PG_RETURN_BYTEA_P(pq_endtypsend(&buf));
}

/* ------------------------------------------------------------------------
 * Constructor and accessors
 * ------------------------------------------------------------------------ */

/* genomic_region(chrom, start, end) */
PG_FUNCTION_INFO_V1(genomic_region_make);
Datum
genomic_region_make(PG_FUNCTION_ARGS)
{
	GenomicRegion *r = palloc(sizeof(GenomicRegion));

	region_make(PG_GETARG_INT32(0), PG_GETARG_INT32(1), PG_GETARG_INT32(2), r);
	PG_RETURN_GENOMIC_REGION_P(r);
}

PG_FUNCTION_INFO_V1(genomic_region_chrom);
Datum
genomic_region_chrom(PG_FUNCTION_ARGS)
{
	PG_RETURN_INT32(PG_GETARG_GENOMIC_REGION_P(0)->chrom);
}

PG_FUNCTION_INFO_V1(genomic_region_start);
Datum
genomic_region_start(PG_FUNCTION_ARGS)
{
	PG_RETURN_INT32(PG_GETARG_GENOMIC_REGION_P(0)->start);
}

PG_FUNCTION_INFO_V1(genomic_region_end);
Datum
genomic_region_end(PG_FUNCTION_ARGS)
{
	PG_RETURN_INT32(PG_GETARG_GENOMIC_REGION_P(0)->end);
}

/* length(genomic_region): number of positions, end - start + 1 */
PG_FUNCTION_INFO_V1(genomic_region_length);
Datum
genomic_region_length(PG_FUNCTION_ARGS)
{
	PG_RETURN_INT32(region_length(PG_GETARG_GENOMIC_REGION_P(0)));
}

/* ------------------------------------------------------------------------
 * Operators
 * ------------------------------------------------------------------------ */

#define REGION_BOOL_FN(name, expr) \
PG_FUNCTION_INFO_V1(name); \
Datum \
name(PG_FUNCTION_ARGS) \
{ \
	GenomicRegion *a = PG_GETARG_GENOMIC_REGION_P(0); \
	GenomicRegion *b = PG_GETARG_GENOMIC_REGION_P(1); \
	PG_RETURN_BOOL(expr); \
}

REGION_BOOL_FN(genomic_region_overlaps, region_overlaps(a, b))
REGION_BOOL_FN(genomic_region_contains, region_contains(a, b))
REGION_BOOL_FN(genomic_region_contained, region_contains(b, a))
REGION_BOOL_FN(genomic_region_eq, region_equals(a, b))
REGION_BOOL_FN(genomic_region_ne, !region_equals(a, b))
REGION_BOOL_FN(genomic_region_lt, region_cmp_internal(a, b) < 0)
REGION_BOOL_FN(genomic_region_le, region_cmp_internal(a, b) <= 0)
REGION_BOOL_FN(genomic_region_gt, region_cmp_internal(a, b) > 0)
REGION_BOOL_FN(genomic_region_ge, region_cmp_internal(a, b) >= 0)

/* btree support: lets ORDER BY, GROUP BY, DISTINCT and merge joins use regions */
PG_FUNCTION_INFO_V1(genomic_region_cmp);
Datum
genomic_region_cmp(PG_FUNCTION_ARGS)
{
	PG_RETURN_INT32(region_cmp_internal(PG_GETARG_GENOMIC_REGION_P(0),
										PG_GETARG_GENOMIC_REGION_P(1)));
}

/* hash support: lets = be used in hash joins and hash aggregation */
PG_FUNCTION_INFO_V1(genomic_region_hash);
Datum
genomic_region_hash(PG_FUNCTION_ARGS)
{
	GenomicRegion *r = PG_GETARG_GENOMIC_REGION_P(0);

	return hash_any((const unsigned char *) r, sizeof(GenomicRegion));
}
