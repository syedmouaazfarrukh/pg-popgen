# pg-popgen

INFO-H417 population genomics extension for PostgreSQL 16.
Names and matricule numbers are in `README.txt`.

## Run with Docker

You need Docker Desktop (or Docker Engine with Compose), Python 3 and Bash.
On Windows, run the commands in WSL. Start Docker before continuing.

1. Extract the submission ZIP and open a terminal in the `pg-popgen` folder.
2. Extract the course dataset into `data/local/genomics-dataset`.
   That folder must contain `schema.sql`, `load.sql`, `tables.sql`,
   `species.csv`, `individual.csv` and `raw_seq.tsv`.
3. Run:

```sh
bash run-and-save.sh
```

This builds the extension, loads the data into a new database, runs the tests,
answers Q1–Q5 and runs the instructor's 22 checks. It uses PostgreSQL 16.16;
the included Docker setup is separate from the course image.

## Read the results

Each run saves its files in a new `output/<timestamp>_<pid>/` folder.
**Start with `06-final-answers.txt`.**

| File | Contents |
| --- | --- |
| `03-build-and-tests.txt` | Build and test results |
| `04-execution-logs.txt` | Full output, query results and execution plans |
| `05-instructor-check.txt` | Instructor's checks |
| `06-final-answers.txt` | Simple Q1–Q5 answers and this run's timings |
| `status.txt` | Database name and exit code |

`01-startup.txt` and `02-environment.txt` record startup and the PostgreSQL version.
A successful run ends with `Finished successfully`, exit code `0`, all seven
regression suites passing and **22 instructor PASS lines**. If a step fails,
the script stops and keeps the logs without creating the final answers file.

The answers are calculated again on each run. With the course dataset:

- Q1: wolves 12, 34, 77, 121, 182 and 255 match the pattern.
- Q2: wolves 7, 26 and 55 are closest to wolf 1.
- Q3: serial and parallel execution produce the same 9 references.
- Q4: animals 40, 44, 42, 41 and 43 have the highest missing-data shares.
- Q5: compare DNA and genotype storage with their text forms.

Timings and parallel worker counts can vary.

To stop the default Docker setup when finished:

```sh
docker compose -p pg-popgen-submission stop
```

The runner prints the correct stop command if you use a different project name
through `POPGEN_COMPOSE_PROJECT`. Run only one copy per container at a time.
The instructor check replaces its scratch database, `dna_check`.

## Project files

`src/` and `include/` contain the C code; `sql/` registers it in PostgreSQL.
`tests/` contains the checks; `scripts/` loads the data and runs the questions.
`results/tests-and-queries.sql` contains the combined tests and Q1–Q5 queries.
Run SQL files with `psql`; they contain commands a browser SQL editor cannot run.
The dataset and technical presentation are separate from this source ZIP.

## Alternative: run without Docker

Use a running PostgreSQL 16 server on Linux or WSL, with matching server
headers, PGXS, a C compiler and GNU Make. Make sure PostgreSQL 16's `pg_config`
is on PATH. Use a database role allowed to create databases and install the
extension; set `PGUSER`, `PGHOST` and `PGPORT` if needed.

From the extracted `pg-popgen` folder:

```sh
make
sudo make install
make installcheck
sh scripts/run_course.sh /absolute/path/to/genomics-dataset popgen_submission
psql -X -d postgres -v ext=popgen -f tests/check.sql
```

Replace the dataset path with your extracted course dataset folder.
`popgen_submission` must be a new database name. `make installcheck` recreates
`contrib_regression`; the instructor check recreates `dna_check`.
Expect 22 PASS lines and no FAIL, MISSING or ERROR from the instructor check;
exit code 0 alone does not confirm its checks passed.

These manual commands show results in the terminal. The automatic output files
and final-answer report are created by the Docker runner above.
