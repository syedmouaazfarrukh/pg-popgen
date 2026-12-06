# Check in the course image

Date: 2026-12-06. Branch: harry/gin (clean `git archive` export, committed files only).

Image: `info-h417-course-image:latest`, PostgreSQL 16.15 (Ubuntu 24.04, aarch64).

## Scope of this evidence

This is Harry's reported course-image check on his branch, received in commit
96357a9 during the integration handoff. The actual course image and raw test log
are not available in Mo's local environment. It does not independently verify
the final merged tree's additional hardening and expanded test runner. Preserve
this teammate evidence; reproduce the final tree once Harry shares the image or
runs the final main commit. The numeric table below is his reported experiment,
not the separate raw-log-backed integration measurement.

## What was done

1. Build and install as in `build-extension.sh` (Lab 3):
   `make USE_PGXS=1 clean && make USE_PGXS=1 && make USE_PGXS=1 install`.
   No error, no warning.
2. `CREATE EXTENSION popgen;` and `\dAc gin genotype` show
   `genotype_gin_ops` (gin, genotype, storage bigint, default).
3. `make USE_PGXS=1 installcheck` as the `postgres` OS user: 7 tests of 7 pass
   (regions, dna, dna_toast, genotype, genotype_build, aggregates, genotype_gin).
4. `scripts/test_components.sh` (now split with `scripts/test_checks.sh`):
   suites, component fixtures, pair rejection and parallel aggregate checks pass,
   in this image and in the provisional image.
5. Course dataset loaded in a separate database, then scripts 10, 20 and 30:
   3240 sequences, 9 references, 1620 genotypes.
6. `scripts/q1_carriers.sql`.

## Q1 result

Same 6 wolves as before: 12, 34, 77, 121 (group 1), 182, 255 (group 2).

| Measure | Provisional image (16.16) | Course image (16.15) |
|---|---|---|
| No index | 3.03 ms, 3914 shared hits | 3.91 ms, 3914 shared hits |
| GIN, default settings | 0.16 ms, 36 shared hits | 0.18 ms, 36 shared hits |
| Index size | 944 kB | 944 kB |
| Table size with TOAST | 5504 kB | 5504 kB |
| Index vs sequential scan | identical (6 / 6) | identical (6 / 6) |

The planner picks the Bitmap Index Scan without forcing it, so the
`contsel` / `contjoinsel` estimators work in this image too.

## Why `test_components.sh` changed

The course image accepts the `postgres` role on the local socket only for the
`postgres` OS user. Build and install still run as root; the checks run as
`postgres` through `runuser` (`scripts/test_checks.sh`).

## Conclusion

The build and the tests pass in the course image. The report identifies the course version as 16.15. Final merged-tree
reproduction/image access remains the D04 follow-up.
