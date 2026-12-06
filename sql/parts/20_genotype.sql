-- Mouaaz: region + maximal positive-length runs; no expanded compute operations.
-- Reserve the type name first, so the input/output functions can refer to it.
CREATE TYPE genotype;


-- Read text such as '2:101-106 00111?' and turn it into stored runs.
-- MODULE_PATHNAME is replaced with our extension library path during installation.
-- With no second name after AS, PostgreSQL looks for the C function with this SQL name.
-- LANGUAGE C: the implementation is in C, rather than a SQL function body.
-- IMMUTABLE: the same inputs always give the same result.
-- STRICT: a SQL NULL argument gives NULL without calling our C function.
-- PARALLEL SAFE: PostgreSQL may call this function inside parallel workers.
CREATE FUNCTION genotype_in(cstring)
  RETURNS genotype
  AS 'MODULE_PATHNAME' 
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Convert stored runs back into readable text when PostgreSQL displays the value.
CREATE FUNCTION genotype_out(genotype) RETURNS cstring
  AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Finish defining the type now that its input/output functions exist.
-- variable: the stored size depends on how many runs we have.
-- int4: declare 4-byte alignment for this type.
-- external: PostgreSQL may store large values out of the main row, without compressing them.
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

-- Four columns match the four categories and course example (handout says three).
-- OUT names the columns of the returned row: counts of 0, 1, 2 and ?.
-- Only the genotype is an input; callers do not supply the OUT arguments.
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

-- These descriptions are saved in PostgreSQL itself; they are not source-code comments.
COMMENT ON TYPE genotype IS 'Run-length encoded 0/1/2/? values over an inclusive genomic region';

COMMENT ON FUNCTION get(genotype, int) IS 'Absolute position; NULL for unknown or out of region';
