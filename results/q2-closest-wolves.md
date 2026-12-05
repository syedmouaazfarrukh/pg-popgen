# Q2 — Closest relatives of wolf 1

Owner: Luqman. Database: `popgen_test`, PostgreSQL 16.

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

**Answer to the handout question**: yes, the closest wolf (id 7) is in the same group as wolf 1. All three closest wolves are in group 1, strong signal that the two groups capture real genetic structure.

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

- **Wolf 1's 3 chromosomes retrieved via index**: `Index Scan using individual_genotype_ind_chrom` (built by Mouaaz's `30_build_genotypes.sql`), condition `ind_id = 1`. 3 rows, < 1 μs.
- **Full scan of `individual_genotype` for the other side**: 1 620 rows, 0.1 ms — the table is small enough that a sequential scan beats any index for this query.
- **Hash join on the region** matches each of wolf 1's 3 chromosomes to the same chromosome of every other individual: 1 020 rows (3 × ~340 after filtering out non-wolves and self, yielding 897 after the join filter).
- **GroupAggregate** calls `genetic_distance(me.gt, other.gt)` once per *(other wolf, chromosome)* pair and folds the three chromosome results into one distance per wolf → 299 groups.
- **Top-N heapsort** picks the 3 smallest without sorting all 299.
- **Execution time: 12.4 ms** for 1 020 chromosome comparisons (~12 μs per pair). The run-level work in `genetic_distance_trans` scales to the number of runs per genotype, not to the ~30 k positions, which is why the whole query stays well under a hundred ms.
- Single-process plan: for 299 target wolves, the parallel overhead wouldn't pay off. On a bigger population the planner would switch to a parallel plan (available since the aggregate is `PARALLEL = SAFE`).