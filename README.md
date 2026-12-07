# pg-popgen

INFO-H417 population genomics extension for PostgreSQL 16.
Team: Yanis, Mouaaz, Luqman and Harry.

Provides `genomic_region`, `dna`, compressed `genotype`, reference and distance
aggregates, and a GIN index for genotype pattern matching.

## Contents

- `src/`, `include/`: C implementation and shared interfaces.
- `sql/`: SQL type, function, aggregate and operator registration.
- `Makefile`, `popgen.control`: extension build and installation.
- `tests/`: regression tests, integration checks and independent oracles.
- `scripts/`: data preparation, Q1–Q5 and test runners.
- `results/tests-and-queries.sql`: runnable tests and all five queries, with
  short recorded answers and plan summaries. Timings vary by machine.

The course dataset is supplied separately. The technical presentation is a
separate submission deliverable and is not included in this source package.

## Get the latest submission

For an existing clone, save any local work first, then run:

```sh
git fetch origin
git switch submission
git pull --ff-only origin submission
```

For a new clone:

```sh
git clone --branch submission https://github.com/syedmouaazfarrukh/pg-popgen.git
cd pg-popgen
```

For the complete Docker run with saved results, use **Run everything and save
the answers** below. The manual build and run commands are alternatives.

## Build without Docker

Use PostgreSQL 16 with its matching server development headers, PGXS, a C
compiler and GNU Make on Linux (or WSL on Windows). The server must be running.
Run from this directory; use a PostgreSQL role allowed to create databases and
install this C extension. Set `PGUSER`, `PGHOST` and `PGPORT` if needed.

```sh
make PG_CONFIG=/path/to/postgresql16/bin/pg_config
sudo make install PG_CONFIG=/path/to/postgresql16/bin/pg_config
make installcheck PG_CONFIG=/path/to/postgresql16/bin/pg_config
```

Replace the example path with your PostgreSQL 16 `pg_config` path. If it is
already on PATH, omit `PG_CONFIG=...`. `installcheck` recreates the disposable
`contrib_regression` database; do not use that name for your own data.

## Run the course analysis

Extract the supplied dataset so its directory contains `schema.sql`, `load.sql`,
`tables.sql`, `species.csv`, `individual.csv` and `raw_seq.tsv`. After installing
the extension, run:

```sh
sh scripts/run_course.sh /absolute/path/to/genomics-dataset popgen_submission
```

This creates a **new** database, loads the dataset, builds DNA, references and
genotypes, then runs the tests and Q1–Q5. It stops on unexpected errors and
refuses to reuse an existing database. Expected pipeline sizes are 3,240 DNA
rows, 9 references and 1,620 genotypes. SQL files use psql commands, so run them
through `psql`, not a browser query editor.

Q1 finds carriers and compares indexed/unindexed execution; Q2 finds closest
wolves; Q3 compares serial/parallel reference aggregation; Q4 ranks missing-data
shares; Q5 measures compression. To rerun an individual question:

```sh
psql -X -v ON_ERROR_STOP=1 -d popgen_submission -f scripts/q4_missing_data.sql
```

## Optional Docker setup

Docker Engine with Compose or Docker Desktop can provide PostgreSQL and build
tools. Extract the dataset into `data/local/genomics-dataset`, then run:

```sh
docker compose -p pg-popgen-submission up -d --build --wait
docker compose -p pg-popgen-submission exec -T db sh /work/scripts/test_components.sh
docker compose -p pg-popgen-submission exec -T db sh /work/scripts/run_course.sh /work/data/local/genomics-dataset popgen_submission
```

The test runner builds and installs in the container, runs seven regression
suites, and checks indexed matching, aggregate results and parallel execution.
This optional development image is PostgreSQL 16.16. It is not the course image.
Stop it after use with `docker compose -p pg-popgen-submission stop`.

## Run everything and save the answers

Use Bash (macOS, Linux or WSL), a running Docker Engine with Compose, and
Python 3 on your computer. Extract the dataset into
`data/local/genomics-dataset` and run from this directory:

```sh
bash run-and-save.sh
```

Each run creates a new database and a new `output/<timestamp>_<pid>/` folder.
It builds and tests the extension, runs the course analysis, then runs the
instructor's checks. Open **`06-final-answers.txt`** for the Q1–Q5 answers,
short explanations and that run's timings. The complete output stays in
`04-execution-logs.txt`; the 22 instructor checks are in `05-instructor-check.txt`.
If a step fails, the runner stops and keeps its logs without a final report.

| File | What it contains |
| --- | --- |
| `01-startup.txt` | Container build and startup |
| `02-environment.txt` | PostgreSQL version |
| `03-build-and-tests.txt` | Extension build, regression and integration checks |
| `04-execution-logs.txt` | Data loading, tests, Q1–Q5 results and query plans |
| `05-instructor-check.txt` | The instructor's 22 checks |
| `06-final-answers.txt` | Readable answers and timings from this run |
| `status.txt` | Database name and final exit code |

A successful run ends with `Finished successfully`, `Exit code: 0` in
`status.txt`, all seven regression suites passing, and 22 instructor PASS lines.
With the supplied course dataset, Q1 returns 12, 34, 77, 121, 182, 255;
Q2 returns 7, 26, 55; Q4 returns 40, 44, 42, 41, 43. Q3 must produce identical
references with and without parallel execution. Timings and worker counts can
vary. Keep the output folder if you need to share a failure or compare results.

This wrapper uses Compose project `pg-popgen-submission`. Set
`POPGEN_COMPOSE_PROJECT` to use another project. It recreates the instructor's
scratch database `dna_check`; do not run two copies against the same container
at the same time. Stop the container after use with
`docker compose -p pg-popgen-submission stop`.

To regenerate just the report from an existing successful run:

```sh
python3 scripts/summarize_run.py output/<your-run-folder>
```

## Instructor's check

`tests/check.sql` contains the instructor's 22 quick checks, recovered from the
provided PDF with printed line wraps repaired. It needs an installed extension,
not the course dataset. It **drops and recreates only `dna_check`**.

With native PostgreSQL, run from the project directory:

```sh
mkdir -p output
psql -X -d postgres -v ext=popgen -f tests/check.sql 2>&1 | tee output/instructor-check.txt
```

With the Docker setup above:

```sh
mkdir -p output
docker compose -p pg-popgen-submission exec -T -u postgres db \
  psql -X -d postgres -v ext=popgen -f /work/tests/check.sql \
  2>&1 | tee output/instructor-check.txt
```

Use your own Compose project name if different. For the course container mounted
at `/extension`, the SQL path is `/extension/tests/check.sql`.

Expect **22 PASS lines** and no FAIL, MISSING or ERROR:

```sh
grep -c '^PASS' output/instructor-check.txt
grep -E '^(FAIL|MISSING|ERROR)|ERROR:' output/instructor-check.txt
```

The first command should print `22`; the second should print nothing. The script
reports failures as text, so exit code 0 alone does not mean all checks passed.
