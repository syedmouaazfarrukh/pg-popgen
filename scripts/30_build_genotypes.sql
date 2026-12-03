-- Mouaaz: run after 10_build_sequences.sql and Luqman's reference build.
-- Uses the original table names; pairs by individual AND exact chromosome region.
-- Validates missing/duplicate inputs before replacing the derived table.
\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE popgen_genotype_pairs ON COMMIT DROP AS
SELECT i.id, s.id AS species, s.chromosomes[k]::genomic_region AS r,
       a.seq AS c1, b.seq AS c2, ref.seq AS reference
FROM individual i JOIN species s ON s.id = i.species
CROSS JOIN LATERAL generate_subscripts(s.chromosomes, 1) k
LEFT JOIN individual_seq a ON a.ind_id = i.id AND a.copy = 1
    AND region(a.seq) = s.chromosomes[k]::genomic_region
LEFT JOIN individual_seq b ON b.ind_id = i.id AND b.copy = 2
    AND region(b.seq) = s.chromosomes[k]::genomic_region
LEFT JOIN reference_seq ref ON ref.species = s.id
    AND region(ref.seq) = s.chromosomes[k]::genomic_region;
DO $$
DECLARE expected bigint; actual bigint; missing bigint;
BEGIN
    SELECT sum(cardinality(s.chromosomes)) INTO expected
    FROM individual i JOIN species s ON s.id = i.species;
    SELECT count(*), count(*) FILTER (WHERE c1 IS NULL OR c2 IS NULL OR reference IS NULL)
    INTO actual, missing FROM popgen_genotype_pairs;
    IF expected IS NULL OR expected = 0 OR actual <> expected OR missing > 0 THEN
        RAISE EXCEPTION 'Missing/duplicate chromosome copies or references: % pairs, expected %, % incomplete',
                        actual, expected, missing;
    END IF;
    IF (SELECT count(*) FROM individual_seq) <> 2 * expected OR
       (SELECT count(*) FROM reference_seq) <> (SELECT sum(cardinality(chromosomes)) FROM species) THEN
        RAISE EXCEPTION 'Unexpected extra or missing source/reference rows';
    END IF;
END $$;
TRUNCATE individual_genotype;
INSERT INTO individual_genotype(ind_id, gt)
SELECT id, genotype(c1, c2, reference)
FROM popgen_genotype_pairs ORDER BY id, chrom(r);
COMMIT;
CREATE INDEX IF NOT EXISTS individual_genotype_ind_chrom
ON individual_genotype(ind_id, (chrom(region(gt))));
ANALYZE individual_genotype;
SELECT count(*) AS genotype_rows FROM individual_genotype;
