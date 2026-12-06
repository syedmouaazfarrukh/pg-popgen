-- Mouaaz: run after 10_build_sequences.sql and Luqman's reference build.
-- Uses the original table names; pairs by individual AND exact chromosome region.
-- Validates missing/duplicate inputs before replacing the derived table.
-- Stop this psql script at the first error instead of continuing with incomplete data.
\set ON_ERROR_STOP on

-- Keep validation and replacement together: an error rolls back this transaction.
BEGIN;
-- Build a temporary checklist: one expected row per individual and chromosome.
-- ON COMMIT DROP removes this working table when we commit.
CREATE TEMP TABLE popgen_genotype_pairs ON COMMIT DROP AS
-- Name the two copies c1/c2 and attach the matching species reference.
-- ::genomic_region converts the chromosome text from the species metadata.
SELECT i.id, s.id AS species, s.chromosomes[k]::genomic_region AS r,
       a.seq AS c1, b.seq AS c2, ref.seq AS reference
FROM individual i JOIN species s ON s.id = i.species
-- Visit each entry in this species chromosome array; k is the array index.
CROSS JOIN LATERAL generate_subscripts(s.chromosomes, 1) k
-- Keep expected rows even when a copy is missing (LEFT JOIN leaves a NULL).
-- That lets the checks below detect missing data rather than silently skipping it.
LEFT JOIN individual_seq a ON a.ind_id = i.id AND a.copy = 1
    AND region(a.seq) = s.chromosomes[k]::genomic_region
-- Find copy 2 for the same animal and exact region.
LEFT JOIN individual_seq b ON b.ind_id = i.id AND b.copy = 2
    AND region(b.seq) = s.chromosomes[k]::genomic_region
-- References belong to a species; also require the exact chromosome region.
LEFT JOIN reference_seq ref ON ref.species = s.id
    AND region(ref.seq) = s.chromosomes[k]::genomic_region;
-- Run a short PL/pgSQL validation block before changing the genotype table.
DO $$
DECLARE expected bigint; actual bigint; missing bigint;

BEGIN
    -- Count how many genotype rows we should have across all individuals.
    SELECT sum(cardinality(s.chromosomes)) INTO expected
    FROM individual i JOIN species s ON s.id = i.species;
    -- Count assembled rows, and separately count rows with a missing copy/reference.
    SELECT count(*), count(*) FILTER (WHERE c1 IS NULL OR c2 IS NULL OR reference IS NULL)
    INTO actual, missing FROM popgen_genotype_pairs;
    -- Reject empty input, an unexpected number of pairs, or any incomplete pair.
    IF expected IS NULL OR expected = 0 OR actual <> expected OR missing > 0 THEN
        RAISE EXCEPTION 'Missing/duplicate chromosome copies or references: % pairs, expected %, % incomplete',
                        actual, expected, missing;
    END IF;
    -- Also reject extra/missing source rows: two DNA copies per genotype, one reference per species/chromosome.
    IF (SELECT count(*) FROM individual_seq) <> 2 * expected OR
       (SELECT count(*) FROM reference_seq) <> (SELECT sum(cardinality(chromosomes)) FROM species) THEN
        RAISE EXCEPTION 'Unexpected extra or missing source/reference rows';
    END IF;
END $$;

-- All checks passed. Replace the old derived results instead of adding duplicates.
TRUNCATE individual_genotype;
INSERT INTO individual_genotype(ind_id, gt)

-- Call our C-backed constructor for every validated pair and reference.
SELECT id, genotype(c1, c2, reference)
FROM popgen_genotype_pairs ORDER BY id, chrom(r);
-- Save the replacement and discard the temporary checklist.
COMMIT;

-- This ordinary index helps look up an animal and chromosome.
-- It is separate from Harry's GIN index for genotype-pattern searches.
CREATE INDEX IF NOT EXISTS individual_genotype_ind_chrom
ON individual_genotype(ind_id, (chrom(region(gt))));
-- Refresh table statistics so PostgreSQL can choose sensible query plans.
ANALYZE individual_genotype;

-- Show a quick check of how many genotype rows were built.
SELECT count(*) AS genotype_rows FROM individual_genotype;
