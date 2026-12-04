-- Luqman: reference(dna) and genetic_distance(genotype, genotype) aggregates.

CREATE FUNCTION reference_hello()
    RETURNS text
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

CREATE FUNCTION reference_trans(internal, dna)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

CREATE FUNCTION reference_final(internal)
    RETURNS dna
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

CREATE FUNCTION reference_combine(internal, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

CREATE FUNCTION reference_serialize(internal)
    RETURNS bytea
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

CREATE FUNCTION reference_deserialize(bytea, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Enfin, l'agrégat lui-même !
CREATE AGGREGATE reference(dna) (
    STYPE        = internal,
    SFUNC        = reference_trans,
    COMBINEFUNC  = reference_combine,
    SERIALFUNC   = reference_serialize,
    DESERIALFUNC = reference_deserialize,
    FINALFUNC    = reference_final,
    PARALLEL     = SAFE
);