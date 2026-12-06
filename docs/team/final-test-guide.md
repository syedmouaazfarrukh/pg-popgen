# Team test guide — 6 December 2026

The integrated implementation is ready for team testing on main. This is not a
claim that the technical presentation or final submission is finished. Harry
has supplied raw final-main course-image logs; the source-package candidate is
reproducible through submission/README.md. Mo explicitly authorised the main integration; his learning comments
and practice error-message edit are preserved.

## 1. Get main without losing your own work

Check `git status` first. Save/commit your own changes on your own branch before
switching. Do not discard files or force-reset. In a clean checkout:

```sh
git fetch origin
git switch main
git pull --ff-only origin main
```

Keep your development branch for further edits. Harry's original GIN branch is
preserved. New work should be tested before another main merge.

## 2. Build and run the complete automated checks

Start Docker Desktop. In the repository folder:

```sh
docker compose -p pg-popgen-integration up -d --wait
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
```

For an existing running setup, the script rebuilds current source; a Docker image
rebuild is not required for C edits. The runner creates/recreates its disposable
`contrib_regression` database, so do not store personal data or keep sessions there.
Stopping the db container preserves data; removing/recreating it does not, because
this development setup has no persistent database volume.

**Pass:** all seven suites pass, followed by the full-component gate, 3,882
GIN comparisons against text/scan results, input-pair rejection checks, aggregate
oracles and actual parallel workers. The last line starts `Seven regression
suites, full-component gate...`. Expected SQL errors in regression fixtures are
intentional. A failed suite or a nonzero script exit is a failure; read/share the
printed differences. Do not accept every generated result as the new expectation.

## 3. Run the five-minute team check

After step 2:

```sh
docker compose -p pg-popgen-integration exec -T db psql -X -U postgres -d contrib_regression -v ON_ERROR_STOP=1 -f /work/tests/integration/team_smoke.sql
```

**Pass:** final `PASS: all four team components work together`, and a Bitmap Index
Scan using `team_gin_idx` in the printed plan. Its temporary table is rolled back.

## 4. Each person explains one result

| Person | Show and explain |
|---|---|
| YANIS | DNA `2:101-106 ACGTNA`, slice `2:102-104` gives `CGT`. Explain inclusive coordinates, two-bit letters and N handling. Run `tests/bench_dna.sql` in a disposable database; header/small slice should be faster than full text expansion. |
| Mouaaz | Constructor `AGN`, `GGG`, reference `AAA` gives `12?`; counts of `00100001?0` are 7,2,0,1. Explain runs, unknown-copy precedence, weighted Q4 and why a stored ? cannot satisfy a required zero. Your learning comments are intact. |
| Luqman | Reference of A,G,A is A; distance between 001 and 011 is 1/6. Explain ties, ignored N, transition/combine/final, and serialize/deserialize. In full-test output identify launched workers and equal serial/parallel results. |
| Harry | Variant query returns row 1; zero-at-position-3 query returns only row 2. Explain bigint keys, ALL search for zero/wildcard-only patterns and exact recheck. Identify Bitmap Index Scan and Recheck Cond in Q1. |

## 5. Reproduce Q1–Q5 on course data

Obtain the private course archive separately; it is not committed. Follow
[scripts/README.md](../../scripts/README.md) to create a new dedicated database,
load it and run the three pipeline scripts. Expect 3,240 DNA rows, 9 references
and 1,620 genotypes. Never run the dataset loader on a database containing work
you want to retain: the course schema/derived-table scripts replace their tables.

For each script below, use this command, replacing `DB_NAME` and `SCRIPT`:

```sh
docker compose -p pg-popgen-integration exec -T db psql -X -U postgres -d DB_NAME -v ON_ERROR_STOP=1 -f /work/scripts/SCRIPT
```

| Script | Expected result on the supplied data |
|---|---|
| `q1_carriers.sql` | IDs 12,34,77,121,182,255 with and without GIN. Empty differences; indexed plan and measured improvement. This script rebuilds its named GIN index in the disposable course database. |
| `q2_closest_wolves.sql` | Closest to wolf 1: IDs 7,26,55, all group 1. |
| `q3_parallel_reference.sql` | 9 equal reference rows; inspect actual Workers Launched greater than zero. |
| `q4_missing_data.sql` | IDs 40,44,42,41,43; all wolves in group 1. Explain an observation, not a causal claim. |
| `q5_compression.sql` | DNA/genotype sizes by species; alternating genotype example loses compression. |

Timings vary; do not require the exact milliseconds from the report.
[Fresh integration evidence](../../results/integration-2026-12-06.md).
Mo's local `popgen_course_20261206` contains the validated data. Everyone else
must create/load their own database. Mo’s browser editor now connects to `popgen_course_20261206` using a local
Compose override; the default configuration still uses `popgen_practice`; see [query interface](query-interface.md).

## Remaining responsibilities

- **Harry:** course-image check completed for main `af7d3d3`, with raw PG16.15
  logs included. Recheck if executable code changes. Mo's latest C changes are
  comments/formatting only. The image artifact remains external.
- **Everyone:** complete the teach-back above and prepare the final presentation.
- **Harry (packaging) + everyone (review):** review the reproducible [source-package candidate](../../submission/README.md),
  including installation SQL and assembled tests/Q1–Q5/results/plans. Add the
  completed technical presentation before final submission.
- **Luqman:** the previously logged extreme-size overflow, cancellation and
  serialized-state validation hardening remain optional for the tested course
  workload; review [the detailed note](../reviews/2026-12-05-luqman-integration.md).
- **Mouaaz:** decide when the team is ready to submit. No coding blocker was found
  in your component. Your `TESTING CHANGE` error wording was preserved; decide
  whether to remove that exercise suffix before the final presentation/package.

No teammate messages were sent automatically. Share this guide and the evidence.

## Final Harry follow-up

Merged `harry/course-final-check` (`a84fd5c`): raw logs demonstrate that main
`af7d3d3` builds and passes the full runner and Q1–Q5 on course PostgreSQL 16.15.
[Course report](../../results/course-image-check.md). This is reviewed teammate
execution evidence, not a claim that Mo downloaded or ran that image locally.

For PostgreSQL without Docker Desktop, use [native installation](../native-install.md).
