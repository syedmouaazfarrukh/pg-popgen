# Full GIN integration — 6 December 2026

Harry's `harry/gin` at `07033de` was merged with `integrate` `035b498` and Mo's
preserved local learning work. Implementation/test hardening commit: `52d7a18`;
follow-up smoke/exact-plan test commit: `589045b`. Runtime: PostgreSQL 16.16,
Debian/aarch64, matching development headers, GCC 12.2. This is the provisional
development image, not the unavailable course image.

Mo explicitly requested tested integration into main. All local tracked and
untracked edits were backed up before merging. His three C/header learning
files retain their exact bytes, including the intentional TESTING CHANGE message;
SQL learning comments are preserved too. No original teammate branch was rewritten.

## Checks observed

| Check | Result and raw evidence |
|---|---|
| Build/install and seven suites | PASS, no compiler warnings; [components](2026-12-06-integration/components.txt) |
| Full component gate | Both aggregates and actual genotype GIN opclass found; same log and [environment](2026-12-06-integration/environment-and-gate.txt) |
| Independent GIN oracle | 3,882 checks: 1,294 patterns × 3 phases (initial, updates/deletes/NULL, pending-list cleanup). Exact aggregate query EXPLAIN verifies Bitmap Index Scan; answers equal ordinary-text oracle and sequential scan. [final oracle + team smoke](2026-12-06-integration/team-and-gin.txt) |
| Boundary/TOAST cases | Shifted regions, chromosomes, stored unknown vs zero, all-zero/all-wildcard patterns, variant keys plus outside bounds, NULL, dense/toasted 10k values, high chromosomes across sign-bit boundary, known variant at INT32_MAX |
| Aggregate checks | 4,096 distance pairs, 125 reference triples, weighted/NULL/errors and two actual workers with partial/final execution; components log |
| Clean checkout | Commit52d7a18 freshly cloned, built and all checks passed; [clean clone](2026-12-06-integration/clean-clone.txt). The later589045b changes only test verification/smoke, checked separately above. |
| Course pipeline | Fresh database popgen_course_20261206: 3,240 DNA → 9 real reference aggregates → 1,620 genotypes; [load](2026-12-06-integration/course-load.txt) |
| Independent course oracles | [all9 references](2026-12-06-integration/reference-oracle.txt), [all1620 genotype strings/counts](2026-12-06-integration/genotype-oracle.txt), [all299 wolf-1 distances](2026-12-06-integration/distance-oracle.txt) match raw-text calculations |
| Q1 | Same six wolves:12,34,77,121,182,255. Default planner uses GIN. Full scan1.248ms vs default indexed0.179ms (about7×); forced indexed0.080ms. [plan/results](2026-12-06-integration/q1.txt) |
| Q2 | Closest wolves7,26,55, all group1. [plan/results](2026-12-06-integration/q2.txt) |
| Q3 | Equal9 references; three workers launched. Serial85.737ms vs parallel38.279ms. [plan/results](2026-12-06-integration/q3.txt) |
| Q4 | IDs40,44,42,41,43; wolves/group1. [weighted results/plans](2026-12-06-integration/q4.txt) |
| Q5 | DNA text/stored ratios3.82–3.86; genotype8.4–9.3. Alternating genotype loses:8020 bytes vs1009 text bytes. [results/plans](2026-12-06-integration/q5.txt) |
| DNA small access | 200 evaluations of5m-base stored value: length0.168ms,10-letter slice0.277ms, text expansion1288.905ms. [benchmark](2026-12-06-integration/dna-benchmark.txt) |

Times are single-run observations, not promises. C code and SQL definitions are
identical for course checks and the implementation commit; additional later edits
are tests/docs only. Shared buffer hits must not be described as physical reads.
Harry's historical Q1 report was corrected against its own raw log, not replaced
with these new timings.

## Integration fixes

No matching algorithm defect was found in two independent code reviews. Added
interrupt checks and explicit detoast-copy cleanup to GIN; retained exact `@>`
and Harry's selectivity registration. Q1 now raises on answer differences rather
than only printing them. Full presence gate now runs automatically. Expanded GIN
coverage and corrected stale runner/status and Q1 reporting.

A development-only oracle initially overflowed while constructing its max-position
SQL fixture, then encountered an index snapshot/planning limitation after bulk
updates before index creation. The fixture was corrected (safe endpoint arithmetic,
index created before updates); final strict checks pass without bypassing the plan
assertion. These were test setup issues, not changes to production matching.

## Reproduction and remaining scope

Use [the team guide](../docs/team/final-test-guide.md), then the private dataset
instructions in [scripts/README.md](../scripts/README.md). Course data is not
redistributed in Git. Seven-suite success does not replace course-image testing,
final presentation, assembled submission package or team approval. Optional
extreme-workload aggregate hardening remains in Luqman's review. No such edge was
hit by the supplied course workload.

## Local runtime handoff

Primary integration container rebuilt with all checks passing again. Existing
popgen_practice was backed up; missing GIN SQL was applied in a transaction and
registered as extension members without deleting practice data. Team smoke passes
there. Browser API on127.0.0.1:18081 returns counts7,2,0,1 and reports GIN ready.
Validated popgen_course_20261206 restored into the primary container separately;
3240/9/1620 row counts, six Q1 IDs and full presence gate verified.
[Runtime log](2026-12-06-integration/local-runtime.txt). Primary DB/UI stay running.
The final smoke assertions also explicitly reject unexpected NULLs.

## Late course-image runner follow-up

Harry pushed96357a9 while the first main integration was completing. Merged his
root-build/postgres-user-check split and retained the full presence and independent
GIN gates in test_checks.sh. Final combined runner at d5b3912 passes locally:
[peer-auth runner log](2026-12-06-integration/peer-auth-runner.txt). No C change
occurred in this follow-up. His [course-image report](course-image-check.md)
identifies PG16.15 and branch-level passes; final main rerun/raw evidence is still
needed because that image is not available in Mo's environment.
