-- GIN support functions for genotype @> genotype (Harry).
-- Keys are bigint values packing (chromosome, absolute position, value 1 or 2).

CREATE FUNCTION genotype_gin_extract_value(genotype, internal, internal)
RETURNS internal
AS 'MODULE_PATHNAME'
LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

CREATE FUNCTION genotype_gin_extract_query(genotype, internal, int2, internal, internal, internal, internal)
RETURNS internal
AS 'MODULE_PATHNAME'
LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

CREATE FUNCTION genotype_gin_consistent(internal, int2, genotype, int4, internal, internal, internal, internal)
RETURNS bool
AS 'MODULE_PATHNAME'
LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

CREATE OPERATOR CLASS genotype_gin_ops
DEFAULT FOR TYPE genotype USING gin AS
    OPERATOR 1 @> (genotype, genotype),
    FUNCTION 2 genotype_gin_extract_value(genotype, internal, internal),
    FUNCTION 3 genotype_gin_extract_query(genotype, internal, int2, internal, internal, internal, internal),
    FUNCTION 4 genotype_gin_consistent(internal, int2, genotype, int4, internal, internal, internal, internal),
    STORAGE bigint;

-- Selectivity estimators for @>: without them the planner guesses that half of
-- the rows match and never chooses the GIN index (Q1 stays a full scan).
ALTER OPERATOR @> (genotype, genotype) SET (RESTRICT = contsel, JOIN = contjoinsel);
