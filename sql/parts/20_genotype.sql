-- Mouaaz: region + maximal positive-length runs; no expanded compute operations.
CREATE TYPE genotype;
CREATE FUNCTION genotype_in(cstring) RETURNS genotype
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genotype_out(genotype) RETURNS cstring
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE TYPE genotype (
  INPUT = genotype_in, OUTPUT = genotype_out,
  INTERNALLENGTH = variable, ALIGNMENT = int4, STORAGE = external
);
CREATE FUNCTION region(genotype) RETURNS genomic_region
  AS 'MODULE_PATHNAME', 'genotype_region_fn' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION length(genotype) RETURNS int
  AS 'MODULE_PATHNAME', 'genotype_length_fn' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION get(genotype, pos int) RETURNS smallint
  AS 'MODULE_PATHNAME', 'genotype_get' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION substr(genotype, r genomic_region) RETURNS genotype
  AS 'MODULE_PATHNAME', 'genotype_substr' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
-- Four columns match the four categories and course example (handout says three).
CREATE FUNCTION counts(genotype, OUT n0 bigint, OUT n1 bigint,
                       OUT n2 bigint, OUT n_unknown bigint) RETURNS record
  AS 'MODULE_PATHNAME', 'genotype_counts' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE FUNCTION genotype_contains(genotype, genotype) RETURNS boolean
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
CREATE OPERATOR @> (
  LEFTARG = genotype, RIGHTARG = genotype, FUNCTION = genotype_contains
);
COMMENT ON TYPE genotype IS 'Run-length encoded 0/1/2/? values over an inclusive genomic region';
COMMENT ON FUNCTION get(genotype, int) IS 'Absolute position; NULL for unknown or out of region';
