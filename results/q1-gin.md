# Q1 with the genotype GIN index

Q1: which wolves have a 1 at 2:16002, 2:16008, 2:16016 and 2:16028?
The four positions are written as one pattern: region `2:16002-16028`, a `1` at
offsets 0, 6, 14 and 26, and `?` everywhere else. Script:
[scripts/q1_carriers.sql](../scripts/q1_carriers.sql). Raw log of a rerun:
[2026-12-06/q1.txt](2026-12-06/q1.txt).

Data: the course dataset loaded and built by the three pipeline scripts
(3240 DNA rows, 9 references, 1620 genotypes), in a disposable database.
Machine: development container, not the course image. These are single-run
observations, not speed promises: a rerun changes the times by a few hundredths
of a millisecond.

## Result

Six wolves match: 12, 34, 77, 121 (group 1) and 182, 255 (group 2).
The full scan and the index return the same rows: both `EXCEPT ALL` queries are
empty and both counts are 6. The full scan is the correctness baseline.

## Measurements

| Case | Plan | Execution time | Pages read |
|---|---|---|---|
| No index | Seq Scan on individual_genotype | 3.03 ms | 3914 |
| Index, no estimator, default settings | Seq Scan (index not chosen) | 2.96 ms | 3914 |
| Index, no estimator, scan forced | Bitmap Index Scan + Recheck | 0.13 ms | 39 |
| Index + estimator, default settings | Bitmap Index Scan + Recheck | 0.16 ms | 36 |

With the estimator the index is about 20 times faster and reads about 100 times
fewer pages. In the same run the no-index plan took 3.30 ms.
Index build: 41 ms. Index size: 944 kB, for a table of 5504 kB (with TOAST).

## Why the planner needed help

Without an estimator the planner guesses that `@>` matches half of the rows
(`rows=810` out of 1620; the real answer is 6), so a full scan looks cheaper and
the index is never chosen. The fix is in `sql/parts/50_genotype_gin.sql`:

    ALTER OPERATOR @> (genotype, genotype) SET (RESTRICT = contsel, JOIN = contjoinsel);

`contsel` and `contjoinsel` assume a small fraction of matches. The estimate
drops to `rows=2` and the planner picks the index by itself. This is a fixed
guess, not a statistics-based one; a better estimator is possible future work.

## Why the answer is the same

The index only proposes candidates. `consistent` accepts every row whose
required 1 and 2 values are all present in the index, and always asks for a
recheck, so PostgreSQL runs the real `@>` on each candidate. A pattern with no
1 or 2 (only 0 and `?`) has no keys: it scans the whole index and the recheck
decides. `tests/sql/genotype_gin.sql` checks this on small tables, including an
index-versus-sequential comparison after UPDATE, DELETE and NULL, and it fails
if the planner stops using the index.

## Reproduction

    docker compose -p pg-popgen-integration exec -T db \
      psql -X -U postgres -d DB_NAME -f /work/scripts/q1_carriers.sql

`DB_NAME` is a disposable database built as in [scripts/README.md](../scripts/README.md).
