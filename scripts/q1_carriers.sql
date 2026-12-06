-- Q1 (Harry): wolves with a 1 at 2:16002, 2:16008, 2:16016 and 2:16028.
-- One pattern: region 2:16002-16028, 1 at offsets 0, 6, 14 and 26, ? elsewhere.
\set ON_ERROR_STOP on
\set pat '2:16002-16028 1?????1???????1???????????1'

\echo === Q1 without GIN: the full scan is the correctness baseline
DROP INDEX IF EXISTS individual_genotype_gin_idx;
CREATE TEMP TABLE q1_seq AS
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype;
SELECT * FROM q1_seq ORDER BY id;
EXPLAIN (ANALYZE, BUFFERS)
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype ORDER BY i.id;

\echo === Q1 with GIN
CREATE INDEX individual_genotype_gin_idx ON individual_genotype USING gin (gt);
ANALYZE individual_genotype;
\echo --- planner choice, default settings
EXPLAIN (ANALYZE, BUFFERS)
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype ORDER BY i.id;
\echo --- forced through the index
SET enable_seqscan = off;
CREATE TEMP TABLE q1_idx AS
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype;
EXPLAIN (ANALYZE, BUFFERS)
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype ORDER BY i.id;
RESET enable_seqscan;

\echo === result sets must be identical (both lists below must be empty)
SELECT * FROM q1_seq EXCEPT ALL SELECT * FROM q1_idx;
SELECT * FROM q1_idx EXCEPT ALL SELECT * FROM q1_seq;
SELECT (SELECT count(*) FROM q1_seq) AS seq_rows, (SELECT count(*) FROM q1_idx) AS idx_rows;
SELECT pg_size_pretty(pg_relation_size('individual_genotype_gin_idx')) AS gin_index,
       pg_size_pretty(pg_table_size('individual_genotype')) AS table_with_toast;

-- Fail automated runs if an index ever changes the answer.
DO $$
BEGIN
 IF EXISTS (
   (SELECT * FROM q1_seq EXCEPT ALL SELECT * FROM q1_idx)
   UNION ALL
   (SELECT * FROM q1_idx EXCEPT ALL SELECT * FROM q1_seq)
 ) THEN RAISE EXCEPTION 'Q1 sequential/index result mismatch'; END IF;
END $$;
