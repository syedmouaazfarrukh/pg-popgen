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
  recorded answers and commented execution plans. Timings vary by machine.

The course dataset is supplied separately. The technical presentation is a
separate submission deliverable and is not included in this source package.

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
