-- Run the checks first, then answer the five project questions.
-- Q1: FIND wolves with the required pattern. Compare with and without GIN.
-- Q2: RANK the three wolves closest to wolf 1.
-- Q3: COMPARE reference building with one process and with parallel workers.
-- Q4: COUNT missing positions and show the five highest shares.
-- Q5: MEASURE space saved by DNA packing and genotype runs.
--
-- Run: psql -X -d YOUR_COURSE_DATABASE -f results/tests-and-queries.sql
-- First install popgen, load the course data and run scripts 10, 20 and 30.
-- Use a separate test database: Q1 rebuilds an index and the benchmark uses bench_dna.
-- Run in psql; backslash commands do not work in a browser SQL editor.
-- Stop if a check fails. Run make installcheck separately for the regression tests.
-- EXPLAIN ANALYZE runs a query and shows its plan and time; SELECT shows its answer.
-- Saved results and full plans: PostgreSQL 16.16, 7 December 2026. Timings vary.


-- Check that the prepared data tables exist.
\set ON_ERROR_STOP on
DO $$ BEGIN
 IF to_regclass('individual_seq') IS NULL OR to_regclass('reference_seq') IS NULL
    OR to_regclass('individual_genotype') IS NULL THEN
  RAISE EXCEPTION 'Load the course data and run pipeline scripts 10,20,30 first';
 END IF;
END $$;



-- TEST 1: Are the aggregates and GIN installed?
-- Source: tests/integration/require_full_extension.sql

-- Check that the aggregates and GIN operator class are installed.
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



-- TEST 2: Do all four team components work on small examples?
-- Source: tests/integration/team_smoke.sql

-- Basic checks for all four components.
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



-- TEST 3: Does GIN return the same matches as a full scan?
-- Source: tests/integration/gin.sql

-- Compare text matching, sequential scans and GIN.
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

-- Also test very large chromosome numbers and positions.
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
   -- Calculate matches from plain text and coordinates.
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



-- TEST 4: Are reference, distance and parallel results correct?
-- Source: tests/integration/aggregates.sql

-- Check aggregates against plain-text calculations.
\set ON_ERROR_STOP on
BEGIN;

-- Compare all 4096 pairs of three-position genotypes.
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



-- Check reference voting for all 125 triples of letters.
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



-- Use a regular table so workers can scan it, including unknown and NULL groups.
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



-- Run the parallel query and check its actual plan.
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



-- TEST 5: Are length and short slices faster than expanding all DNA?
-- Source: tests/bench_dna.sql

-- Compare length and a 10-letter slice with reading all five million letters.
-- Repeat 200 times, first from a table and then from a value built in the query.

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




-- Test results (recorded on PostgreSQL 16.16).
-- Basic component checks passed; GIN returned rows 1 and 2 as expected.
-- Five-million-letter DNA benchmark, 200 repetitions:
--   Stored value: length 0.173 ms; short slice 0.300 ms; full text 1301.644 ms.
--   In memory:    length 0.140 ms; short slice 0.134 ms; full text 1269.232 ms.
-- Small reads used fewer buffers than expanding the whole sequence.


-- Q1: Pattern search
-- Which wolves have genotype 1 at chromosome 2 positions 16002, 16008, 16016 and 16028?
-- GIN finds candidates; the matching operator checks them exactly.



\set ON_ERROR_STOP on
-- 1. Put 1 at the four required positions; ? ignores the others.
\set pat '2:16002-16028 1?????1???????1???????????1'


\echo === Q1 without GIN: the full scan is the correctness baseline
-- 2. Run without GIN and save the matching wolves.
DROP INDEX IF EXISTS individual_genotype_gin_idx;
CREATE TEMP TABLE q1_seq AS
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype;
SELECT * FROM q1_seq ORDER BY id;
EXPLAIN (ANALYZE, BUFFERS)
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype ORDER BY i.id;


\echo === Q1 with GIN
-- 3. Add GIN and measure the same query.
CREATE INDEX individual_genotype_gin_idx ON individual_genotype USING gin (gt);
ANALYZE individual_genotype;
\echo --- planner choice, default settings
EXPLAIN (ANALYZE, BUFFERS)
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype ORDER BY i.id;
\echo --- forced through the index
-- Force GIN for the comparison, then restore the setting.
SET enable_seqscan = off;
CREATE TEMP TABLE q1_idx AS
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype;
EXPLAIN (ANALYZE, BUFFERS)
SELECT i.id, i.grp FROM individual i JOIN individual_genotype g ON g.ind_id = i.id
WHERE i.species = 1 AND g.gt @> :'pat'::genotype ORDER BY i.id;
RESET enable_seqscan;


\echo === result sets must be identical (both lists below must be empty)
-- 4. Both difference lists must be empty: the index must not change the answer.
SELECT * FROM q1_seq EXCEPT ALL SELECT * FROM q1_idx;
SELECT * FROM q1_idx EXCEPT ALL SELECT * FROM q1_seq;
SELECT (SELECT count(*) FROM q1_seq) AS seq_rows, (SELECT count(*) FROM q1_idx) AS idx_rows;
-- Also show the space used by the index and table.
SELECT pg_size_pretty(pg_relation_size('individual_genotype_gin_idx')) AS gin_index,
       pg_size_pretty(pg_table_size('individual_genotype')) AS table_with_toast;


-- Stop the script if the two answers differ.
DO $$
BEGIN
 IF EXISTS (
   (SELECT * FROM q1_seq EXCEPT ALL SELECT * FROM q1_idx)
   UNION ALL
   (SELECT * FROM q1_idx EXCEPT ALL SELECT * FROM q1_seq)
 ) THEN RAISE EXCEPTION 'Q1 sequential/index result mismatch'; END IF;
END $$;


-- Q1 results
-- Wolves: 12, 34, 77, 121, 182, 255. Both methods return the same six rows.
-- GIN narrows the candidates; the heap scan rechecks the full pattern.

-- Without GIN
--  Sort  (cost=122.55..122.55 rows=1 width=6) (actual time=1.113..1.113 rows=6 loops=1)
--    Sort Key: i.id
--    Sort Method: quicksort  Memory: 25kB
--    Buffers: shared hit=3914
--    ->  Hash Join  (cost=111.28..122.54 rows=1 width=6) (actual time=1.088..1.111 rows=6 loops=1)
--          Hash Cond: (i.id = g.ind_id)
--          Buffers: shared hit=3914
--          ->  Seq Scan on individual i  (cost=0.00..9.75 rows=300 width=6) (actual time=0.002..0.017 rows=300 loops=1)
--                Filter: (species = 1)
--                Rows Removed by Filter: 240
--                Buffers: shared hit=3
--          ->  Hash  (cost=111.25..111.25 rows=2 width=4) (actual time=1.083..1.083 rows=6 loops=1)
--                Buckets: 1024  Batches: 1  Memory Usage: 9kB
--                Buffers: shared hit=3911
--                ->  Seq Scan on individual_genotype g  (cost=0.00..111.25 rows=2 width=4) (actual time=0.036..1.082 rows=6 loops=1)
--                      Filter: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                      Rows Removed by Filter: 1614
--                      Buffers: shared hit=3911
--  Planning:
--    Buffers: shared hit=12
--  Planning Time: 0.052 ms
--  Execution Time: 1.119 ms

-- With GIN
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
--                ->  Bitmap Heap Scan on individual_genotype g  (cost=38.90..46.04 rows=2 width=4) (actual time=0.011..0.021 rows=6 loops=1)
--                      Recheck Cond: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                      Heap Blocks: exact=6
--                      Buffers: shared hit=33
--                      ->  Bitmap Index Scan on individual_genotype_gin_idx  (cost=0.00..38.90 rows=2 width=0) (actual time=0.006..0.006 rows=6 loops=1)
--                            Index Cond: (gt @> '2:16002-16028 1?????1???????1???????????1'::genotype)
--                            Buffers: shared hit=9
--  Planning:
--    Buffers: shared hit=26
--  Planning Time: 0.093 ms
--  Execution Time: 0.069 ms

-- GIN encouraged with enable_seqscan = off
--  Sort  (cost=62.68..62.69 rows=1 width=6) (actual time=0.023..0.023 rows=6 loops=1)
--    Sort Key: i.id
--    Sort Method: quicksort  Memory: 25kB
--    Buffers: shared hit=51
--    ->  Nested Loop  (cost=39.19..62.67 rows=1 width=6) (actual time=0.009..0.022 rows=6 loops=1)
--          Buffers: shared hit=51
--          ->  Bitmap Heap Scan on individual_genotype g  (cost=38.90..46.04 rows=2 width=4) (actual time=0.007..0.015 rows=6 loops=1)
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
--                ->  Index Scan using individual_pkey on individual i  (cost=0.28..8.29 rows=1 width=6) (actual time=0.001..0.001 rows=1 loops=6)
--                      Index Cond: (id = g.ind_id)
--                      Filter: (species = 1)
--                      Buffers: shared hit=18
--  Planning:
--    Buffers: shared hit=13
--  Planning Time: 0.041 ms
--  Execution Time: 0.030 ms


\echo === Q2: Closest wolves
-- Q2: Closest wolves
-- Which other wolves have the smallest genetic distance from wolf 1?

\set ON_ERROR_STOP on
-- 1. Calculate one distance for each other wolf, using all shared chromosomes.
CREATE OR REPLACE TEMP VIEW popgen_q2_distances AS
SELECT other.id AS other_id, other.grp AS other_group,
       genetic_distance(me_gt.gt, other_gt.gt) AS distance
FROM individual me
JOIN individual_genotype me_gt ON me_gt.ind_id = me.id
-- Pair the same chromosome region and exclude wolf 1 itself.
JOIN individual_genotype other_gt ON region(other_gt.gt) = region(me_gt.gt)
                                  AND other_gt.ind_id <> me.id
JOIN individual other ON other.id = other_gt.ind_id AND other.species = me.species
WHERE me.id = 1
GROUP BY other.id, other.grp;
-- 2. Show wolf 1, then the three smallest distances and their group labels.
SELECT id, species, grp FROM individual WHERE id = 1;
SELECT * FROM popgen_q2_distances ORDER BY distance NULLS LAST, other_id LIMIT 3;
-- 3. Measure the query that finds the closest three.
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM popgen_q2_distances ORDER BY distance NULLS LAST, other_id LIMIT 3;


-- Q2 results
-- Wolf 1 and the closest wolves are all in group 1.
-- Wolf 7: 0.0014272121788772598
-- Wolf 26: 0.0014956490210297317
-- Wolf 55: 0.0020333952603199057
-- Distance is calculated for all other wolves, then sorted; GIN does not rank distances.

-- Q2 plan
--  Limit  (cost=146.35..146.36 rows=3 width=14) (actual time=6.518..6.519 rows=3 loops=1)
--    Buffers: shared hit=17873
--    ->  Sort  (cost=146.35..146.38 rows=10 width=14) (actual time=6.518..6.519 rows=3 loops=1)
--          Sort Key: (genetic_distance(me_gt.gt, other_gt.gt)), other.id
--          Sort Method: top-N heapsort  Memory: 25kB
--          Buffers: shared hit=17873
--          ->  GroupAggregate  (cost=146.02..146.22 rows=10 width=14) (actual time=2.940..6.501 rows=299 loops=1)
--                Group Key: other.id
--                Buffers: shared hit=17873
--                ->  Sort  (cost=146.02..146.05 rows=10 width=824) (actual time=2.924..2.947 rows=897 loops=1)
--                      Sort Key: other.id
--                      Sort Method: quicksort  Memory: 243kB
--                      Buffers: shared hit=12556
--                      ->  Nested Loop  (cost=12.75..145.86 rows=10 width=824) (actual time=0.021..2.850 rows=897 loops=1)
--                            Join Filter: ((other_gt.ind_id <> me.id) AND (me.species = other.species))
--                            Rows Removed by Join Filter: 123
--                            Buffers: shared hit=12556
--                            ->  Index Scan using individual_pkey on individual me  (cost=0.28..8.29 rows=1 width=6) (actual time=0.001..0.001 rows=1 loops=1)
--                                  Index Cond: (id = 1)
--                                  Buffers: shared hit=3
--                            ->  Nested Loop  (cost=12.48..137.20 rows=24 width=834) (actual time=0.011..2.790 rows=1020 loops=1)
--                                  Buffers: shared hit=12553
--                                  ->  Hash Join  (cost=12.20..129.77 rows=24 width=826) (actual time=0.010..2.360 rows=1020 loops=1)
--                                        Hash Cond: (region(other_gt.gt) = region(me_gt.gt))
--                                        Buffers: shared hit=9493
--                                        ->  Seq Scan on individual_genotype other_gt  (cost=0.00..107.20 rows=1620 width=413) (actual time=0.001..0.073 rows=1620 loops=1)
--                                              Buffers: shared hit=91
--                                        ->  Hash  (cost=12.17..12.17 rows=3 width=413) (actual time=0.005..0.006 rows=3 loops=1)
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
--  Planning Time: 0.089 ms
--  Execution Time: 6.528 ms


\echo === Q3: Parallel references
-- Q3: Parallel references
-- Does building references with workers give the same answer, and is it faster?
-- Look for Workers Launched, Partial, Finalize and Execution Time in the plan.

\set ON_ERROR_STOP on
BEGIN;
-- 1. Build one reference per species and chromosome without workers.
SET LOCAL max_parallel_workers_per_gather = 0;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
CREATE TEMP TABLE popgen_ref_serial ON COMMIT DROP AS
SELECT i.species, reference(q.seq) AS seq
FROM individual_seq q JOIN individual i ON i.id=q.ind_id
GROUP BY i.species, chrom(region(q.seq));
-- 2. Repeat with up to four workers. The plan shows how many actually ran.
SET LOCAL max_parallel_workers_per_gather = 4;
SET LOCAL parallel_setup_cost = 0;
SET LOCAL min_parallel_table_scan_size = 0;
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
CREATE TEMP TABLE popgen_ref_parallel ON COMMIT DROP AS
SELECT i.species, reference(q.seq) AS seq
FROM individual_seq q JOIN individual i ON i.id=q.ind_id
GROUP BY i.species, chrom(region(q.seq));
-- 3. Check both versions produced exactly the same references and row count.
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
-- Remove the temporary comparison tables.
COMMIT;


-- Q3 results
-- Both runs produce the same 9 references.
-- Workers share the scan and aggregation; the final step combines their results.

-- Serial
--  HashAggregate  (cost=117.62..117.83 rows=12 width=38) (actual time=76.844..78.163 rows=9 loops=1)
--    Output: i.species, reference(q.seq), (chrom(region(q.seq)))
--    Group Key: i.species, chrom(region(q.seq))
--    Batches: 1  Memory Usage: 3556kB
--    Buffers: shared hit=22311
--    ->  Hash Join  (cost=15.15..93.32 rows=3240 width=24) (actual time=0.049..3.980 rows=3240 loops=1)
--          Output: i.species, chrom(region(q.seq)), q.seq
--          Inner Unique: true
--          Hash Cond: (q.ind_id = i.id)
--          Buffers: shared hit=9744
--          ->  Seq Scan on public.individual_seq q  (cost=0.00..53.40 rows=3240 width=22) (actual time=0.001..0.196 rows=3240 loops=1)
--                Output: q.ind_id, q.copy, q.seq
--                Buffers: shared hit=21
--          ->  Hash  (cost=8.40..8.40 rows=540 width=6) (actual time=0.042..0.042 rows=540 loops=1)
--                Output: i.species, i.id
--                Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                Buffers: shared hit=3
--                ->  Seq Scan on public.individual i  (cost=0.00..8.40 rows=540 width=6) (actual time=0.002..0.020 rows=540 loops=1)
--                      Output: i.species, i.id
--                      Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=12
--  Planning Time: 0.051 ms
--  Execution Time: 78.503 ms

-- Parallel
--  Finalize HashAggregate  (cost=59.51..59.72 rows=12 width=38) (actual time=56.168..57.646 rows=9 loops=1)
--    Output: i.species, reference(q.seq), (chrom(region(q.seq)))
--    Group Key: i.species, (chrom(region(q.seq)))
--    Batches: 1  Memory Usage: 17683kB
--    Buffers: shared hit=22440
--    ->  Gather  (cost=55.34..59.15 rows=36 width=38) (actual time=49.167..52.144 rows=36 loops=1)
--          Output: i.species, (chrom(region(q.seq))), (PARTIAL reference(q.seq))
--          Workers Planned: 3
--          Workers Launched: 3
--          Buffers: shared hit=22440
--          ->  Partial HashAggregate  (cost=55.34..55.55 rows=12 width=38) (actual time=22.869..23.228 rows=9 loops=4)
--                Output: i.species, (chrom(region(q.seq))), PARTIAL reference(q.seq)
--                Group Key: i.species, chrom(region(q.seq))
--                Batches: 1  Memory Usage: 3556kB
--                Buffers: shared hit=22440
--                Worker 0:  actual time=14.023..14.505 rows=9 loops=1
--                  Batches: 1  Memory Usage: 3556kB
--                  Buffers: shared hit=3291
--                Worker 1:  actual time=13.612..14.036 rows=9 loops=1
--                  Batches: 1  Memory Usage: 3556kB
--                  Buffers: shared hit=3292
--                Worker 2:  actual time=14.779..15.107 rows=9 loops=1
--                  Batches: 1  Memory Usage: 3556kB
--                  Buffers: shared hit=3928
--                ->  Parallel Hash Join  (cost=8.06..47.50 rows=1045 width=24) (actual time=0.068..1.821 rows=810 loops=4)
--                      Output: i.species, chrom(region(q.seq)), q.seq
--                      Inner Unique: true
--                      Hash Cond: (q.ind_id = i.id)
--                      Buffers: shared hit=9873
--                      Worker 0:  actual time=0.058..0.739 rows=471 loops=1
--                        Buffers: shared hit=1459
--                      Worker 1:  actual time=0.055..0.782 rows=471 loops=1
--                        Buffers: shared hit=1459
--                      Worker 2:  actual time=0.058..1.101 rows=571 loops=1
--                        Buffers: shared hit=1760
--                      ->  Parallel Seq Scan on public.individual_seq q  (cost=0.00..31.45 rows=1045 width=22) (actual time=0.005..0.110 rows=810 loops=4)
--                            Output: q.ind_id, q.copy, q.seq
--                            Buffers: shared hit=21
--                            Worker 0:  actual time=0.007..0.055 rows=471 loops=1
--                              Buffers: shared hit=3
--                            Worker 1:  actual time=0.005..0.053 rows=471 loops=1
--                              Buffers: shared hit=3
--                            Worker 2:  actual time=0.008..0.082 rows=571 loops=1
--                              Buffers: shared hit=4
--                      ->  Parallel Hash  (cost=5.25..5.25 rows=225 width=6) (actual time=0.017..0.017 rows=135 loops=4)
--                            Output: i.species, i.id
--                            Buckets: 1024  Batches: 1  Memory Usage: 40kB
--                            Buffers: shared hit=3
--                            Worker 0:  actual time=0.004..0.005 rows=0 loops=1
--                            Worker 1:  actual time=0.006..0.007 rows=0 loops=1
--                            Worker 2:  actual time=0.008..0.008 rows=0 loops=1
--                            ->  Parallel Seq Scan on public.individual i  (cost=0.00..5.25 rows=225 width=6) (actual time=0.002..0.023 rows=540 loops=1)
--                                  Output: i.species, i.id
--                                  Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=12
--  Planning Time: 0.085 ms
--  Execution Time: 58.117 ms


\echo === Q4: Missing data
-- Q4: Missing data
-- Which five animals have the highest proportion of unknown genotype positions?

\set ON_ERROR_STOP on
-- 1. Calculate totals for each animal across all its chromosomes.
CREATE TEMP VIEW popgen_q4_totals AS
SELECT i.id AS ind_id, s.name AS species, i.grp,
       sum(c.n_unknown) AS unknown_positions, sum(length(g.gt)) AS total_positions,
       -- Missing share = total unknown / total positions, not an average of chromosome shares.
       sum(c.n_unknown)::numeric / NULLIF(sum(length(g.gt)), 0) AS unknown_share
FROM individual_genotype g JOIN individual i ON i.id = g.ind_id
JOIN species s ON s.id = i.species
-- counts() supplies the unknown count for each genotype.
CROSS JOIN LATERAL counts(g.gt) c
GROUP BY i.id, s.name, i.grp;
-- 2. Measure the query for the top five missing shares.
EXPLAIN (ANALYZE, BUFFERS)

SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;

-- 3. Display those five animals; inspect their species and group.
SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;
-- 4. Show the average animal share in each group for comparison.
SELECT species, grp, count(*) AS individuals,
       round(avg(unknown_share), 6) AS mean_individual_unknown_share
FROM popgen_q4_totals GROUP BY species, grp ORDER BY species, grp;
-- Remove the temporary view.
DROP VIEW popgen_q4_totals;


-- Q4 results
-- Animal | Unknown / total | Missing share
-- 40     | 5072 / 90000    | 5.6356%
-- 44     | 5007 / 90000    | 5.5633%
-- 42     | 5005 / 90000    | 5.5611%
-- 41     | 4941 / 90000    | 5.4900%
-- 43     | 4933 / 90000    | 5.4811%
-- All five are wolves in group 1; this does not explain the cause.
-- All genotypes must be counted, so a full scan is needed.

-- Q4 plan
--  Limit  (cost=249.92..249.94 rows=5 width=83) (actual time=4.283..4.284 rows=5 loops=1)
--    Buffers: shared hit=7440
--    ->  Sort  (cost=249.92..253.97 rows=1620 width=83) (actual time=4.282..4.283 rows=5 loops=1)
--          Sort Key: ((sum(c.n_unknown) / (NULLIF(sum(length(g.gt)), 0))::numeric)) DESC NULLS LAST, i.id
--          Sort Method: top-N heapsort  Memory: 25kB
--          Buffers: shared hit=7440
--          ->  HashAggregate  (cost=190.62..223.02 rows=1620 width=83) (actual time=4.140..4.224 rows=540 loops=1)
--                Group Key: i.id, s.name
--                Batches: 1  Memory Usage: 193kB
--                Buffers: shared hit=7437
--                ->  Nested Loop  (cost=16.22..170.37 rows=1620 width=428) (actual time=0.066..3.162 rows=1620 loops=1)
--                      Buffers: shared hit=3915
--                      ->  Hash Join  (cost=16.22..137.96 rows=1620 width=420) (actual time=0.058..0.415 rows=1620 loops=1)
--                            Hash Cond: (i.species = s.id)
--                            Buffers: shared hit=95
--                            ->  Hash Join  (cost=15.15..126.64 rows=1620 width=417) (actual time=0.053..0.295 rows=1620 loops=1)
--                                  Hash Cond: (g.ind_id = i.id)
--                                  Buffers: shared hit=94
--                                  ->  Seq Scan on individual_genotype g  (cost=0.00..107.20 rows=1620 width=413) (actual time=0.001..0.084 rows=1620 loops=1)
--                                        Buffers: shared hit=91
--                                  ->  Hash  (cost=8.40..8.40 rows=540 width=8) (actual time=0.050..0.050 rows=540 loops=1)
--                                        Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                                        Buffers: shared hit=3
--                                        ->  Seq Scan on individual i  (cost=0.00..8.40 rows=540 width=8) (actual time=0.002..0.023 rows=540 loops=1)
--                                              Buffers: shared hit=3
--                            ->  Hash  (cost=1.03..1.03 rows=3 width=7) (actual time=0.003..0.003 rows=3 loops=1)
--                                  Buckets: 1024  Batches: 1  Memory Usage: 9kB
--                                  Buffers: shared hit=1
--                                  ->  Seq Scan on species s  (cost=0.00..1.03 rows=3 width=7) (actual time=0.002..0.002 rows=3 loops=1)
--                                        Buffers: shared hit=1
--                      ->  Function Scan on counts c  (cost=0.00..0.01 rows=1 width=8) (actual time=0.002..0.002 rows=1 loops=1620)
--                            Buffers: shared hit=3820
--  Planning:
--    Buffers: shared hit=46
--  Planning Time: 0.149 ms
--  Execution Time: 4.308 ms


-- Q5: Compression
-- For each species, how much space do DNA and genotypes use compared with text?
-- DNA uses packed bases; genotypes use runs. Many short runs can cost more than text.
-- A text_over_stored ratio above 1 means our stored value uses less space.

\set ON_ERROR_STOP on
\pset footer off

-- Stored = pg_column_size(value); text = octet_length(value::text).
-- Raw text may already be compressed by PostgreSQL.

-- 1. Measure DNA storage and text size for each species.
\echo '=== Q5a. individual_seq (dna) per species'
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT i.species, sum(pg_column_size(q.seq)), sum(octet_length(q.seq::text))
FROM individual_seq q JOIN individual i ON i.id = q.ind_id
GROUP BY i.species;

-- Show sizes, compression ratios and bits per letter.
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

-- 2. Check how much DNA space is used by runs of N.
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

-- 3. Try DNA examples: isolated Ns need more run records.
\echo '=== dna: when the packing loses (isolated N cost 8 bytes each, a letter costs 1 byte in text)'
SELECT label, length(d) AS letters, pg_column_size(d) AS stored, octet_length(d::text) AS text_form
FROM (VALUES
  ('no N',              dna('1:1-1000', repeat('ACGT', 250))),
  ('one run of 100 N',  dna('1:1-1000', repeat('N', 100) || repeat('ACGT', 225))),
  ('every 2nd is N',    dna('1:1-1000', repeat('AN', 500))),
  ('all N',             dna('1:1-1000', repeat('N', 1000)))
) v(label, d);

SELECT to_regtype('genotype') IS NOT NULL AS has_genotype \gset
\if :has_genotype
-- 4. Compare stored genotypes with their text form for each species.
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

-- 5. Try genotype examples: long equal runs save space; alternating values do not.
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


-- Q5 results
-- Species | DNA stored / text | Genotype stored / text
-- wolf    | 13 MB / 52 MB     | 3135 kB / 26 MB
-- fox     | 4854 kB / 18 MB   | 1011 kB / 9377 kB
-- jackal  | 3417 kB / 13 MB   | 723 kB / 6567 kB
-- Both queries scan every value to total its size per species.
-- For 1000 positions: all-zero genotype = 28 bytes; alternating 01 = 8020; text = 1009.
-- Long runs save space. Many short runs can use more space than text.

-- DNA sizes
--  HashAggregate (actual time=70.383..70.384 rows=3 loops=1)
--    Group Key: i.species
--    Batches: 1  Memory Usage: 24kB
--    Buffers: shared hit=12591
--    ->  Hash Join (actual time=0.049..0.590 rows=3240 loops=1)
--          Hash Cond: (q.ind_id = i.id)
--          Buffers: shared hit=24
--          ->  Seq Scan on individual_seq q (actual time=0.002..0.178 rows=3240 loops=1)
--                Buffers: shared hit=21
--          ->  Hash (actual time=0.046..0.046 rows=540 loops=1)
--                Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                Buffers: shared hit=3
--                ->  Seq Scan on individual i (actual time=0.002..0.022 rows=540 loops=1)
--                      Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=12
--  Planning Time: 0.040 ms
--  Execution Time: 70.393 ms

-- Genotype sizes
--  HashAggregate (actual time=7.261..7.262 rows=3 loops=1)
--    Group Key: i.species
--    Batches: 1  Memory Usage: 24kB
--    Buffers: shared hit=3914
--    ->  Hash Join (actual time=0.054..0.543 rows=1620 loops=1)
--          Hash Cond: (g.ind_id = i.id)
--          Buffers: shared hit=94
--          ->  Seq Scan on individual_genotype g (actual time=0.001..0.204 rows=1620 loops=1)
--                Buffers: shared hit=91
--          ->  Hash (actual time=0.051..0.051 rows=540 loops=1)
--                Buckets: 1024  Batches: 1  Memory Usage: 30kB
--                Buffers: shared hit=3
--                ->  Seq Scan on individual i (actual time=0.002..0.027 rows=540 loops=1)
--                      Buffers: shared hit=3
--  Planning:
--    Buffers: shared hit=12
--  Planning Time: 0.072 ms
--  Execution Time: 7.277 ms


