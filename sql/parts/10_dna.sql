-- 10_dna.sql -- the dna type (owner: YANIS)
-- '2:1001-1007 GATTACA' = a region, a space, one letter A/C/G/T/N per position.
-- Stored as 2 bits per letter plus a list of N runs (see include/dna.h).

CREATE TYPE dna;

CREATE FUNCTION dna_in(cstring) RETURNS dna
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION dna_out(dna) RETURNS cstring
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Variable length.  STORAGE = external: large values go to TOAST uncompressed, so
-- length() and substr() can fetch just the chunks they need (a compressed value
-- would have to be decompressed from its start).  The 2-bit packing already
-- removes most of the redundancy that compression would find.
CREATE TYPE dna (
  INPUT          = dna_in,
  OUTPUT         = dna_out,
  INTERNALLENGTH = variable,
  ALIGNMENT      = int4,
  STORAGE        = external
);
COMMENT ON TYPE dna IS
  'DNA letters (A, C, G, T, N) over a genomic region, packed 2 bits per letter';

-- dna(region, letters): exactly one letter per position of the region, else error
CREATE FUNCTION dna(r genomic_region, letters text) RETURNS dna
  AS 'MODULE_PATHNAME', 'dna_make' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- region, length and substr read only the bytes they need (header / slice).
CREATE FUNCTION region(dna) RETURNS genomic_region
  AS 'MODULE_PATHNAME', 'dna_region_fn' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION length(dna) RETURNS int
  AS 'MODULE_PATHNAME', 'dna_length_fn' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION substr(dna, r genomic_region) RETURNS dna
  AS 'MODULE_PATHNAME', 'dna_substr' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- get(dna, pos): the letter at an absolute position, NULL outside the region
CREATE FUNCTION get(dna, pos int) RETURNS text
  AS 'MODULE_PATHNAME', 'dna_get' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- dna = dna: same region and same letters (useful to compare two reference builds)
CREATE FUNCTION dna_eq(dna, dna) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION dna_ne(dna, dna) RETURNS bool
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE OPERATOR = (
  LEFTARG = dna, RIGHTARG = dna, FUNCTION = dna_eq,
  COMMUTATOR = =, NEGATOR = <>, RESTRICT = eqsel, JOIN = eqjoinsel
);
CREATE OPERATOR <> (
  LEFTARG = dna, RIGHTARG = dna, FUNCTION = dna_ne,
  COMMUTATOR = <>, NEGATOR = =, RESTRICT = neqsel, JOIN = neqjoinsel
);
