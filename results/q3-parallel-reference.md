# Q3 — Parallel aggregation of reference(dna)

Owner: Luqman. Original branch evidence: `luqman/aggregates` at 05aee10; run date not recorded. Database: `popgen_test`, PostgreSQL 16. The displayed original plans are excerpts. [Fresh complete plans and validation](integration-2026-12-05.md) include buffers and exact settings.

## Question

> *Build `reference_seq` once with `max_parallel_workers_per_gather = 0` and once with 4
>  (if no parallel plan appears, set `parallel_setup_cost` and `min_parallel_table_scan_size` to 0).
>  Compare both plans and times, and check that the results are equal.*
> — INFO-H-417 project handout, Q3

## Why the SELECT, not the full INSERT

PostgreSQL 16 generally does not generate parallel plans for ordinary data-modifying queries such as `INSERT ... SELECT`. This is not specifically caused by reference_seq's foreign key. SELECT and the SELECT underlying CREATE TABLE AS can use parallel execution. See [the PostgreSQL 16 rule](https://www.postgresql.org/docs/16/when-can-parallel-query-be-used.html).

The executable [q3_parallel_reference.sql](../scripts/q3_parallel_reference.sql) uses EXPLAIN ANALYZE on two CREATE TEMP TABLE AS statements. Each actual plan creates the rows compared afterward. It leaves reference_seq unchanged; reported CTAS times include materializing nine result rows.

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

## Equality check and interpretation

Run [scripts/q3_parallel_reference.sql](../scripts/q3_parallel_reference.sql) for complete SQL: explicit serial/parallel settings, a consistent seq alias, bidirectional EXCEPT ALL comparison, and expected row count. The original equality report was zero differences; the fresh 5 December run also found nine equal reference rows.

- `max_parallel_workers_per_gather = 4` allows up to four background workers; the leader is additional. The recorded planner chose three, and three launched. Four is a ceiling, not a required count.
- Partial/final aggregation exercises combine, serialize and deserialize. Result equality supports correctness for the tested inputs and execution, rather than proving every possible state correct.
- The original recorded times were 126.256ms serial and 68.701ms parallel (~1.84×). Setup, state transfer and final merging contribute overhead. More data does not guarantee a larger speedup.
- The fresh rerun and complete buffers/plans are linked above. Timings from different runs/environments should not be mixed into one speedup calculation.
