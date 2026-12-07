-- Count readable DNA letters at each position as each sequence is added.
CREATE FUNCTION reference_trans(internal, dna)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

-- Build the reference DNA by choosing the most common readable letter at each position.
CREATE FUNCTION reference_final(internal)
    RETURNS dna
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

-- Merge the letter counts from two partial reference states.
CREATE FUNCTION reference_combine(internal, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

-- Convert the reference state into bytes for transfer between parallel workers and the leader.
CREATE FUNCTION reference_serialize(internal)
    RETURNS bytea
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Restore a reference state from its serialized bytes.
CREATE FUNCTION reference_deserialize(bytea, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Combine DNA sequences into one reference using the functions above.
CREATE AGGREGATE reference(dna) (
    STYPE        = internal,
    SFUNC        = reference_trans,
    COMBINEFUNC  = reference_combine,
    SERIALFUNC   = reference_serialize,
    DESERIALFUNC = reference_deserialize,
    FINALFUNC    = reference_final,
    PARALLEL     = SAFE
);


-- Add genotype differences and count positions where both values are known.
CREATE FUNCTION genetic_distance_trans(internal, genotype, genotype)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

-- Divide the total difference by twice the known-position count, returning NULL if none are known.
CREATE FUNCTION genetic_distance_final(internal)
    RETURNS float8
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

-- Merge the difference totals and known-position counts from two partial states.
CREATE FUNCTION genetic_distance_combine(internal, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

-- Convert the distance state into bytes for transfer between parallel workers and the leader.
CREATE FUNCTION genetic_distance_serialize(internal)
    RETURNS bytea
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Restore a distance state from its serialized bytes.
CREATE FUNCTION genetic_distance_deserialize(bytea, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Calculate one genetic distance across the supplied chromosome pairs.
CREATE AGGREGATE genetic_distance(genotype, genotype) (
    STYPE        = internal,
    SFUNC        = genetic_distance_trans,
    COMBINEFUNC  = genetic_distance_combine,
    SERIALFUNC   = genetic_distance_serialize,
    DESERIALFUNC = genetic_distance_deserialize,
    FINALFUNC    = genetic_distance_final,
    PARALLEL     = SAFE
);
