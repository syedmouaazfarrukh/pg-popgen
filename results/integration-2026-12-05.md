# Aggregate integration evidence — 5 December 2026

Baseline: `integrate` f89a6eb + Luqman 05aee10, merged as e2c9705. Reference C is unchanged; distance C adds two defensive iterator-exhaustion checks to resolve compiler warnings, without changing valid-input arithmetic. This follow-up adds regression formatting
fixes, meaningful tests, reproducible queries, build dependency and documentation.
Tests ran in a new isolated Compose project `pg-popgen-luqman-review`, a fresh
container and database `popgen_course_20261205`. No other project's service or
main branch was changed. The review container was stopped after validation. [Runtime](2026-12-05/environment.txt): PostgreSQL 16.16,
Debian/aarch64 GCC12.2, provisional development image (not course verification).

Tested implementation/test commit: `70f1afd`. Documentation/evidence is committed separately.

## Observed checks

| Check | Result / evidence |
|---|---|
| Build/install + six regression suites | PASS; [full log](2026-12-05/components.txt) |
| Component pipeline, smoke, Q4/Q5 fixture, five rejected input-pair cases | PASS in same log |
| Independent short-input aggregate oracles | 4096 distance pairs and 125 reference triples; weighted multi-chromosome/NULL/empty/region errors pass |
| Both aggregates in actual parallel execution | Two workers launched, Partial and Finalize nodes; six groups (including unknown and SQL-NULL groups) equal serial results |
| Real course pipeline | 3240 DNA rows → reference(dna) → 9 references → 1620 genotypes; [load](2026-12-05/course-load.txt) |
| Reference oracle | [All nine aggregate outputs exactly match a freshly generated raw-text voting oracle](2026-12-05/reference-oracle.txt) |
| Genotype oracle | [All 1620 strings and counts match](2026-12-05/genotype-oracle.txt) |
| Q2 | Wolves 7,26,55; all in wolf 1's group 1; [plan/results](2026-12-05/q2.txt) |
| Distance oracle | [All 299 wolf-1 distances agree](2026-12-05/distance-oracle.txt), computed independently from raw DNA and oracle references |
| Q3 | [Three workers launched, equal nine references](2026-12-05/q3.txt); serial CTAS 102.857ms, parallel CTAS 34.150ms in this single run |
| Q4/Q5 with actual reference aggregate | [Q4](2026-12-05/q4.txt), [Q5](2026-12-05/q5.txt); replaces oracle-seeded pipeline for this dated run |
| Full-component presence gate | [Expected failure](2026-12-05/full-gate.txt): only genotype GIN @> opclass missing |

Q2's full plan took 6.996ms in this run. Q4 top IDs remain 40,44,42,41,43
(wolf/group1). These timings are observations, not repeatable speed promises.
Q3's roughly 3.01× ratio includes CTAS writing nine temporary rows, with query
settings shown in the raw log. Both runs use the same SELECT. Equal results
support the tested paths/inputs; they do not prove every possible state correct.

## Reproduction

Run `scripts/test_components.sh` using the Docker commands in
[the integration guide](../docs/integration.md). It requires launched workers
and partial/final nodes as well as equality; unavailable workers cause failure.
The aggregate fixture is transactional and rolls back its regular source table.

For the private course archive, follow [scripts/README.md](../scripts/README.md),
then run Q2/Q3/Q4/Q5 scripts against the resulting dedicated database. Inputs are
not redistributed. The source copy used for this review was loaded into
`/tmp/genomics-dataset` inside its disposable container.

Independent checks (run from repository root; exports go to ignored data/local):

```sh
python3 tests/oracles/course_reference.py data/local/genomics-dataset data/local/oracle-reference.tsv
# Export reference_seq as tab-separated species, seq::text ordered by species/chromosome;
# compare byte-for-byte with oracle-reference.tsv.
python3 tests/oracles/check_course_genotypes.py data/local/genomics-dataset data/local/oracle-reference.tsv data/local/genotype-checks.csv
python3 tests/oracles/check_course_distances.py data/local/genomics-dataset data/local/oracle-reference.tsv data/local/distances.csv
```

Genotype export columns: ind_id, chrom(region(gt)) AS chrom,
md5(split_part(gt::text,' ',2)) AS letters_md5, then counts(gt)'s four columns.
Distance export: run q2_closest_wolves.sql and export all rows of its session-local
popgen_q2_distances view as CSV with header. Do not export just the top three.

## Remaining gates

Harry GIN/Q1, scan/index equality and measured benefit; course-image build;
submission SQL/source ZIP and presentation; team review/approval before main.
See [Luqman's review](../docs/reviews/2026-12-05-luqman-integration.md) for tracked
nonblocking extreme-size/cancellation/state-validation hardening tasks.
