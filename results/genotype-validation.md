# Mouaaz component validation - 2026-12-03

Code baseline: `80b942b` on `mouaaz/genotype` (depends on YANIS `6be8fe6`).
The subsequent development-image correction pins server and headers to the same
version; see current tests/docker/Dockerfile. Runtime actually measured:
PostgreSQL **16.16**, Debian bookworm, aarch64, Docker Desktop. This is a
provisional environment, **not the unavailable course image**. Installing latest
PGDG development headers initially upgraded the 16.15 base; we detected this via
`SELECT version()` and pinned the final image rather than reporting 16.15 tests.

## Checks that passed

- Native compile against Homebrew PostgreSQL 16.15 (not an installation/runtime
  test). Apple Clang emitted existing PostgreSQL header format-attribute warnings.
- Linux build/install: no compiler warnings in captured build output.
- `make installcheck`: regions, dna, genotype, genotype_build all passed.
- Genotype oracle: all 64 three-position values; 64 counts, 192 gets, 384 slices;
  24,576 pattern/contained-interval cases against independent text semantics.
- Constructor: 101 valid single-position copy/reference combinations; expected
  errors for inconsistent references/regions; all symbol/NULL/boundary tests.
- TOAST: short stored value, 100,000 alternating values, five-million-position
  single run; DNA inputs with long N run. Counts and slices agree.
- Component integration: real YANIS DNA -> Mouaaz genotype using hand-computed
  references; repeated population yields four rows; pattern finds one animal;
  weighted missing share is exactly 5/10, not the mean of chromosome ratios.
- Full supplied data: 3,240 typed DNA rows, 9 **oracle** references, 1,620 genotypes.
  Independent raw-text arithmetic compared all 1,620 genotype strings (MD5) AND
  all four counts against the C results: zero mismatches.

The first new pg_regress run used empty expected files to capture formatting.
Its output was reviewed, including every expected error and hand-calculated
result, before saving the expectations and rerunning successfully. Unexpected
oracle assertion failures were not accepted as expected output.

## Q4 evidence and limits

SQL: `scripts/q4_missing_data.sql`.
Actual SQL results and `EXPLAIN (ANALYZE, BUFFERS)`:
[course run](2026-12-03/q4-course-oracle.txt).

| Rank | Individual | Species | Group | Unknown / positions | Share |
|---|---|---|---|---|---|
| 1 | 40 | wolf | 1 | 5,072 / 90,000 | 0.05635556 |
| 2 | 44 | wolf | 1 | 5,007 / 90,000 | 0.05563333 |
| 3 | 42 | wolf | 1 | 5,005 / 90,000 | 0.05561111 |
| 4 | 41 | wolf | 1 | 4,941 / 90,000 | 0.05490000 |
| 5 | 43 | wolf | 1 | 4,933 / 90,000 | 0.05481111 |

All five are wolves in group 1. This observation does not establish a biological
cause or prove kinship. The query adds unknown counts and lengths over all an
animal's chromosomes, then divides once. The plan scans 1,620 genotypes, calls
counts for each row, aggregates by animal and sorts for the top five. A GIN index
is irrelevant to this all-row analysis. The captured execution time is 4.501 ms,
not a stable performance guarantee or a comparison with another implementation.

References for this run came from `tests/oracles/course_reference.py`, which
independently counts raw A/C/G/T and chooses A/C/G/T on ties. They did **not** come
from Luqman's PostgreSQL aggregate, which has not been supplied. All genotypes
were checked with `tests/oracles/check_course_genotypes.py`. This validates the
constructor and Q4 provisionally, not reference aggregation, distance, parallel
execution, GIN or Q1-Q3. Rerun with the real aggregate before final submission.

## Reproduce the component checks

```sh
docker compose -p pg-popgen-integration up -d --build --wait
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
docker compose -p pg-popgen-integration stop
```

This isolated database has no published host port. No existing project container
or shared volume is used. It is not safe to point PGXS installcheck at an unrelated
server: it recreates its own regression database.
