# Integration evidence - 4 December 2026

Code tested: **4c3b167**, from a fresh local Git clone of `integrate` (tracked files
only). This includes YANIS 6be8fe6, Harry c1f4d16 and Mouaaz 875ac84 histories.
Subsequent evidence/documentation commits do not change the tested source.

Environment: pinned `postgres:16.16-bookworm` plus exactly matching PGDG server
development package (`16.16-1.pgdg12+1`), Debian/aarch64, Docker Desktop. Compiler:
GCC 12.2.0. Compose project `pg-popgen-clean-20261204`, isolated database and no
published host ports. This is **not the unavailable course image**.

## Available-component result: PASS

From the fresh clone:

```sh
docker compose -p pg-popgen-clean-20261204 up -d --no-build --wait
docker compose -p pg-popgen-clean-20261204 exec -T db sh /work/scripts/test_components.sh
```

The image had first been built using the committed Dockerfile. The script builds
in a new container-local directory, installs, recreates the PGXS test database,
and runs the fixture/guard tests. [Complete output](2026-12-04/clean-components.txt).

- Five suites pass: regions, dna, dna_toast, genotype, genotype_build.
- Harry's preserved `popgen_version()` returns `popgen 1.0`.
- 24,576 exhaustive genotype pattern/interval comparisons pass.
- Both 100,000-letter N-containing stored DNA fixtures agree with text slices.
- The hand-computed pipeline, weighted Q4 and both Q5 sections pass.
- Five invalid-population cases fail as intended: missing/duplicate copy,
  missing/duplicate reference, wrong reference region.
- No compiler warnings or unexpected SQL errors in this clean run.

## Course-data result: provisional PASS

The course ZIP was extracted only under ignored data/local. Its original
schema.sql, load.sql and tables.sql were loaded into fresh popgen_test, then
scripts/10_build_sequences.sql populated 3,240 DNA rows. Independent Python raw
letter counting supplied 9 reference rows (not a PostgreSQL aggregate). The real
C constructor and scripts/30_build_genotypes.sql produced 1,620 genotypes.

A fresh export of every genotype's letters MD5 and four counts matched the
independent raw-text oracle for all 1,620 rows. This is evidence for the available
components, not aggregate, parallel or index correctness.

[Q4 results and plan](2026-12-04/q4-course-oracle.txt): IDs 40,44,42,41,43; all
wolves in group 1. Results agree with the prior component run. The plan scans
1,620 genotypes, counts their categories, joins animal/species metadata, aggregates
by individual and sorts the top five. Execution time in this run: 4.536 ms. An
index for pattern search is not relevant to this all-row aggregation.

[Q5 results and both plans](2026-12-04/q5-course-oracle.txt):

| Species | DNA text / stored | Genotype text / stored |
|---|---|---|
| Wolf | 3.82x | 8.4x |
| Fox | 3.86x | 9.3x |
| Jackal | 3.84x | 9.1x |

Text means octet_length of the full text form, including region prefix; stored
means pg_column_size of the typed value. This is a per-representation comparison,
not a comparison of two DNA copies with one genotype. Plans show scans and joins
followed by per-species aggregation; whole-dataset size accounting needs all rows.
DNA plan time: 73.076 ms; genotype: 5.559 ms. These are individual observed runs,
not performance guarantees. Raw-text physical storage is additionally measured in
Q5's output; text values can themselves be compressed by PostgreSQL.

The loss example is preserved: 1,000 alternating genotype positions use 8,020 bytes
versus 1,009 text bytes. One 1,000-position zero run uses 28 bytes. DNA with isolated
N can likewise lose because each N run has overhead.

[DNA benchmark](2026-12-04/dna-access.txt): for the stored five-million-letter
no-N value, 200 calls take 0.164 ms for length, 0.330 ms for a ten-letter slice,
and 1,314.647 ms for length(text output). The plans expose the TOAST buffer reads;
this validates the required selective-access benefit for this case. Substring
cost still depends on N-run metadata and slice size; it is not universally constant.

## Full-project result: BLOCKED (expected gate failure)

[Gate output](2026-12-04/full-readiness.txt) exits nonzero because both aggregates
are absent. The genotype GIN opclass is also absent from the source/catalog.
Luqman's branch has not arrived, and Harry's published work is only Stage 0.
No Q2/Q3 or GIN/Q1 result is claimed. No merge into main was performed.

Use [the integration handoff](../docs/integration.md) to continue. Rerun the full
pipeline with real aggregates and GIN, confirm course-image compatibility and
complete team explain-back/presentation checks before merging main.
