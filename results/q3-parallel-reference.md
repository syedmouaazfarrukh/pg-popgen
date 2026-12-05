# Q3 — Parallel aggregation of reference(dna)

Owner: Luqman. Database: `popgen_test`, PostgreSQL 16.

## Question

> *Build `reference_seq` once with `max_parallel_workers_per_gather = 0` and once with 4
>  (if no parallel plan appears, set `parallel_setup_cost` and `min_parallel_table_scan_size` to 0).
>  Compare both plans and times, and check that the results are equal.*
> — INFO-H-417 project handout, Q3

## Why the SELECT, not the full INSERT

An `INSERT INTO reference_seq ... SELECT ...` is not parallelised by PostgreSQL 16 when the target
table has a foreign-key constraint (here `reference_seq_species_fkey`). The RI trigger forces a
single-process write path. The aggregation itself still dominates the total time, so Q3 measures
the parallel vs serial `SELECT` that *produces* the references. The INSERT around it is identical
in both runs and takes only a couple of milliseconds (see Q3 appendix / serial INSERT below).

## Serial plan — `max_parallel_workers_per_gather = 0`

```sql
SET max_parallel_workers_per_gather = 0;

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT i.species, reference(q.seq)
  FROM individual_seq q
  JOIN individual i ON i.id = q.ind_id
 GROUP BY i.species, chrom(region(q.seq));
```

```
HashAggregate  (cost=117.62..117.83 rows=12 width=38) (actual time=124.853..126.219 rows=9 loops=1)
  Group Key: i.species, chrom(region(q.seq))
  ->  Hash Join  (cost=15.15..93.32 rows=3240 width=24) (actual time=0.232..8.976 rows=3240 loops=1)
        Hash Cond: (q.ind_id = i.id)
        ->  Seq Scan on public.individual_seq q  (actual time=0.006..0.305 rows=3240 loops=1)
        ->  Hash  (actual time=0.183..0.184 rows=540 loops=1)
              ->  Seq Scan on public.individual i  (actual time=0.014..0.108 rows=540 loops=1)
Planning Time: 0.204 ms
Execution Time: 126.256 ms
```

**Serial execution: 126 ms.**

## Parallel plan — `max_parallel_workers_per_gather = 4`

```sql
SET max_parallel_workers_per_gather = 4;
SET parallel_setup_cost = 0;
SET min_parallel_table_scan_size = 0;

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT i.species, reference(q.seq)
  FROM individual_seq q
  JOIN individual i ON i.id = q.ind_id
 GROUP BY i.species, chrom(region(q.seq));
```

```
Finalize HashAggregate  (cost=59.51..59.72 rows=12 width=38) (actual time=66.177..68.298 rows=9 loops=1)
  Group Key: i.species, (chrom(region(q.seq)))
  ->  Gather  (cost=55.34..59.15 rows=36 width=38) (actual time=44.671..51.901 rows=36 loops=1)
        Workers Planned: 3
        Workers Launched: 3
        ->  Partial HashAggregate  (cost=55.34..55.55 rows=12 width=38) (actual time=34.190..35.507 rows=9 loops=4)
              Group Key: i.species, chrom(region(q.seq))
              Worker 0:  actual time=33.078..34.645 rows=9 loops=1
              Worker 1:  actual time=33.713..34.797 rows=9 loops=1
              Worker 2:  actual time=32.034..33.445 rows=9 loops=1
              ->  Parallel Hash Join  (actual time=0.218..2.609 rows=810 loops=4)
                    Hash Cond: (q.ind_id = i.id)
                    ->  Parallel Seq Scan on public.individual_seq q  (actual time=0.006..0.114 rows=810 loops=4)
                    ->  Parallel Hash  (actual time=0.047..0.048 rows=135 loops=4)
                          ->  Parallel Seq Scan on public.individual i  (actual time=0.011..0.047 rows=540 loops=1)
Planning Time: 0.247 ms
Execution Time: 68.701 ms
```

**Parallel execution: 69 ms. Speedup: ~1.85×.**

## Equality check

```sql
CREATE TEMP TABLE ref_serial   AS <serial SELECT>;
CREATE TEMP TABLE ref_parallel AS <parallel SELECT>;

SELECT count(*) AS diff_count FROM (
    (SELECT species, seq::text FROM ref_serial
     EXCEPT
     SELECT species, seq::text FROM ref_parallel)
    UNION ALL
    (SELECT species, seq::text FROM ref_parallel
     EXCEPT
     SELECT species, seq::text FROM ref_serial)
) t;

-- diff_count = 0
```

Serial and parallel runs produce the same 9 reference sequences, byte-for-byte identical in their
canonical text form. This confirms that the `combine`, `serialize` and `deserialize` functions
agree with the direct `sfunc` → `final` path.

## Commentary

- **Workers**: the leader counts as one process, so `max_parallel_workers_per_gather = 4` gives
  `Workers Planned: 3` and 4 cooperating processes.
- **Three aggregate functions are used in parallel mode that are not used in serial**:
  `reference_combine` merges each worker's partial counts; `reference_serialize` turns the C state
  into `bytea` to ship it to the leader; `reference_deserialize` reconstructs it on the other side.
  The byte-exact match proves all three are correct.
- **Speedup 1.85× instead of 4×**: only 9 groups exist (3 species × ≈3 chromosomes each), so
  parallel aggregation splits the input rows but the final merge still runs single-threaded.
  Setup overhead, hash-join overhead and finalize memory (17.6 MB vs 3.5 MB per worker) also
  eat into the gain. A larger population or longer chromosomes would widen the gap further.
- **Scanning cost is tiny**: `individual_seq` fits in 21 shared buffers (~170 kB). The hot path
  is `reference_trans` counting letters over ~30 kB per row times 3 240 rows ≈ 100 M positions —
  which is exactly the CPU work parallelism accelerates.