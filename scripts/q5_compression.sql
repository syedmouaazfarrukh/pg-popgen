-- q5_compression.sql -- Q5. Compression   (owner: YANIS)
--
-- "For each species, compare the stored size of individual_seq and
--  individual_genotype (pg_column_size) with the size of their text forms.
--  Explain where run-length encoding wins, and when it would lose."
--
--   psql -X -d <db> -f scripts/q5_compression.sql
--
-- Measures
--   stored  = sum(pg_column_size(col)): bytes PostgreSQL keeps for the value
--             (for an out-of-line TOAST value: its size in the TOAST table, without
--             the 18-byte pointer left in the row)
--   text    = sum(octet_length(col::text)): bytes of the text form ('1:1-40000 ACGT...')
--   raw     = sum(pg_column_size(raw_seq.letters)): what a plain text column stores
--             for the same letters (PostgreSQL may compress it with pglz)
-- The genotype part runs only once the genotype type exists (Mouaaz's component).

\set ON_ERROR_STOP on
\pset footer off

\echo '=== Q5a. individual_seq (dna) per species'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT i.species, sum(pg_column_size(q.seq)), sum(octet_length(q.seq::text))
FROM individual_seq q JOIN individual i ON i.id = q.ind_id
GROUP BY i.species;

WITH d AS (
  SELECT i.species,
         count(*)                         AS n_values,
         sum(length(q.seq))               AS letters,
         sum(pg_column_size(q.seq))       AS stored,
         sum(octet_length(q.seq::text))   AS text_form
  FROM individual_seq q JOIN individual i ON i.id = q.ind_id
  GROUP BY i.species
), r AS (
  SELECT i.species, sum(pg_column_size(r.letters)) AS raw_stored
  FROM raw_seq r JOIN individual i ON i.id = r.ind_id
  GROUP BY i.species
)
SELECT s.name AS species, d.n_values, d.letters,
       pg_size_pretty(d.stored)     AS dna_stored,
       pg_size_pretty(d.text_form)  AS dna_text,
       round(d.text_form::numeric / d.stored, 2) AS text_over_stored,
       round(8.0 * d.stored / d.letters, 3)      AS bits_per_letter,
       pg_size_pretty(r.raw_stored) AS raw_text_column
FROM d JOIN r USING (species) JOIN species s ON s.id = d.species
ORDER BY d.species;

\echo '=== where the dna bytes go: 16-byte header, 8 bytes per N run, 2 bits per letter'
SELECT s.name AS species,
       round(avg(cnt.n_runs), 1)         AS avg_n_runs_per_copy,
       round(avg(cnt.n_letters_n), 1)    AS avg_n_letters_per_copy,
       round(100.0 * sum(8 * cnt.n_runs) / sum(pg_column_size(q.seq)), 2) AS pct_bytes_in_n_runs
FROM individual_seq q
JOIN individual i ON i.id = q.ind_id
JOIN species s ON s.id = i.species
CROSS JOIN LATERAL (
  SELECT count(*) AS n_runs, coalesce(sum(length(m[1])), 0) AS n_letters_n
  FROM regexp_matches(split_part(q.seq::text, ' ', 2), '(N+)', 'g') m
) cnt
GROUP BY s.id, s.name ORDER BY s.id;

\echo '=== dna: when the packing loses (isolated N cost 8 bytes each, a letter costs 1 byte in text)'
SELECT label, length(d) AS letters, pg_column_size(d) AS stored, octet_length(d::text) AS text_form
FROM (VALUES
  ('no N',              dna('1:1-1000', repeat('ACGT', 250))),
  ('one run of 100 N',  dna('1:1-1000', repeat('N', 100) || repeat('ACGT', 225))),
  ('every 2nd is N',    dna('1:1-1000', repeat('AN', 500))),
  ('all N',             dna('1:1-1000', repeat('N', 1000)))
) v(label, d);

-- Check the SAME database/session used by the rest of this script.
SELECT to_regtype('genotype') IS NOT NULL AS has_genotype \gset
\if :has_genotype
\echo '=== Q5b. individual_genotype per species'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT i.species, sum(pg_column_size(g.gt)), sum(octet_length(g.gt::text))
FROM individual_genotype g JOIN individual i ON i.id = g.ind_id
GROUP BY i.species;

SELECT s.name AS species,
       count(*)                                         AS n_values,
       sum(length(g.gt))                                AS positions,
       pg_size_pretty(sum(pg_column_size(g.gt)))        AS gt_stored,
       pg_size_pretty(sum(octet_length(g.gt::text)))    AS gt_text,
       round(sum(octet_length(g.gt::text))::numeric / sum(pg_column_size(g.gt)), 1) AS text_over_stored,
       round(8.0 * sum(pg_column_size(g.gt)) / sum(length(g.gt)), 4)               AS bits_per_position
FROM individual_genotype g
JOIN individual i ON i.id = g.ind_id
JOIN species s ON s.id = i.species
GROUP BY s.id, s.name ORDER BY s.id;

\echo '=== genotype: when run-length encoding loses (many short runs)'
SELECT label, pg_column_size(g) AS stored, octet_length(g::text) AS text_form
FROM (VALUES
  ('all 0',          ('1:1-1000 ' || repeat('0', 1000))::genotype),
  ('ten 1 in 0',     ('1:1-1000 ' || repeat(repeat('0', 99) || '1', 10))::genotype),
  ('alternating 01', ('1:1-1000 ' || repeat('01', 500))::genotype)
) v(label, g);
\else
\echo '(genotype type not installed yet: Q5b skipped)'
\endif
