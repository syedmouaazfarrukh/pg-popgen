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


CREATE FUNCTION genetic_distance_trans(internal, genotype, genotype)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

CREATE FUNCTION genetic_distance_final(internal)
    RETURNS float8
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

CREATE FUNCTION genetic_distance_combine(internal, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE PARALLEL SAFE;

CREATE FUNCTION genetic_distance_serialize(internal)
    RETURNS bytea
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

CREATE FUNCTION genetic_distance_deserialize(bytea, internal)
    RETURNS internal
AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- L'agrégat
CREATE AGGREGATE genetic_distance(genotype, genotype) (
    STYPE        = internal,
    SFUNC        = genetic_distance_trans,
    COMBINEFUNC  = genetic_distance_combine,
    SERIALFUNC   = genetic_distance_serialize,
    DESERIALFUNC = genetic_distance_deserialize,
    FINALFUNC    = genetic_distance_final,
    PARALLEL     = SAFE
);