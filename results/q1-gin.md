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
of a millisecond or more, depending on load and cache state.

## Result

Six wolves match: 12, 34, 77, 121 (group 1) and 182, 255 (group 2).
The full scan and the index return the same rows: both `EXCEPT ALL` queries are
empty and both counts are 6. The full scan is the correctness baseline.

## Measurements

The linked historical raw log records:

| Case | Plan | Execution time | Top-level shared buffer hits |
|---|---|---|---|
| No index | Seq Scan on individual_genotype | 2.803 ms | 3914 |
| Index + estimator, default settings | Bitmap Index Scan + Recheck | 0.160 ms | 36 |
| Index + estimator, forced scan | Bitmap Index Scan + Recheck | 0.048 ms | 51 |

These are shared buffer hits, not physical reads or unique pages. The default
indexed plan is about 17.5 times faster in this historical run. Index size is
944 kB; table with TOAST is 5504 kB. Earlier prose mixed separate experiments;
only figures supported by the linked log are retained here. Fresh integrated
measurements are in [6 December evidence](integration-2026-12-06.md).

## Why the planner needed help

Without an estimator the planner guesses that `@>` matches half of the rows
(`rows=810` out of 1620; the real answer is 6), so a full scan looks cheaper and
that experiment chose a sequential scan. The fix is in `sql/parts/50_genotype_gin.sql`:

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
index-versus-sequential comparisons and expected indexed results after UPDATE,
DELETE and NULL. The integration oracle additionally compares text, sequential
and verified indexed answers after mutations and pending-list cleanup.

## Reproduction

    docker compose -p pg-popgen-integration exec -T db \
      psql -X -U postgres -d DB_NAME -f /work/scripts/q1_carriers.sql

`DB_NAME` is a disposable database built as in [scripts/README.md](../scripts/README.md).
