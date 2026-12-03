CREATE FUNCTION genotype(c1 dna, c2 dna, ref dna) RETURNS genotype
  AS 'MODULE_PATHNAME', 'genotype_build' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;
COMMENT ON FUNCTION genotype(dna, dna, dna) IS
  'Builds runs directly; equal regions required; rejects reference N with a readable copy';
