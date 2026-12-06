# Luqman integration review — 5 December 2026

Reviewed `origin/luqman/aggregates` at `05aee10`, merged with `integrate` at
`f89a6eb` (merge commit `e2c9705`). Two independent read-only reviews plus runtime
checks. Harry remains responsible for GIN/Q1. Main was not merged.

## Short message for Luqman

Your reference voting and distance calculation look good, and the integrated
results now pass independent checks. I fixed the expected-output blank lines
that made your regression fail, added missing edge/parallel tests, and made Q2/Q3
runnable. I also corrected a few explanations in the reports. Harry can now
start GIN from integrate; no change to the shared genotype interface was needed.

## Fixed during integration

| Issue | Simple explanation | Change |
|---|---|---|
| Regression output formatting | Extra blank lines caused failure although answers matched | Normalized tests/expected/aggregates.out; all six suites pass |
| Missing test coverage | Single-row examples did not test cross-chromosome weighting, NULLs or worker-state merging | Added tests/integration/aggregates.sql: 4096 independent distance pairs, 125 voting triples, weighted/NULL/errors and partial/final parallel equality |
| Q3 reproduction | Placeholder SELECTs were not runnable and the output alias was inconsistent | Added scripts/q3_parallel_reference.sql with exact plans/materialized comparisons |
| Q3 explanation | INSERT restriction is general in PG16, not caused specifically by the FK; worker limit excludes leader | Corrected report with official documentation links |
| Q2 explanation | Timing units/row counts were inaccurate; performance and biological conclusions were too strong | Corrected commentary and added executable Q2 script |
| Ignored iterator result | The compiler warned that a failed run read could leave values uninitialized | Check both iterator return values and error on unexpected exhaustion |
| Header dependency | Changing aggregates.h would not rebuild its consumers | Added it to Makefile dependencies |
| Hidden failure details | Scratch directory was removed before the regression diff could be inspected | Runner prints the diff before cleanup |

No aggregate algorithm or public interface was changed. Two defensive checks were added to genetic_distance.c: if an iterator unexpectedly runs out early, raise an error instead of using uninitialized run values. Valid stored inputs behave identically; this also resolves the compiler warnings. The actual dataset
produces 9 references matching the independent voting oracle, 1620 genotype
strings/counts matching independent arithmetic, and all 299 wolf-1 distances
matching the raw-text oracle. Both aggregates exercised real parallel workers;
Q3 separately launched three workers and returned the same nine references.
See [complete evidence](../../results/integration-2026-12-05.md).

## Follow-up tasks for Luqman (not Harry/GIN blockers)

- Add overflow checks: reference uint32 counts and distance int64 totals can
  overflow on extreme workloads. Our course dataset is far below those limits.
- Add periodic CHECK_FOR_INTERRUPTS() inside long loops, so cancellations can
  be noticed during a long function call.
- Validate serialized reference header/length/payload size before allocation.
  Current transport is internal to the same PostgreSQL server; this review did
  not fuzz invalid internal states or claim a portable external wire format.
- Explain transition/combine/final and serialize/deserialize, state ownership,
  tie order, ignored N votes, and weighted distance in the team teach-back.

These are tracked hardening tasks, not claims that the course results are wrong.
Course-image reproduction, GIN/Q1, final packaging and team defence remain gates.
