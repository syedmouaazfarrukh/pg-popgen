-- region + maximal positive-length runs
CREATE TYPE genotype;


-- Read text such as '2:101-106 00111?' and turn it into stored runs.
CREATE FUNCTION genotype_in(cstring)
  RETURNS genotype
  AS 'MODULE_PATHNAME' 
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;


-- Convert stored runs back into readable text when PostgreSQL displays the value.
CREATE FUNCTION genotype_out(genotype) RETURNS cstring
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;


-- Finish defining the type now that its input/output functions exist.
CREATE TYPE genotype (
  INPUT = genotype_in, OUTPUT = genotype_out,
  INTERNALLENGTH = variable, ALIGNMENT = int4, STORAGE = external
);


-- SQL region(g) calls genotype_region_fn in C and returns the chromosome/start/end.
CREATE FUNCTION region(genotype) RETURNS genomic_region
  AS 'MODULE_PATHNAME', 'genotype_region_fn' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;


-- Return the number of genomic positions, not the number of runs or bytes.
CREATE FUNCTION length(genotype) RETURNS int
  AS 'MODULE_PATHNAME', 'genotype_length_fn' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;


-- Read one absolute position. Unknown or out-of-range positions return SQL NULL.
CREATE FUNCTION get(genotype, pos int) RETURNS smallint
  AS 'MODULE_PATHNAME', 'genotype_get' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Keep only the requested region; it must fit inside the original genotype.
CREATE FUNCTION substr(genotype, r genomic_region) RETURNS genotype
  AS 'MODULE_PATHNAME', 'genotype_substr' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Four columns match the four categories and course example
-- OUT names the columns of the returned row: counts of 0, 1, 2 and ?.
CREATE FUNCTION counts(genotype, OUT n0 bigint, OUT n1 bigint,
                       OUT n2 bigint, OUT n_unknown bigint) RETURNS record
  AS 'MODULE_PATHNAME', 'genotype_counts' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Check the exact matching rule: the second genotype is a pattern; its ? values are wildcards.
CREATE FUNCTION genotype_contains(genotype, genotype) RETURNS boolean
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Let users write g @> pattern instead of genotype_contains(g, pattern).
CREATE OPERATOR @> (
  LEFTARG = genotype, RIGHTARG = genotype, FUNCTION = genotype_contains
);

-- These descriptions are saved in PostgreSQL itself and these are not source-code comments.
COMMENT ON TYPE genotype IS 'Run-length encoded 0/1/2/? values over an inclusive genomic region';

COMMENT ON FUNCTION get(genotype, int) IS 'Absolute position; NULL for unknown or out of region';
