# Q2 — Closest relatives of wolf 1

Owner: Luqman. Original branch evidence: `luqman/aggregates` at 05aee10; run date not recorded. Database: `popgen_test`, PostgreSQL 16. Fresh integrated rerun: [5 December evidence](integration-2026-12-05.md). Executable query: [q2_closest_wolves.sql](../scripts/q2_closest_wolves.sql).

## Question

> *For wolf 1, rank the other wolves by `genetic_distance` and return the three closest.
>  Is the closest one in the same group?*
> — INFO-H-417 project handout, Q2

## SQL

```sql
SELECT other.id        AS other_id,
       other.grp       AS other_group,
       genetic_distance(me_gt.gt, other_gt.gt) AS distance
  FROM individual me
  JOIN individual_genotype me_gt     ON me_gt.ind_id = me.id
  JOIN individual_genotype other_gt  ON region(other_gt.gt) = region(me_gt.gt)
                                     AND other_gt.ind_id <> me.id
  JOIN individual other              ON other.id = other_gt.ind_id
                                     AND other.species = me.species
 WHERE me.id = 1
 GROUP BY other.id, other.grp
 ORDER BY distance NULLS LAST, other.id
 LIMIT 3;
```

## Result

| other_id | other_group | distance                |
|----------|-------------|-------------------------|
| 7        | 1           | 0.0014272121788772598   |
| 26       | 1           | 0.0014956490210297317   |
| 55       | 1           | 0.0020333952603199057   |

Wolf 1 is in group **1** (`SELECT grp FROM individual WHERE id = 1;` → 1).

**Answer to the handout question**: yes, the closest wolf (id 7) is in the same group as wolf 1. All three closest wolves are in group 1 in this supplied dataset; this observation alone does not establish a biological conclusion.

## EXPLAIN (ANALYZE, BUFFERS)

```
Limit  (cost=147.81..147.82 rows=3 width=14) (actual time=12.310..12.313 rows=3 loops=1)
  Buffers: shared hit=17873
  ->  Sort  (cost=147.81..147.83 rows=10 width=14) (actual time=12.308..12.311 rows=3 loops=1)
        Sort Key: (genetic_distance(me_gt.gt, other_gt.gt)), other.id
        Sort Method: top-N heapsort  Memory: 25kB
        ->  GroupAggregate  (cost=147.48..147.68 rows=10 width=14) (actual time=6.344..12.275 rows=299 loops=1)
              Group Key: other.id
              ->  Sort  (cost=147.48..147.50 rows=10 width=824) (actual time=6.288..6.324 rows=897 loops=1)
                    Sort Key: other.id
                    Sort Method: quicksort  Memory: 243kB
                    ->  Nested Loop  (cost=12.48..147.31 rows=10 width=824) (actual time=0.093..6.096 rows=897 loops=1)
                          Join Filter: ((other_gt.ind_id <> me.id) AND (me.species = other.species))
                          Rows Removed by Join Filter: 123
                          ->  Seq Scan on individual me  (actual time=0.008..0.025 rows=1 loops=1)
                                Filter: (id = 1)
                          ->  Nested Loop  (cost=12.48..137.20 rows=24 width=834) (actual time=0.060..5.956 rows=1020 loops=1)
                                ->  Hash Join  (cost=12.20..129.77 rows=24 width=826) (actual time=0.057..5.170 rows=1020 loops=1)
                                      Hash Cond: (region(other_gt.gt) = region(me_gt.gt))
                                      ->  Seq Scan on individual_genotype other_gt  (actual time=0.003..0.126 rows=1620 loops=1)
                                      ->  Hash  (actual time=0.031..0.031 rows=3 loops=1)
                                            ->  Index Scan using individual_genotype_ind_chrom on individual_genotype me_gt  (actual time=0.005..0.006 rows=3 loops=1)
                                                  Index Cond: (ind_id = 1)
                                ->  Index Scan using individual_pkey on individual other  (actual time=0.001..0.001 rows=1 loops=1020)
                                      Index Cond: (id = other_gt.ind_id)
Planning Time: 0.508 ms
Execution Time: 12.380 ms
```

## Plan commentary

- The index scan finds wolf 1's three chromosomes in about 5–6 microseconds in this recorded plan.
- The intermediate region join produces 1020 rows. After species/self filtering, **897 chromosome pairs** reach the aggregate: 299 other wolves × 3 chromosomes.
- The transition function accumulates differences and jointly known positions across those chromosome pairs; the final function divides once per wolf. It does not average chromosome distances.
- Top-N heapsort selects three wolves, with ID as a deterministic tie-breaker and NULL distances last.
- The original execution took 12.380ms. Runtime depends on environment, cache and data. A larger dataset may make parallel execution attractive, but does not guarantee a parallel plan.
