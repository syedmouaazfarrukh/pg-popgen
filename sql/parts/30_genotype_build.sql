-- This is the SQL entry point for comparing two DNA copies with a reference.
-- The SQL name is genotype; the C implementation is genotype_build in genotype_build.c.
-- All three DNA values must cover the same region.
-- At each position, count copies that differ from the reference: 0, 1 or 2.
-- If either copy is N, store ?. A readable pair with reference N is rejected.
-- IMMUTABLE: repeat inputs give repeat results. STRICT: a NULL input gives NULL.
-- PARALLEL SAFE allows this function to run in a PostgreSQL parallel worker.
CREATE FUNCTION genotype(c1 dna, c2 dna, ref dna) RETURNS genotype
  AS 'MODULE_PATHNAME', 'genotype_build' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

-- Save a short description that users can inspect in PostgreSQL.
COMMENT ON FUNCTION genotype(dna, dna, dna) IS
  'Builds runs directly; equal regions required; unknown copy yields ?; rejects reference N when both copies are readable';
