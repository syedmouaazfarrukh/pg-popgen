-- Tests, Q1-Q5, and recorded results with query plans.
-- Run with psql -X -d A_DEDICATED_LOADED_COURSE_DATABASE -f results/tests-and-queries.sql
-- Requires installed popgen, course schema/data and completed scripts 10,20,30.
-- Q1 rebuilds its named GIN index; the DNA benchmark creates/drops bench_dna.
-- Use a disposable course database. This is a psql script, not a GUI query batch.
-- Seven regression suites with expected errors are separately checked by make installcheck.
-- The tests below use assertions and stop on unexpected failures.
\set ON_ERROR_STOP on
DO $$ BEGIN
 IF to_regclass('individual_seq') IS NULL OR to_regclass('reference_seq') IS NULL
    OR to_regclass('individual_genotype') IS NULL THEN
  RAISE EXCEPTION 'Load the course data and run pipeline scripts 10,20,30 first';
 END IF;
END $$;


-- TEST SOURCE: tests/integration/require_full_extension.sql

-- This gate MUST fail while aggregates/GIN are absent. A component pass is not
-- full-project readiness. Run before the full dataset Q1-Q5 and presentation gate.
\set ON_ERROR_STOP on
DO $$
DECLARE missing text;
BEGIN
 SELECT string_agg(signature, ', ') INTO missing
 FROM (VALUES ('reference(dna)'),('genetic_distance(genotype,genotype)')) v(signature)
 WHERE NOT EXISTS (SELECT FROM pg_aggregate WHERE aggfnoid=to_regprocedure(signature));
 IF missing IS NOT NULL THEN RAISE EXCEPTION 'Full integration blocked: missing aggregates %',missing; END IF;
 IF NOT EXISTS (
   SELECT FROM pg_opclass c JOIN pg_am a ON a.oid=c.opcmethod
   JOIN pg_amop m ON m.amopfamily=c.opcfamily
   WHERE a.amname='gin' AND c.opcintype='genotype'::regtype
     AND m.amopopr='@>(genotype,genotype)'::regoperator
 ) THEN RAISE EXCEPTION 'Full integration blocked: genotype GIN @> operator class missing'; END IF;
END $$;


-- TEST SOURCE: tests/integration/team_smoke.sql

-- Five-minute team check. Requires an installed popgen extension.
\set ON_ERROR_STOP on
BEGIN;
SELECT current_database(), version();
DO $$
BEGIN
 IF substr('2:101-106 ACGTNA'::dna,'2:102-104'::genomic_region)::text IS DISTINCT FROM '2:102-104 CGT'
 THEN RAISE EXCEPTION 'YANIS: DNA slice failed'; END IF;
 IF genotype('1:1-3 AGN'::dna,'1:1-3 GGG'::dna,'1:1-3 AAA'::dna)::text IS DISTINCT FROM '1:1-3 12?'
 THEN RAISE EXCEPTION 'Mouaaz: constructor failed'; END IF;
 IF (SELECT ARRAY[n0,n1,n2,n_unknown] FROM counts('2:101-110 00100001?0'::genotype))
    IS DISTINCT FROM ARRAY[7,2,0,1]::bigint[] THEN RAISE EXCEPTION 'Mouaaz: counts failed'; END IF;
 IF (SELECT reference(d)::text FROM (VALUES ('1:1 A'::dna),('1:1 G'::dna),('1:1 A'::dna)) v(d)) IS DISTINCT FROM '1:1 A'
 THEN RAISE EXCEPTION 'Luqman: reference failed'; END IF;
 IF coalesce(abs((SELECT genetic_distance('1:1-3 001'::genotype,'1:1-3 011'::genotype))-1.0/6) > 1e-12, true)
 THEN RAISE EXCEPTION 'Luqman: distance failed'; END IF;
END $$;
CREATE TEMP TABLE team_gin(id int,gt genotype);
INSERT INTO team_gin VALUES (1,'1:1-3 01?'),(2,'1:1-3 000');
CREATE INDEX team_gin_idx ON team_gin USING gin(gt);
SET LOCAL enable_seqscan=off;
EXPLAIN (COSTS OFF) SELECT id FROM team_gin WHERE gt @> '1:2 1'::genotype;
SELECT id FROM team_gin WHERE gt @> '1:2 1'::genotype; -- 1
SELECT id FROM team_gin WHERE gt @> '1:3 0'::genotype; -- 2; stored ? is not zero
DO $$
BEGIN
 IF (SELECT array_agg(id ORDER BY id) FROM team_gin WHERE gt @> '1:2 1'::genotype)
    IS DISTINCT FROM ARRAY[1] THEN RAISE EXCEPTION 'Harry: indexed variant match failed'; END IF;
 IF (SELECT array_agg(id ORDER BY id) FROM team_gin WHERE gt @> '1:3 0'::genotype)
    IS DISTINCT FROM ARRAY[2] THEN RAISE EXCEPTION 'Harry/Mouaaz: zero recheck failed'; END IF;
 IF EXISTS(SELECT FROM team_gin WHERE gt @> '1:4 ?'::genotype)
 THEN RAISE EXCEPTION 'Harry/Mouaaz: outside region matched'; END IF;
END $$;
SELECT 'PASS: all four team components work together' AS result;
ROLLBACK;


-- TEST SOURCE: tests/integration/gin.sql

-- Independent text oracle: all short words, shifted regions and chromosomes.
-- Expansion belongs only in this test oracle, not the C matching operation.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL jit = off;
CREATE TABLE gin_oracle_rows(id serial PRIMARY KEY, ch int, lo int, letters text, g genotype);
CREATE INDEX gin_oracle_idx ON gin_oracle_rows USING gin(g);
INSERT INTO gin_oracle_rows(ch,lo,letters)
SELECT ch,lo,a||b||c FROM unnest(ARRAY['0','1','2','?']) a
CROSS JOIN unnest(ARRAY['0','1','2','?']) b
CROSS JOIN unnest(ARRAY['0','1','2','?']) c
CROSS JOIN unnest(ARRAY[1,2]) ch CROSS JOIN unnest(ARRAY[1,3]) lo;
-- Cross the signed-bigint key boundary and maximum chromosome/position values.
INSERT INTO gin_oracle_rows(ch,lo,letters)
SELECT ch,2147483645,s FROM unnest(ARRAY[1073741823,1073741824,2147483647]) ch
CROSS JOIN unnest(ARRAY['12?','121','122']) s;
INSERT INTO gin_oracle_rows(ch,lo,letters) VALUES
 (1,1,repeat('12',5000)), (1,1,repeat('0',10000)),
 (1,1,repeat('?',10000)), (1,1,NULL);
UPDATE gin_oracle_rows SET g=(ch||':'||lo||'-'||(lo+(length(letters)-1))||' '||letters)::genotype;
ANALYZE gin_oracle_rows;
CREATE TEMP TABLE gin_oracle_patterns(ch int,lo int,letters text,p genotype);
WITH RECURSIVE words(s) AS (
 SELECT unnest(ARRAY['0','1','2','?'])
 UNION ALL SELECT s||v FROM words CROSS JOIN unnest(ARRAY['0','1','2','?']) v WHERE length(s)<3
)
INSERT INTO gin_oracle_patterns(ch,lo,letters)
SELECT ch,lo,s FROM words CROSS JOIN generate_series(1,3) ch CROSS JOIN generate_series(1,5) lo;
INSERT INTO gin_oracle_patterns(ch,lo,letters)
SELECT ch,2147483645,s FROM unnest(ARRAY[1073741823,1073741824,2147483647]) ch
CROSS JOIN unnest(ARRAY['12?','120','???','1','?','2??','121','122','??1','??2']) s;
INSERT INTO gin_oracle_patterns(ch,lo,letters) VALUES
 (1,9999,'12'),(1,9999,'00'),(1,9999,'??'),(1,10000,'1?');
UPDATE gin_oracle_patterns SET p=(ch||':'||lo||'-'||(lo+(length(letters)-1))||' '||letters)::genotype;
DO $$
DECLARE pat record; expected int[]; actual int[]; plan json; phase int; checked int:=0;
BEGIN
 FOR phase IN 1..3 LOOP
  IF phase=2 THEN
   UPDATE gin_oracle_rows SET letters='???',g='1:1-3 ???' WHERE ch=1 AND lo=1 AND letters='012';
   DELETE FROM gin_oracle_rows WHERE ch=2 AND letters='222';
   INSERT INTO gin_oracle_rows(ch,lo,letters,g) VALUES (2,1,'000','2:1-3 000'),(1,1,NULL,NULL);
  END IF;
  IF phase=3 THEN PERFORM gin_clean_pending_list('gin_oracle_idx'::regclass); END IF;
  FOR pat IN SELECT * FROM gin_oracle_patterns LOOP
   -- Ordinary text/coordinate oracle: no custom @>, get or substr calls.
   SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) INTO expected
   FROM gin_oracle_rows r WHERE r.ch=pat.ch AND r.lo<=pat.lo
    AND r.lo::bigint+length(r.letters)>=pat.lo::bigint+length(pat.letters)
    AND substring(r.letters FROM pat.lo-r.lo+1 FOR length(pat.letters))
        ~ ('^'||replace(pat.letters,'?','.')||'$');
   PERFORM set_config('enable_seqscan','on',true);
   PERFORM set_config('enable_bitmapscan','off',true);
   PERFORM set_config('enable_indexscan','off',true);
   EXECUTE 'SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) FROM gin_oracle_rows WHERE g @> $1'
     INTO actual USING pat.p;
   IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'Sequential/oracle mismatch: %',pat.p; END IF;
   PERFORM set_config('enable_seqscan','off',true);
   PERFORM set_config('enable_bitmapscan','on',true);
   EXECUTE 'EXPLAIN (FORMAT JSON) SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) FROM gin_oracle_rows WHERE g @> $1' INTO plan USING pat.p;
   IF position('gin_oracle_idx' in plan::text)=0 OR position('Bitmap Index Scan' in plan::text)=0 THEN
    RAISE EXCEPTION 'GIN not exercised for %: %',pat.p,plan;
   END IF;
   EXECUTE 'SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) FROM gin_oracle_rows WHERE g @> $1'
     INTO actual USING pat.p;
   IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'GIN/oracle mismatch: %',pat.p; END IF;
   checked:=checked+1;
  END LOOP;
 END LOOP;
 RAISE NOTICE 'PASS: % pattern checks, each comparing text oracle, sequential scan and verified GIN plan; before/after writes and pending-list cleanup',checked;
END $$;
ROLLBACK;


-- TEST SOURCE: tests/integration/aggregates.sql

-- Independent aggregate checks; run in a disposable database with popgen loaded.
\set ON_ERROR_STOP on
BEGIN;

-- All 64 three-position strings paired with every other string (4096 pairs).
-- The oracle expands TEXT only; production distance code must walk runs.
CREATE TEMP TABLE distance_cases AS
SELECT i AS id,
       substr('012?', i / 16 + 1, 1) ||
       substr('012?', (i / 4) % 4 + 1, 1) ||
       substr('012?', i % 4 + 1, 1) AS letters
FROM generate_series(0,63) i;
CREATE TEMP TABLE distance_actual AS
SELECT a.id AS aid, b.id AS bid,
       genetic_distance(('2:101-103 '||a.letters)::genotype,
                        ('2:101-103 '||b.letters)::genotype) AS actual
FROM distance_cases a CROSS JOIN distance_cases b GROUP BY a.id,b.id;
DO $$
DECLARE bad bigint; d double precision;
BEGIN
 SELECT count(*) INTO bad
 FROM distance_cases a CROSS JOIN distance_cases b
 JOIN distance_actual tested ON tested.aid=a.id AND tested.bid=b.id
 CROSS JOIN LATERAL (
   SELECT sum(abs(substr(a.letters,k,1)::int - substr(b.letters,k,1)::int))::float8 /
          (2.0 * nullif(count(*),0)) AS expected
   FROM generate_series(1,3) k
   WHERE substr(a.letters,k,1) <> '?' AND substr(b.letters,k,1) <> '?'
 ) oracle
 WHERE actual IS DISTINCT FROM expected;
 IF bad <> 0 THEN RAISE EXCEPTION 'distance oracle: % mismatches', bad; END IF;

 SELECT genetic_distance(a,b) INTO d FROM (VALUES
   ('1:1 0'::genotype,'1:1 2'::genotype),
   ('2:101-109 000000000','2:101-109 000000000'),
   (NULL,'3:1 2'), ('3:1 2',NULL)) t(a,b);
 IF d IS DISTINCT FROM 0.1::float8 THEN RAISE EXCEPTION 'weighted distance: %', d; END IF;
 IF (SELECT genetic_distance(NULL::genotype,NULL::genotype)) IS NOT NULL OR
    (SELECT genetic_distance('1:1 0'::genotype,'1:1 1'::genotype) WHERE false) IS NOT NULL OR
    (SELECT genetic_distance('1:1-2 ?0'::genotype,'1:1-2 0?'::genotype)) IS NOT NULL THEN
   RAISE EXCEPTION 'distance NULL/empty/unknown semantics';
 END IF;
 IF (SELECT reference(NULL::dna)) IS NOT NULL OR
    (SELECT reference('1:1 A'::dna) WHERE false) IS NOT NULL THEN
   RAISE EXCEPTION 'reference NULL/empty semantics';
 END IF;
 BEGIN
   PERFORM genetic_distance('1:1-2 00'::genotype,'1:2-3 00'::genotype);
   RAISE EXCEPTION 'shifted regions accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN
   PERFORM genetic_distance('1:1 0'::genotype,'2:1 0'::genotype);
   RAISE EXCEPTION 'different chromosomes accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;

-- All 125 triples of letters, with a separate SQL voting oracle.
CREATE TEMP TABLE reference_cases AS
SELECT a||b||c AS letters FROM unnest(ARRAY['A','C','G','T','N']) a
CROSS JOIN unnest(ARRAY['A','C','G','T','N']) b
CROSS JOIN unnest(ARRAY['A','C','G','T','N']) c;
DO $$
DECLARE bad bigint;
BEGIN
 SELECT count(*) INTO bad FROM reference_cases t
 CROSS JOIN LATERAL (
   SELECT reference(('3:17 '||substr(t.letters,k,1))::dna)::text AS actual
   FROM generate_series(1,3) k
 ) tested
 CROSS JOIN LATERAL (
   SELECT '3:17 ' || coalesce((
     SELECT substr(t.letters,k,1) AS letter FROM generate_series(1,3) k
     WHERE substr(t.letters,k,1) <> 'N'
     GROUP BY letter ORDER BY count(*) DESC, substr(t.letters,k,1) LIMIT 1
   ),'N') AS expected
 ) oracle
 WHERE actual IS DISTINCT FROM expected;
 IF bad <> 0 THEN RAISE EXCEPTION 'reference oracle: % mismatches',bad; END IF;
END $$;

-- A regular source table is required: temp-table scans cannot run in workers.
-- Each known group includes different votes/run boundaries; groups 4/5 exercise
-- all-unknown and SQL-NULL states through the parallel path.
CREATE TABLE popgen_parallel_fixture AS
SELECT i % 6 AS grp,
 CASE WHEN i % 6 = 5 THEN NULL::dna
      WHEN i % 6 = 4 THEN '1:1-6 NNNNNN'::dna
      ELSE ('1:1-6 ' || CASE (i / 6) % 3
           WHEN 0 THEN 'ACNTTA' WHEN 1 THEN 'CGNTTA' ELSE 'NGNTNA' END)::dna END AS seq,
 CASE WHEN i % 6 = 5 THEN NULL::genotype
      WHEN i % 6 = 4 THEN '1:1-6 ??????'::genotype
      ELSE ('1:1-6 ' || CASE (i / 6) % 3
           WHEN 0 THEN '00011?' WHEN 1 THEN '012?00' ELSE '222000' END)::genotype END AS a,
 '1:1-6 012012'::genotype AS b
FROM generate_series(1,60000) i;
ALTER TABLE popgen_parallel_fixture SET (parallel_workers = 2);
ANALYZE popgen_parallel_fixture;
SET LOCAL max_parallel_workers_per_gather = 0;
CREATE TEMP TABLE aggregate_serial AS
SELECT grp, reference(seq)::text AS ref, genetic_distance(a,b) AS distance
FROM popgen_parallel_fixture GROUP BY grp;
SET LOCAL max_parallel_workers_per_gather = 2;
SET LOCAL parallel_setup_cost = 0;
SET LOCAL parallel_tuple_cost = 0;
SET LOCAL min_parallel_table_scan_size = 0;
-- ANALYZE actually materializes this table; the runner checks launched workers
-- AND partial/final nodes in this plan, not just PARALLEL SAFE declarations.
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
CREATE TEMP TABLE aggregate_parallel AS
SELECT grp, reference(seq)::text AS ref, genetic_distance(a,b) AS distance
FROM popgen_parallel_fixture GROUP BY grp;
DO $$
BEGIN
 IF EXISTS (
   (SELECT * FROM aggregate_serial EXCEPT ALL SELECT * FROM aggregate_parallel)
   UNION ALL
   (SELECT * FROM aggregate_parallel EXCEPT ALL SELECT * FROM aggregate_serial)
 ) THEN RAISE EXCEPTION 'serial/parallel aggregate results differ'; END IF;
 IF (SELECT count(*) FROM aggregate_parallel) <> 6 THEN RAISE EXCEPTION 'parallel group count'; END IF;
 IF EXISTS (SELECT FROM aggregate_parallel WHERE grp IN (4,5) AND distance IS NOT NULL) THEN
   RAISE EXCEPTION 'parallel unknown distance must be NULL'; END IF;
END $$;
SELECT 'PASS: 4096 distance pairs, 125 reference triples, weighted/NULL edges, parallel equality' AS result;
ROLLBACK;


-- TEST SOURCE: tests/bench_dna.sql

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


-- OBSERVED TEST EVIDENCE (local PG16.16)

-- BEGIN
--       current_database      |                                                              version                                                               
-- ----------------------------+------------------------------------------------------------------------------------------------------------------------------------
--  popgen_final_20261206_2335 | PostgreSQL 16.16 (Debian 16.16-1.pgdg12+1) on aarch64-unknown-linux-gnu, compiled by gcc (Debian 12.2.0-14+deb12u1) 12.2.0, 64-bit
-- (1 row)
-- 
-- DO
-- CREATE TABLE
-- INSERT 0 2
-- CREATE INDEX
-- SET
--                   QUERY PLAN                   
-- -----------------------------------------------
--  Bitmap Heap Scan on team_gin
--    Recheck Cond: (gt @> '1:2 1'::genotype)
--    ->  Bitmap Index Scan on team_gin_idx
--          Index Cond: (gt @> '1:2 1'::genotype)
-- (4 rows)
-- 
--  id 
-- ----
--   1
-- (1 row)
-- 
--  id 
-- ----
--   2
-- (1 row)
-- 
-- DO
--                     result                    
-- ----------------------------------------------
--  PASS: all four team components work together
-- (1 row)
-- 
-- ROLLBACK

-- Timing is on.
-- SET
-- Time: 0.060 ms
-- psql:/work/tests/bench_dna.sql:23: NOTICE:  table "bench_dna" does not exist, skipping
-- DROP TABLE
-- Time: 0.167 ms
-- CREATE TABLE
-- Time: 1.327 ms
-- INSERT 0 1
-- Time: 14.925 ms
-- VACUUM
-- Time: 0.607 ms
-- --- A. stored value: sizes
--  stored_bytes | table_with_toast 
-- --------------+------------------
--       1250016 | 1360 kB
-- (1 row)
-- 
-- Time: 0.172 ms
-- --- A. stored value: length(s) x200
--                                QUERY PLAN                               
-- ------------------------------------------------------------------------
--  Aggregate (actual rows=1 loops=1)
--    Buffers: shared hit=601
--    ->  Nested Loop (actual rows=200 loops=1)
--          Buffers: shared hit=1
--          ->  Seq Scan on bench_dna (actual rows=1 loops=1)
--                Buffers: shared hit=1
--          ->  Function Scan on generate_series (actual rows=200 loops=1)
--  Planning:
--    Buffers: shared hit=3
--  Planning Time: 0.018 ms
--  Execution Time: 0.173 ms
-- (11 rows)
-- 
-- Time: 0.317 ms
-- --- A. stored value: 10-letter substr x200
--                                QUERY PLAN                               
-- ------------------------------------------------------------------------
--  Aggregate (actual rows=1 loops=1)
--    Buffers: shared hit=1201
--    ->  Nested Loop (actual rows=200 loops=1)
--          Buffers: shared hit=1
--          ->  Seq Scan on bench_dna (actual rows=1 loops=1)
--                Buffers: shared hit=1
--          ->  Function Scan on generate_series (actual rows=200 loops=1)
--  Planning:
--    Buffers: shared hit=3
--  Planning Time: 0.019 ms
--  Execution Time: 0.300 ms
-- (11 rows)
-- 
-- Time: 0.400 ms
-- --- A. stored value: length(s::text) x200 (unpacks everything)
--                                QUERY PLAN                               
-- ------------------------------------------------------------------------
--  Aggregate (actual rows=1 loops=1)
--    Buffers: shared hit=32001
--    ->  Nested Loop (actual rows=200 loops=1)
--          Buffers: shared hit=1
--          ->  Seq Scan on bench_dna (actual rows=1 loops=1)
--                Buffers: shared hit=1
--          ->  Function Scan on generate_series (actual rows=200 loops=1)
--  Planning:
--    Buffers: shared hit=6
--  Planning Time: 0.020 ms
--  Execution Time: 1301.644 ms
-- (11 rows)
-- 
-- Time: 1301.867 ms (00:01.302)
-- --- B. value built in the query (not toasted)
--                                QUERY PLAN                               
-- ------------------------------------------------------------------------
--  Aggregate (actual rows=1 loops=1)
--    CTE v
--      ->  Result (actual rows=1 loops=1)
--    ->  Nested Loop (actual rows=200 loops=1)
--          ->  CTE Scan on v (actual rows=1 loops=1)
--          ->  Function Scan on generate_series (actual rows=200 loops=1)
--  Planning Time: 10.208 ms
--  Execution Time: 0.140 ms
-- (8 rows)
-- 
-- Time: 10.509 ms
--                                QUERY PLAN                               
-- ------------------------------------------------------------------------
--  Aggregate (actual rows=1 loops=1)
--    CTE v
--      ->  Result (actual rows=1 loops=1)
--    ->  Nested Loop (actual rows=200 loops=1)
--          ->  CTE Scan on v (actual rows=1 loops=1)
--          ->  Function Scan on generate_series (actual rows=200 loops=1)
--  Planning Time: 9.596 ms
--  Execution Time: 0.134 ms
-- (8 rows)
-- 
-- Time: 9.830 ms
--                                QUERY PLAN                               
-- ------------------------------------------------------------------------
--  Aggregate (actual rows=1 loops=1)
--    CTE v
--      ->  Result (actual rows=1 loops=1)
--    ->  Nested Loop (actual rows=200 loops=1)
--          ->  CTE Scan on v (actual rows=1 loops=1)
--          ->  Function Scan on generate_series (actual rows=200 loops=1)
--  Planning Time: 9.535 ms
--  Execution Time: 1269.232 ms
-- (8 rows)
-- 
-- Time: 1279.308 ms (00:01.279)
-- --- the results themselves
--  length  |            substr            | length  
-- ---------+------------------------------+---------
--  5000000 | 1:2500001-2500010 ACGTACGTAC | 5000012
-- (1 row)
-- 
-- Time: 6.853 ms
-- DROP TABLE
-- Time: 0.815 ms


-- QUERY: q1_carriers

-- Same six wolves with/without GIN. Default indexed plan uses a bitmap scan and exact recheck; see timing below.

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


-- RECORDED RESULTS AND EXPLAIN (ANALYZE, BUFFERS); single-run times vary.

-- === Q1 without GIN: the full scan is the correctness baseline
-- DROP INDEX
-- psql:/work/scripts/q1_carriers.sql:7: NOTICE:  index "individual_genotype_gin_idx" does not exist, skipping
-- SELECT 6
--  id  | grp 
-- -----+-----
--   12 |   1
--   34 |   1
--   77 |   1
--  121 |   1
--  182 |   2
--  255 |   2
-- (6 rows)
-- 
--                                                             QUERY PLAN                                                             
-- -----------------------------------------------------------------------------------------------------------------------------------
--  Sort  (cost=122.55..122.55 rows=1 width=6) (actual time=1.225..1.226 rows=6 loops=1)
--    Sort Key: i.id
--    Sort Method: quicksort  Memory: 25kB
--    Buffers: shared hit=3914
--    ->  Hash Join  (cost=111.28..122.54 rows=1 width=6) (actual time=1.198..1.224 rows=6 loops=1)
--          Hash Cond: (i.id = g.ind_id)
--          Buffers: shared hit=3914
--          ->  Seq Scan on individual i  (cost=0.00..9.75 rows=300 width=6) (actual time=0.003..0.019 rows=300 loops=1)
--                Filter: (species = 1)
--                Rows Removed by Filter: 240
--                Buffers: shared hit=3
--          ->  Hash  (cost=111.25..111.25 rows=2 width=4) (actual time=1.191..1.191 rows=6 loops=1)
--                Buckets: 1024  Batches: 1  Memory Usage: 9kB
--                Buffers: shared hit=3911
--                ->  Seq Scan on individual_genotype g  (cost=0.00..111.25 rows=2 width=4) (actual time=0.040..1.189 rows=6 loops=1)
--                      Filter: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                      Rows Removed by Filter: 1614
--                      Buffers: shared hit=3911
--  Planning:
--    Buffers: shared hit=12
--  Planning Time: 0.060 ms
--  Execution Time: 1.231 ms
-- (22 rows)
-- 
-- === Q1 with GIN
-- CREATE INDEX
-- ANALYZE
-- --- planner choice, default settings
--                                                                       QUERY PLAN                                                                       
-- -------------------------------------------------------------------------------------------------------------------------------------------------------
--  Sort  (cost=57.33..57.34 rows=1 width=6) (actual time=0.057..0.058 rows=6 loops=1)
--    Sort Key: i.id
--    Sort Method: quicksort  Memory: 25kB
--    Buffers: shared hit=36
--    ->  Hash Join  (cost=46.06..57.32 rows=1 width=6) (actual time=0.028..0.055 rows=6 loops=1)
--          Hash Cond: (i.id = g.ind_id)
--          Buffers: shared hit=36
--          ->  Seq Scan on individual i  (cost=0.00..9.75 rows=300 width=6) (actual time=0.003..0.020 rows=300 loops=1)
--                Filter: (species = 1)
--                Rows Removed by Filter: 240
--                Buffers: shared hit=3
--          ->  Hash  (cost=46.04..46.04 rows=2 width=4) (actual time=0.022..0.022 rows=6 loops=1)
--                Buckets: 1024  Batches: 1  Memory Usage: 9kB
--                Buffers: shared hit=33
--                ->  Bitmap Heap Scan on individual_genotype g  (cost=38.90..46.04 rows=2 width=4) (actual time=0.010..0.021 rows=6 loops=1)
--                      Recheck Cond: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                      Heap Blocks: exact=6
--                      Buffers: shared hit=33
--                      ->  Bitmap Index Scan on individual_genotype_gin_idx  (cost=0.00..38.90 rows=2 width=0) (actual time=0.005..0.005 rows=6 loops=1)
--                            Index Cond: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                            Buffers: shared hit=9
--  Planning:
--    Buffers: shared hit=34
--  Planning Time: 0.108 ms
--  Execution Time: 0.076 ms
-- (25 rows)
-- 
-- --- forced through the index
-- SET
-- SELECT 6
--                                                                    QUERY PLAN                                                                    
-- -------------------------------------------------------------------------------------------------------------------------------------------------
--  Sort  (cost=62.68..62.69 rows=1 width=6) (actual time=0.022..0.023 rows=6 loops=1)
--    Sort Key: i.id
--    Sort Method: quicksort  Memory: 25kB
--    Buffers: shared hit=51
--    ->  Nested Loop  (cost=39.19..62.67 rows=1 width=6) (actual time=0.009..0.021 rows=6 loops=1)
--          Buffers: shared hit=51
--          ->  Bitmap Heap Scan on individual_genotype g  (cost=38.90..46.04 rows=2 width=4) (actual time=0.008..0.015 rows=6 loops=1)
--                Recheck Cond: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                Heap Blocks: exact=6
--                Buffers: shared hit=33
--                ->  Bitmap Index Scan on individual_genotype_gin_idx  (cost=0.00..38.90 rows=2 width=0) (actual time=0.004..0.004 rows=6 loops=1)
--                      Index Cond: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                      Buffers: shared hit=9
--          ->  Memoize  (cost=0.29..8.30 rows=1 width=6) (actual time=0.001..0.001 rows=1 loops=6)
--                Cache Key: g.ind_id
--                Cache Mode: logical
--                Hits: 0  Misses: 6  Evictions: 0  Overflows: 0  Memory Usage: 1kB
--                Buffers: shared hit=18
--                ->  Index Scan using individual_pkey on individual i  (cost=0.28..8.29 rows=1 width=6) (actual time=0.000..0.000 rows=1 loops=6)
--                      Index Cond: (id = g.ind_id)
--                      Filter: (species = 1)
--                      Buffers: shared hit=18
--  Planning:
--    Buffers: shared hit=13
--  Planning Time: 0.042 ms
--  Execution Time: 0.029 ms
-- (26 rows)
-- 
-- RESET
-- === result sets must be identical (both lists below must be empty)
--  id | grp 
-- ----+-----
-- (0 rows)
-- 
--  id | grp 
-- ----+-----
-- (0 rows)
-- 
--  seq_rows | idx_rows 
-- ----------+----------
--         6 |        6
-- (1 row)
-- 
--  gin_index | table_with_toast 
-- -----------+------------------
--  944 kB    | 5488 kB
-- (1 row)
-- 
-- DO


-- QUERY: q2_closest_wolves

-- IDs 7,26,55 are closest to wolf 1; wolf 1 and closest wolf 7 are both group 1. Aggregate joins all shared chromosomes; GIN does not implement distance ranking.

-- Luqman's Q2, made executable for the integrated pipeline.
\set ON_ERROR_STOP on
CREATE OR REPLACE TEMP VIEW popgen_q2_distances AS
SELECT other.id AS other_id, other.grp AS other_group,
       genetic_distance(me_gt.gt, other_gt.gt) AS distance
FROM individual me
JOIN individual_genotype me_gt ON me_gt.ind_id = me.id
JOIN individual_genotype other_gt ON region(other_gt.gt) = region(me_gt.gt)
                                  AND other_gt.ind_id <> me.id
JOIN individual other ON other.id = other_gt.ind_id AND other.species = me.species
WHERE me.id = 1
GROUP BY other.id, other.grp;
SELECT id, species, grp FROM individual WHERE id = 1;
SELECT * FROM popgen_q2_distances ORDER BY distance NULLS LAST, other_id LIMIT 3;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM popgen_q2_distances ORDER BY distance NULLS LAST, other_id LIMIT 3;


-- RECORDED RESULTS AND EXPLAIN (ANALYZE, BUFFERS); single-run times vary.

-- CREATE VIEW
--  id | species | grp 
-- ----+---------+-----
--   1 |       1 |   1
-- (1 row)
-- 
--  other_id | other_group |       distance        
-- ----------+-------------+-----------------------
--         7 |           1 | 0.0014272121788772598
--        26 |           1 | 0.0014956490210297317
--        55 |           1 | 0.0020333952603199057
-- (3 rows)
-- 
--                                                                                                  QUERY PLAN                                                                                                 
-- ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--  Limit  (cost=146.35..146.36 rows=3 width=14) (actual time=6.279..6.281 rows=3 loops=1)
--    Buffers: shared hit=17873
--    ->  Sort  (cost=146.35..146.38 rows=10 width=14) (actual time=6.279..6.280 rows=3 loops=1)
--          Sort Key: (genetic_distance(me_gt.gt, other_gt.gt)), other.id
--          Sort Method: top-N heapsort  Memory: 25kB
--          Buffers: shared hit=17873
--          ->  GroupAggregate  (cost=146.02..146.22 rows=10 width=14) (actual time=2.856..6.263 rows=299 loops=1)
--                Group Key: other.id
--                Buffers: shared hit=17873
--                ->  Sort  (cost=146.02..146.05 rows=10 width=824) (actual time=2.838..2.860 rows=897 loops=1)
--                      Sort Key: other.id
--                      Sort Method: quicksort  Memory: 243kB
--                      Buffers: shared hit=12556
--                      ->  Nested Loop  (cost=12.75..145.86 rows=10 width=824) (actual time=0.025..2.756 rows=897 loops=1)
--                            Join Filter: ((other_gt.ind_id <> me.id) AND (me.species = other.species))
--                            Rows Removed by Join Filter: 123
--                            Buffers: shared hit=12556
--                            ->  Index Scan using individual_pkey on individual me  (cost=0.28..8.29 rows=1 width=6) (actual time=0.001..0.002 rows=1 loops=1)
--                                  Index Cond: (id = 1)
--                                  Buffers: shared hit=3
--                            ->  Nested Loop  (cost=12.48..137.20 rows=24 width=834) (actual time=0.014..2.699 rows=1020 loops=1)
--                                  Buffers: shared hit=12553
--                                  ->  Hash Join  (cost=12.20..129.77 rows=24 width=826) (actual time=0.013..2.279 rows=1020 loops=1)
--                                        Hash Cond: (region(other_gt.gt) = region(me_gt.gt))
--                                        Buffers: shared hit=9493
--                                        ->  Seq Scan on individual_genotype other_gt  (cost=0.00..107.20 rows=1620 width=413) (actual time=0.001..0.074 rows=1620 loops=1)
--                                              Buffers: shared hit=91
--                                        ->  Hash  (cost=12.17..12.17 rows=3 width=413) (actual time=0.007..0.008 rows=3 loops=1)
--                                              Buckets: 1024  Batches: 1  Memory Usage: 9kB
--                                              Buffers: shared hit=12
--                                              ->  Index Scan using individual_genotype_ind_chrom on individual_genotype me_gt  (cost=0.28..12.17 rows=3 width=413) (actual time=0.001..0.001 rows=3 loops=1)
--                                                    Index Cond: (ind_id = 1)
--                                                    Buffers: shared hit=3
--                                  ->  Index Scan using individual_pkey on individual other  (cost=0.28..0.31 rows=1 width=8) (actual time=0.000..0.000 rows=1 loops=1020)
--                                        Index Cond: (id = other_gt.ind_id)
--                                        Buffers: shared hit=3060
--  Planning:
--    Buffers: shared hit=14
--  Planning Time: 0.113 ms
--  Execution Time: 6.292 ms
-- (40 rows)
-- 


-- QUERY: q3_parallel_reference

-- Serial/parallel CTAS results are equal (9 references). Parallel plan launches 3 workers and uses partial/final aggregation; elapsed time is lower in this run.

-- Measure serial/parallel reference construction without replacing course data.
-- PG16 allows parallel SELECT/CTAS; ordinary INSERT SELECT cannot use it.
-- EXPLAIN ANALYZE executes each CTAS, so these exact plans create the compared rows.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL max_parallel_workers_per_gather = 0;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
CREATE TEMP TABLE popgen_ref_serial ON COMMIT DROP AS
SELECT i.species, reference(q.seq) AS seq
FROM individual_seq q JOIN individual i ON i.id=q.ind_id
GROUP BY i.species, chrom(region(q.seq));
SET LOCAL max_parallel_workers_per_gather = 4;
SET LOCAL parallel_setup_cost = 0;
SET LOCAL min_parallel_table_scan_size = 0;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
CREATE TEMP TABLE popgen_ref_parallel ON COMMIT DROP AS
SELECT i.species, reference(q.seq) AS seq
FROM individual_seq q JOIN individual i ON i.id=q.ind_id
GROUP BY i.species, chrom(region(q.seq));
DO $$
BEGIN
 IF EXISTS (
   (SELECT species,seq::text FROM popgen_ref_serial EXCEPT ALL
    SELECT species,seq::text FROM popgen_ref_parallel)
   UNION ALL
   (SELECT species,seq::text FROM popgen_ref_parallel EXCEPT ALL
    SELECT species,seq::text FROM popgen_ref_serial)
 ) THEN RAISE EXCEPTION 'Q3 serial/parallel reference mismatch'; END IF;
 IF (SELECT count(*) FROM popgen_ref_serial) <>
    (SELECT sum(cardinality(chromosomes)) FROM species) THEN
   RAISE EXCEPTION 'Q3 unexpected reference count'; END IF;
END $$;
SELECT count(*) AS equal_reference_rows FROM popgen_ref_serial;
COMMIT;


-- RECORDED RESULTS AND EXPLAIN (ANALYZE, BUFFERS); single-run times vary.

-- BEGIN
-- SET
--                                                              QUERY PLAN                                                              
-- -------------------------------------------------------------------------------------------------------------------------------------
--  HashAggregate  (cost=117.62..117.83 rows=12 width=38) (actual time=79.829..81.212 rows=9 loops=1)
--    Output: i.species, reference(q.seq), (chrom(region(q.seq)))
--    Group Key: i.species, chrom(region(q.seq))
--    Batches: 1  Memory Usage: 3556kB
--    Buffers: shared hit=22334
--    ->  Hash Join  (cost=15.15..93.32 rows=3240 width=24) (actual time=0.072..4.622 rows=3240 loops=1)
--          Output: i.species, chrom(region(q.seq)), q.seq
--          Inner Unique: true
--          Hash Cond: (q.ind_id = i.id)
--          Buffers: shared hit=9767
--          ->  Seq Scan on public.individual_seq q  (cost=0.00..53.40 rows=3240 width=22) (actual time=0.003..0.219 rows=3240 loops=1)
--                Output: q.ind_id, q.copy, q.seq
--                Buffers: shared hit=21
--          ->  Hash  (cost=8.40..8.40 rows=540 width=6) (actual time=0.051..0.051 rows=540 loops=1)
--                Output: i.species, i.id
--                Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                Buffers: shared hit=3
--                ->  Seq Scan on public.individual i  (cost=0.00..8.40 rows=540 width=6) (actual time=0.003..0.023 rows=540 loops=1)
--                      Output: i.species, i.id
--                      Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=124
--  Planning Time: 0.177 ms
--  Execution Time: 82.038 ms
-- (24 rows)
-- 
-- SET
-- SET
-- SET
--                                                                        QUERY PLAN                                                                        
-- ---------------------------------------------------------------------------------------------------------------------------------------------------------
--  Finalize HashAggregate  (cost=59.51..59.72 rows=12 width=38) (actual time=35.402..36.845 rows=9 loops=1)
--    Output: i.species, reference(q.seq), (chrom(region(q.seq)))
--    Group Key: i.species, (chrom(region(q.seq)))
--    Batches: 1  Memory Usage: 17683kB
--    Buffers: shared hit=22440
--    ->  Gather  (cost=55.34..59.15 rows=36 width=38) (actual time=23.440..27.533 rows=36 loops=1)
--          Output: i.species, (chrom(region(q.seq))), (PARTIAL reference(q.seq))
--          Workers Planned: 3
--          Workers Launched: 3
--          Buffers: shared hit=22440
--          ->  Partial HashAggregate  (cost=55.34..55.55 rows=12 width=38) (actual time=22.686..23.239 rows=9 loops=4)
--                Output: i.species, (chrom(region(q.seq))), PARTIAL reference(q.seq)
--                Group Key: i.species, chrom(region(q.seq))
--                Batches: 1  Memory Usage: 3556kB
--                Buffers: shared hit=22440
--                Worker 0:  actual time=22.954..23.550 rows=9 loops=1
--                  Batches: 1  Memory Usage: 3556kB
--                  Buffers: shared hit=6432
--                Worker 1:  actual time=22.128..22.667 rows=9 loops=1
--                  Batches: 1  Memory Usage: 3556kB
--                  Buffers: shared hit=5440
--                Worker 2:  actual time=22.358..22.838 rows=9 loops=1
--                  Batches: 1  Memory Usage: 3556kB
--                  Buffers: shared hit=5119
--                ->  Parallel Hash Join  (cost=8.06..47.50 rows=1045 width=24) (actual time=0.071..1.547 rows=810 loops=4)
--                      Output: i.species, chrom(region(q.seq)), q.seq
--                      Inner Unique: true
--                      Hash Cond: (q.ind_id = i.id)
--                      Buffers: shared hit=9873
--                      Worker 0:  actual time=0.062..1.820 rows=942 loops=1
--                        Buffers: shared hit=2875
--                      Worker 1:  actual time=0.063..1.460 rows=785 loops=1
--                        Buffers: shared hit=2403
--                      Worker 2:  actual time=0.057..1.506 rows=728 loops=1
--                        Buffers: shared hit=2232
--                      ->  Parallel Seq Scan on public.individual_seq q  (cost=0.00..31.45 rows=1045 width=22) (actual time=0.004..0.078 rows=810 loops=4)
--                            Output: q.ind_id, q.copy, q.seq
--                            Buffers: shared hit=21
--                            Worker 0:  actual time=0.003..0.087 rows=942 loops=1
--                              Buffers: shared hit=6
--                            Worker 1:  actual time=0.004..0.069 rows=785 loops=1
--                              Buffers: shared hit=5
--                            Worker 2:  actual time=0.005..0.071 rows=728 loops=1
--                              Buffers: shared hit=5
--                      ->  Parallel Hash  (cost=5.25..5.25 rows=225 width=6) (actual time=0.017..0.017 rows=135 loops=4)
--                            Output: i.species, i.id
--                            Buckets: 1024  Batches: 1  Memory Usage: 40kB
--                            Buffers: shared hit=3
--                            Worker 0:  actual time=0.006..0.006 rows=0 loops=1
--                            Worker 1:  actual time=0.006..0.006 rows=0 loops=1
--                            Worker 2:  actual time=0.005..0.006 rows=0 loops=1
--                            ->  Parallel Seq Scan on public.individual i  (cost=0.00..5.25 rows=225 width=6) (actual time=0.003..0.023 rows=540 loops=1)
--                                  Output: i.species, i.id
--                                  Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=30
--  Planning Time: 0.135 ms
--  Execution Time: 37.440 ms
-- (58 rows)
-- 
-- DO
--  equal_reference_rows 
-- ----------------------
--                     9
-- (1 row)
-- 
-- COMMIT


-- QUERY: q4_missing_data

-- IDs 40,44,42,41,43 are all wolves in group 1. This is a shared label, not proof of a biological cause. Sum unknown positions / sum positions; scan and aggregate all animals, then top-N sort.

-- Mouaaz / Q4. Weight by positions across chromosomes, not an average of ratios.
-- Requires the completed course pipeline. Unknowns come from counts' fourth column.
\set ON_ERROR_STOP on
-- Give the per-animal calculation a temporary name so we can reuse it below.
CREATE TEMP VIEW popgen_q4_totals AS
-- Group all chromosomes of the same individual together.
SELECT i.id AS ind_id, s.name AS species, i.grp,
       -- Add unknown positions and total positions across those chromosomes.
       sum(c.n_unknown) AS unknown_positions, sum(length(g.gt)) AS total_positions,
       -- Divide the totals, not the average of each chromosome's percentage.
       -- numeric keeps the fractional part; NULLIF avoids division by zero.
       sum(c.n_unknown)::numeric / NULLIF(sum(length(g.gt)), 0) AS unknown_share
-- Attach the animal and species labels so the result is easy to interpret.
FROM individual_genotype g JOIN individual i ON i.id = g.ind_id
JOIN species s ON s.id = i.species
-- For each genotype row, counts() gives four counters; c.n_unknown is the fourth.
CROSS JOIN LATERAL counts(g.gt) c
GROUP BY i.id, s.name, i.grp;
-- Actually run the query and show its plan, timing and buffer activity.
-- Sort largest missing share first, put undefined shares last, and use ID to break ties.
EXPLAIN (ANALYZE, BUFFERS)

-- Return only the five individuals with the highest missing share.
SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;

-- Run the same SELECT normally to display the five result rows.
SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;
-- Group-level context for interpreting what the top five actually share.
SELECT species, grp, count(*) AS individuals,
       -- Here an average is intentional: this is the mean of individual shares within a group.
       round(avg(unknown_share), 6) AS mean_individual_unknown_share
FROM popgen_q4_totals GROUP BY species, grp ORDER BY species, grp;
-- Remove only the temporary view; the stored genotypes are unchanged.
DROP VIEW popgen_q4_totals;


-- RECORDED RESULTS AND EXPLAIN (ANALYZE, BUFFERS); single-run times vary.

-- CREATE VIEW
--                                                                          QUERY PLAN                                                                          
-- -------------------------------------------------------------------------------------------------------------------------------------------------------------
--  Limit  (cost=249.92..249.94 rows=5 width=83) (actual time=4.873..4.875 rows=5 loops=1)
--    Buffers: shared hit=7466
--    ->  Sort  (cost=249.92..253.97 rows=1620 width=83) (actual time=4.872..4.873 rows=5 loops=1)
--          Sort Key: ((sum(c.n_unknown) / (NULLIF(sum(length(g.gt)), 0))::numeric)) DESC NULLS LAST, i.id
--          Sort Method: top-N heapsort  Memory: 25kB
--          Buffers: shared hit=7466
--          ->  HashAggregate  (cost=190.62..223.02 rows=1620 width=83) (actual time=4.707..4.797 rows=540 loops=1)
--                Group Key: i.id, s.name
--                Batches: 1  Memory Usage: 193kB
--                Buffers: shared hit=7460
--                ->  Nested Loop  (cost=16.22..170.37 rows=1620 width=428) (actual time=0.093..3.615 rows=1620 loops=1)
--                      Buffers: shared hit=3938
--                      ->  Hash Join  (cost=16.22..137.96 rows=1620 width=420) (actual time=0.067..0.463 rows=1620 loops=1)
--                            Hash Cond: (i.species = s.id)
--                            Buffers: shared hit=95
--                            ->  Hash Join  (cost=15.15..126.64 rows=1620 width=417) (actual time=0.060..0.336 rows=1620 loops=1)
--                                  Hash Cond: (g.ind_id = i.id)
--                                  Buffers: shared hit=94
--                                  ->  Seq Scan on individual_genotype g  (cost=0.00..107.20 rows=1620 width=413) (actual time=0.003..0.103 rows=1620 loops=1)
--                                        Buffers: shared hit=91
--                                  ->  Hash  (cost=8.40..8.40 rows=540 width=8) (actual time=0.053..0.053 rows=540 loops=1)
--                                        Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                                        Buffers: shared hit=3
--                                        ->  Seq Scan on individual i  (cost=0.00..8.40 rows=540 width=8) (actual time=0.002..0.024 rows=540 loops=1)
--                                              Buffers: shared hit=3
--                            ->  Hash  (cost=1.03..1.03 rows=3 width=7) (actual time=0.003..0.004 rows=3 loops=1)
--                                  Buckets: 1024  Batches: 1  Memory Usage: 9kB
--                                  Buffers: shared hit=1
--                                  ->  Seq Scan on species s  (cost=0.00..1.03 rows=3 width=7) (actual time=0.002..0.002 rows=3 loops=1)
--                                        Buffers: shared hit=1
--                      ->  Function Scan on counts c  (cost=0.00..0.01 rows=1 width=8) (actual time=0.002..0.002 rows=1 loops=1620)
--                            Buffers: shared hit=3843
--  Planning:
--    Buffers: shared hit=327 read=2
--  Planning Time: 0.427 ms
--  Execution Time: 5.059 ms
-- (36 rows)
-- 
--  ind_id | species | grp | unknown_positions | total_positions |     unknown_share      
-- --------+---------+-----+-------------------+-----------------+------------------------
--      40 | wolf    |   1 |              5072 |           90000 | 0.05635555555555555556
--      44 | wolf    |   1 |              5007 |           90000 | 0.05563333333333333333
--      42 | wolf    |   1 |              5005 |           90000 | 0.05561111111111111111
--      41 | wolf    |   1 |              4941 |           90000 | 0.05490000000000000000
--      43 | wolf    |   1 |              4933 |           90000 | 0.05481111111111111111
-- (5 rows)
-- 
--  species | grp | individuals | mean_individual_unknown_share 
-- ---------+-----+-------------+-------------------------------
--  fox     |   1 |          60 |                      0.017036
--  fox     |   2 |          60 |                      0.016995
--  jackal  |   1 |          60 |                      0.017028
--  jackal  |   2 |          60 |                      0.017001
--  wolf    |   1 |         150 |                      0.018292
--  wolf    |   2 |         150 |                      0.016968
-- (6 rows)
-- 
-- DROP VIEW


-- QUERY: q5_compression

-- Compare each stored representation with its own text form. Full scans/hash aggregation are expected. Long equal runs save space; alternating 0/1 costs 8020 bytes vs 1009 text bytes.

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


-- RECORDED RESULTS AND EXPLAIN (ANALYZE, BUFFERS); single-run times vary.

-- === Q5a. individual_seq (dna) per species
--                                        QUERY PLAN                                       
-- ----------------------------------------------------------------------------------------
--  HashAggregate (actual time=71.342..71.344 rows=3 loops=1)
--    Group Key: i.species
--    Batches: 1  Memory Usage: 24kB
--    Buffers: shared hit=12614
--    ->  Hash Join (actual time=0.066..0.617 rows=3240 loops=1)
--          Hash Cond: (q.ind_id = i.id)
--          Buffers: shared hit=24
--          ->  Seq Scan on individual_seq q (actual time=0.005..0.160 rows=3240 loops=1)
--                Buffers: shared hit=21
--          ->  Hash (actual time=0.054..0.055 rows=540 loops=1)
--                Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                Buffers: shared hit=3
--                ->  Seq Scan on individual i (actual time=0.004..0.026 rows=540 loops=1)
--                      Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=224
--  Planning Time: 0.332 ms
--  Execution Time: 71.605 ms
-- 
--  species | n_values | letters  | dna_stored | dna_text | text_over_stored | bits_per_letter | raw_text_column 
-- ---------+----------+----------+------------+----------+------------------+-----------------+-----------------
--  wolf    |     1800 | 54000000 | 13 MB      | 52 MB    |             3.82 |           2.092 | 19 MB
--  fox     |      480 | 19200000 | 4854 kB    | 18 MB    |             3.86 |           2.071 | 6761 kB
--  jackal  |      960 | 13440000 | 3417 kB    | 13 MB    |             3.84 |           2.083 | 4912 kB
-- 
-- === where the dna bytes go: 16-byte header, 8 bytes per N run, 2 bits per letter
--  species | avg_n_runs_per_copy | avg_n_letters_per_copy | pct_bytes_in_n_runs 
-- ---------+---------------------+------------------------+---------------------
--  wolf    |                41.3 |                  489.6 |                4.21
--  fox     |                42.3 |                  640.3 |                3.27
--  jackal  |                16.1 |                  224.1 |                3.53
-- 
-- === dna: when the packing loses (isolated N cost 8 bytes each, a letter costs 1 byte in text)
--       label       | letters | stored | text_form 
-- ------------------+---------+--------+-----------
--  no N             |    1000 |    270 |      1009
--  one run of 100 N |    1000 |    278 |      1009
--  every 2nd is N   |    1000 |   4270 |      1009
--  all N            |    1000 |    278 |      1009
-- 
-- === Q5b. individual_genotype per species
--                                          QUERY PLAN                                         
-- --------------------------------------------------------------------------------------------
--  HashAggregate (actual time=5.629..5.630 rows=3 loops=1)
--    Group Key: i.species
--    Batches: 1  Memory Usage: 24kB
--    Buffers: shared hit=3937
--    ->  Hash Join (actual time=0.045..0.341 rows=1620 loops=1)
--          Hash Cond: (g.ind_id = i.id)
--          Buffers: shared hit=94
--          ->  Seq Scan on individual_genotype g (actual time=0.001..0.097 rows=1620 loops=1)
--                Buffers: shared hit=91
--          ->  Hash (actual time=0.042..0.042 rows=540 loops=1)
--                Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                Buffers: shared hit=3
--                ->  Seq Scan on individual i (actual time=0.002..0.020 rows=540 loops=1)
--                      Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=62
--  Planning Time: 0.132 ms
--  Execution Time: 5.644 ms
-- 
--  species | n_values | positions | gt_stored | gt_text | text_over_stored | bits_per_position 
-- ---------+----------+-----------+-----------+---------+------------------+-------------------
--  wolf    |      900 |  27000000 | 3135 kB   | 26 MB   |              8.4 |            0.9513
--  fox     |      240 |   9600000 | 1011 kB   | 9377 kB |              9.3 |            0.8631
--  jackal  |      480 |   6720000 | 723 kB    | 6567 kB |              9.1 |            0.8819
-- 
-- === genotype: when run-length encoding loses (many short runs)
--      label      | stored | text_form 
-- ----------------+--------+-----------
--  all 0          |     28 |      1009
--  ten 1 in 0     |    180 |      1009
--  alternating 01 |   8020 |      1009
-- 
