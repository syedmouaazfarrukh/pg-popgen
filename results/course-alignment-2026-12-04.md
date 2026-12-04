# Course alignment audit: constructor correction and validation

Date: 2026-12-04. Starting commit: `77a639f` on `integrate`. Source changes:
unknown-copy precedence in `src/genotype_build.c`, matching SQL comment, and
expanded `genotype_build` regression. See the commit containing this report
for the final source revision. Course references: [alignment map](../docs/team/course-alignment.md).

## Why code changed

The project handout p.3 says an unreadable copy produces unknown genotype.
The earlier implementation checked manually inconsistent reference N first,
so `(N,A,N)` and `(A,N,N)` incorrectly raised an error under that rule.
Unknown-copy propagation now takes precedence. Ref=N with two readable copies
still raises an explicitly documented policy error. Valid species-reference
pipeline outputs are unaffected by this ordering change.

## Environment and command

Isolated Compose project `pg-popgen-integration`, no host ports, provisional
Debian PostgreSQL 16.16-1.pgdg12+1 on aarch64; GCC 12.2.0. This is not the
course image. The course lab now identifies that image by name, but it remains
unavailable for execution.

```sh
docker compose -p pg-popgen-integration up -d --build --wait
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
```

The runner builds/installs current code, recreates its disposable regression
database, and runs all available suites plus the small Q4/Q5 pipeline and
five pairing-rejection scenarios. Close other regression-database connections
before running it.

## Failure before fix, pass after fix

New expected behaviour was written before changing C. Against the previous C:

```text
ok 1 - regions
ok 2 - dna
ok 3 - dna_toast
ok 4 - genotype
not ok 5 - genotype_build
# 1 of 5 tests failed.
```

A separate direct `(N,A,N)` query also raised the old reference-is-N error.
After the code change, the same suites and reviewed expectations produced:

```text
ok 1 - regions
ok 2 - dna
ok 3 - dna_toast
ok 4 - genotype
ok 5 - genotype_build
# All 5 tests passed.
PASS: rejected missing_copy
PASS: rejected duplicate_copy
PASS: rejected missing_reference
PASS: rejected duplicate_reference
PASS: rejected wrong_reference_region
Component checks passed. This does not certify aggregates, GIN or Q1-Q3.
```

Per-test elapsed times omitted here; this is correctness evidence, not a
performance comparison. Full local logs are in ignored `.qa/course-alignment/`.
The constructor oracle now exercises all 125 single-position input combinations:
109 expected genotype results and 16 expected invalid-reference errors.
Both asymmetric cases also have explicit displayed regression results.

Post-build direct query:

```sql
SELECT genotype('1:1 N'::dna, '1:1 A'::dna, '1:1 N'::dna) AS unknown_first,
       genotype('1:1 A'::dna, '1:1 N'::dna, '1:1 N'::dna) AS unknown_second;
-- unknown_first = '1:1 ?', unknown_second = '1:1 ?'
```

## Limits

The full course dataset and Q1-Q5 were not rerun in this audit. Earlier Q4/Q5
numbers remain dated oracle-reference evidence. No aggregate/GIN or course-image
acceptance is claimed. No public helper signature, run layout or exact matching
semantics changed. Main remains outside this integration work.

## 🔌 Connections needed

| Missing | Why | Checks enabled |
|---|---|---|
| Course image artifact/build instructions | Named in labs but unavailable locally | Course-environment reproduction |
| Real aggregates and GIN | Components still absent from current integration | Complete pipeline, parallel tests, Q1-Q3 |
| Instructor guidance for unspecified cases | Team policies are not explicit handout requirements | Counts signature/edge-policy confirmation |
