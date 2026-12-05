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
