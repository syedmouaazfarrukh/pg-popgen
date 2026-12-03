-- 00_regions.sql -- the genomic_region type (owner: YANIS)
-- '2:1000-2000' = chromosome 2, positions 1000..2000 (1-based, both ends included);
-- '2:7' = '2:7-7'.

CREATE TYPE genomic_region;

CREATE FUNCTION genomic_region_in(cstring) RETURNS genomic_region
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_out(genomic_region) RETURNS cstring
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_recv(internal) RETURNS genomic_region
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_send(genomic_region) RETURNS bytea
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Three int4 (chrom, start, end): fixed 12 bytes, no varlena header needed.
CREATE TYPE genomic_region (
  INPUT          = genomic_region_in,
  OUTPUT         = genomic_region_out,
  RECEIVE        = genomic_region_recv,
  SEND           = genomic_region_send,
  INTERNALLENGTH = 12,
  ALIGNMENT      = int4,
  STORAGE        = plain
);
COMMENT ON TYPE genomic_region IS
  'chromosome and inclusive 1-based interval of positions, e.g. 2:1000-2000 or 2:7';

-- Constructor and accessors -------------------------------------------------

CREATE FUNCTION genomic_region(chrom int, start int, "end" int) RETURNS genomic_region
  AS 'MODULE_PATHNAME', 'genomic_region_make' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION chrom(genomic_region) RETURNS int
  AS 'MODULE_PATHNAME', 'genomic_region_chrom' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION start(genomic_region) RETURNS int
  AS 'MODULE_PATHNAME', 'genomic_region_start' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION "end"(genomic_region) RETURNS int
  AS 'MODULE_PATHNAME', 'genomic_region_end' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION length(genomic_region) RETURNS int
  AS 'MODULE_PATHNAME', 'genomic_region_length' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Operators ----------------------------------------------------------------

CREATE FUNCTION genomic_region_overlaps(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_contains(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_contained(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_eq(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_ne(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_lt(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_le(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_gt(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_ge(genomic_region, genomic_region) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_cmp(genomic_region, genomic_region) RETURNS int
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genomic_region_hash(genomic_region) RETURNS int
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- r1 && r2: same chromosome and at least one position in common
CREATE OPERATOR && (
  LEFTARG = genomic_region, RIGHTARG = genomic_region,
  FUNCTION = genomic_region_overlaps,
  COMMUTATOR = &&, RESTRICT = areasel, JOIN = areajoinsel
);
-- r1 @> r2: r1 contains r2
CREATE OPERATOR @> (
  LEFTARG = genomic_region, RIGHTARG = genomic_region,
  FUNCTION = genomic_region_contains,
  COMMUTATOR = <@, RESTRICT = contsel, JOIN = contjoinsel
);
-- r1 <@ r2: r1 is contained in r2
CREATE OPERATOR <@ (
  LEFTARG = genomic_region, RIGHTARG = genomic_region,
  FUNCTION = genomic_region_contained,
  COMMUTATOR = @>, RESTRICT = contsel, JOIN = contjoinsel
);
-- r1 = r2: same chromosome, start and end
CREATE OPERATOR = (
  LEFTARG = genomic_region, RIGHTARG = genomic_region,
  FUNCTION = genomic_region_eq,
  COMMUTATOR = =, NEGATOR = <>,
  RESTRICT = eqsel, JOIN = eqjoinsel, HASHES, MERGES
);
CREATE OPERATOR <> (
  LEFTARG = genomic_region, RIGHTARG = genomic_region,
  FUNCTION = genomic_region_ne,
  COMMUTATOR = <>, NEGATOR = =,
  RESTRICT = neqsel, JOIN = neqjoinsel
);
-- Ordering by (chrom, start, end), so regions can be sorted, grouped and joined.
CREATE OPERATOR < (
  LEFTARG = genomic_region, RIGHTARG = genomic_region, FUNCTION = genomic_region_lt,
  COMMUTATOR = >, NEGATOR = >=, RESTRICT = scalarltsel, JOIN = scalarltjoinsel
);
CREATE OPERATOR <= (
  LEFTARG = genomic_region, RIGHTARG = genomic_region, FUNCTION = genomic_region_le,
  COMMUTATOR = >=, NEGATOR = >, RESTRICT = scalarlesel, JOIN = scalarlejoinsel
);
CREATE OPERATOR > (
  LEFTARG = genomic_region, RIGHTARG = genomic_region, FUNCTION = genomic_region_gt,
  COMMUTATOR = <, NEGATOR = <=, RESTRICT = scalargtsel, JOIN = scalargtjoinsel
);
CREATE OPERATOR >= (
  LEFTARG = genomic_region, RIGHTARG = genomic_region, FUNCTION = genomic_region_ge,
  COMMUTATOR = <=, NEGATOR = <, RESTRICT = scalargesel, JOIN = scalargejoinsel
);

CREATE OPERATOR CLASS genomic_region_btree_ops
  DEFAULT FOR TYPE genomic_region USING btree AS
    OPERATOR 1 <,
    OPERATOR 2 <=,
    OPERATOR 3 =,
    OPERATOR 4 >=,
    OPERATOR 5 >,
    FUNCTION 1 genomic_region_cmp(genomic_region, genomic_region);

CREATE OPERATOR CLASS genomic_region_hash_ops
  DEFAULT FOR TYPE genomic_region USING hash AS
    OPERATOR 1 =,
    FUNCTION 1 genomic_region_hash(genomic_region);
