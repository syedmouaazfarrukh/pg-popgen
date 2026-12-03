-- 10_build_sequences.sql -- fill individual_seq from raw_seq   (owner: YANIS)
--
-- Prerequisites, from the dataset folder:
--   psql -d <db> -f schema.sql -f load.sql      (plain-text tables, no extension)
--   psql -d <db> -c 'CREATE EXTENSION popgen'
--   psql -d <db> -f tables.sql                   (typed tables)
-- Then:
--   psql -X -v ON_ERROR_STOP=1 -d <db> -f scripts/10_build_sequences.sql
--
-- Each row of raw_seq (ind_id, copy, chrom, letters) becomes one dna value over the
-- region of that chromosome in the individual's species:
--     dna(species.chromosomes[chrom]::genomic_region, letters)
-- dna() raises an error if the letters do not have exactly one letter per position
-- of the region, so a sequence of the wrong length is rejected (the whole INSERT
-- fails).  A chromosome the species does not have gives a NULL region, hence a NULL
-- dna, which the NOT NULL constraint on individual_seq.seq rejects as well.

\set ON_ERROR_STOP on

BEGIN;

-- the species metadata must describe chromosome i at index i ('2:1-30000' at [2])
DO $$
DECLARE bad text;
BEGIN
  SELECT string_agg(format('species %s chromosome %s is %s', s.id, i, s.chromosomes[i]), '; ')
    INTO bad
    FROM species s, generate_subscripts(s.chromosomes, 1) i
   WHERE chrom(s.chromosomes[i]::genomic_region) <> i;
  IF bad IS NOT NULL THEN
    RAISE EXCEPTION 'species.chromosomes out of order: %', bad;
  END IF;
END $$;

TRUNCATE individual_seq;

INSERT INTO individual_seq (ind_id, copy, seq)
SELECT r.ind_id,
       r.copy,
       dna(s.chromosomes[r.chrom]::genomic_region, r.letters)
FROM raw_seq r
JOIN individual i ON i.id = r.ind_id
JOIN species s    ON s.id = i.species
ORDER BY r.ind_id, r.chrom, r.copy;

-- every individual has exactly two copies of each chromosome of its species
DO $$
DECLARE n_expected bigint; n_rows bigint; n_bad bigint;
BEGIN
  SELECT sum(cardinality(s.chromosomes)) * 2 INTO n_expected
    FROM individual i JOIN species s ON s.id = i.species;
  SELECT count(*) INTO n_rows FROM individual_seq;
  SELECT count(*) INTO n_bad FROM (
    SELECT q.ind_id, chrom(region(q.seq))
      FROM individual_seq q
     GROUP BY 1, 2
    HAVING count(*) <> 2 OR count(DISTINCT q.copy) <> 2) x;
  IF n_rows <> n_expected OR n_bad <> 0 THEN
    RAISE EXCEPTION 'individual_seq: % rows (expected %), % (individual, chromosome) without two copies',
      n_rows, n_expected, n_bad;
  END IF;
  RAISE NOTICE 'individual_seq: % rows, two copies of every chromosome', n_rows;
END $$;

COMMIT;

-- Helps the queries that join on the individual and pair copies 1 and 2.
CREATE INDEX IF NOT EXISTS individual_seq_ind_chrom
  ON individual_seq (ind_id, (chrom(region(seq))), copy);

ANALYZE individual_seq;

-- quick look: one row per species and chromosome
SELECT i.species, region(q.seq) AS region, count(*) AS copies,
       min(length(q.seq)) AS min_len, max(length(q.seq)) AS max_len
FROM individual_seq q JOIN individual i ON i.id = q.ind_id
GROUP BY i.species, region(q.seq)
ORDER BY i.species, region(q.seq);
