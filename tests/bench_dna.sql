-- bench_dna.sql -- handout requirement: "Neither length nor substr may unpack the
-- whole sequence. Show it with a test."   (owner: YANIS)
--
--   psql -X -d <db> -f tests/bench_dna.sql      (extension popgen installed)
--
-- We compare, on one 5,000,000-letter value:
--   length(s)                       reads the 16-byte header only
--   substr(s, <10 positions>)       reads header + N-run table + 3 bytes of letters
--   length(s::text)                 unpacks all 5,000,000 letters (baseline)
-- Each expression is evaluated 200 times (generate_series) so the timings are
-- well above timer resolution; EXPLAIN ANALYZE, BUFFERS shows the TOAST reads.
--
-- Two cases:
--   A. the value stored in a table (TOAST, out of line, uncompressed): the
--      realistic case, where avoiding the unpack also avoids reading the chunks;
--   B. the value built in the query (in memory, not toasted).
-- Constant folding is avoided: the value comes from a table / a MATERIALIZED CTE,
-- never from a literal the planner could pre-compute.

\timing on
SET max_parallel_workers_per_gather = 0;

DROP TABLE IF EXISTS bench_dna;
CREATE TABLE bench_dna (id int, s dna);
INSERT INTO bench_dna SELECT 1, dna('1:1-5000000', repeat('ACGT', 1250000));
VACUUM ANALYZE bench_dna;

\echo '--- A. stored value: sizes'
SELECT pg_column_size(s) AS stored_bytes,
       pg_size_pretty(pg_total_relation_size('bench_dna')) AS table_with_toast
FROM bench_dna;

\echo '--- A. stored value: length(s) x200'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF)
SELECT sum(length(s)) FROM bench_dna, generate_series(1, 200);

\echo '--- A. stored value: 10-letter substr x200'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF)
SELECT count(substr(s, '1:2500001-2500010')) FROM bench_dna, generate_series(1, 200);

\echo '--- A. stored value: length(s::text) x200 (unpacks everything)'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF)
SELECT sum(length(s::text)) FROM bench_dna, generate_series(1, 200);

\echo '--- B. value built in the query (not toasted)'
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF)
WITH v AS MATERIALIZED (SELECT dna('1:1-5000000', repeat('ACGT', 1250000)) AS s)
SELECT sum(length(s)) FROM v, generate_series(1, 200);

EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF)
WITH v AS MATERIALIZED (SELECT dna('1:1-5000000', repeat('ACGT', 1250000)) AS s)
SELECT count(substr(s, '1:2500001-2500010')) FROM v, generate_series(1, 200);

EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF)
WITH v AS MATERIALIZED (SELECT dna('1:1-5000000', repeat('ACGT', 1250000)) AS s)
SELECT sum(length(s::text)) FROM v, generate_series(1, 200);

\echo '--- the results themselves'
SELECT length(s), substr(s, '1:2500001-2500010'), length(s::text) FROM bench_dna;

DROP TABLE bench_dna;
