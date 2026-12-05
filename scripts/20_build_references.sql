-- 20_build_references.sql -- fill reference_seq from individual_seq   (owner: Luqman)
--
-- Prerequisites:
--   10_build_sequences.sql has already filled individual_seq.
-- Then:
--   psql -X -v ON_ERROR_STOP=1 -d <db> -f scripts/20_build_references.sql
--
-- For each (species, chromosome) group, reference(seq) aggregates all copies
-- (two per individual) and picks the most common letter at each position.
-- Ties go A > C > G > T; a position gets N only if every copy is unreadable.

\set ON_ERROR_STOP on

BEGIN;

TRUNCATE reference_seq;

INSERT INTO reference_seq (species, seq)
SELECT i.species,
       reference(q.seq)
FROM individual_seq q
         JOIN individual i ON i.id = q.ind_id
GROUP BY i.species, chrom(region(q.seq));

-- Validation: expect one row per (species, chromosome).
DO $$
DECLARE
n_rows bigint;
  n_expected bigint;
BEGIN
SELECT count(*) INTO n_rows FROM reference_seq;
SELECT sum(cardinality(chromosomes)) INTO n_expected FROM species;
IF n_rows <> n_expected THEN
    RAISE EXCEPTION 'reference_seq: % rows (expected %)', n_rows, n_expected;
END IF;
  RAISE NOTICE 'reference_seq: % rows, one per (species, chromosome)', n_rows;
END $$;

COMMIT;

ANALYZE reference_seq;

-- Quick summary: one row per species and chromosome.
SELECT species, region(seq) AS region, length(seq) AS length
FROM reference_seq
ORDER BY species, region(seq);