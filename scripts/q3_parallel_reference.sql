-- Measure serial/parallel reference construction without replacing course data.
-- PG16 allows parallel SELECT/CTAS; ordinary INSERT SELECT cannot use it.
-- EXPLAIN ANALYZE executes each CTAS, so these exact plans create the compared rows.
\set ON_ERROR_STOP on
\echo === Q3: Parallel references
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
