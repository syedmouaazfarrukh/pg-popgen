# Install and test without Docker

Docker is optional: this is a C extension built with PostgreSQL's PGXS build
system. The instructions below target **PostgreSQL 16** on Linux, macOS, or Linux
inside WSL. They create a separate local development server so the regression
tests cannot replace databases in your usual server.

These are source-reviewed native instructions, not a claim that every OS has
been tested. Recorded integration evidence uses PostgreSQL 16.16 on Linux in the
development container. Harry also supplied final-main PG16.15 course-image logs; see
[course evidence](../results/course-image-check.md). Native host OS execution is
not claimed by either container run.

## 1. Install the server and build tools

You need a C compiler, GNU make, PostgreSQL 16 **server development headers and
PGXS**, and its server/client programs. Having only `psql`, pgAdmin, or libpq is
not enough. Build against the installation that will run the extension; do not
copy a Linux library to macOS or Windows, or between CPU architectures.

**Debian/Ubuntu, including Ubuntu in WSL:** if your configured repositories
provide version 16:

```sh
sudo apt update
sudo apt install build-essential postgresql-16 postgresql-server-dev-16
export POPGEN_PG_CONFIG=/usr/lib/postgresql/16/bin/pg_config
```

If the packages are unavailable, follow the official [PostgreSQL Apt repository
instructions](https://www.postgresql.org/download/linux/ubuntu/) for your actual
distribution. Other Linux distributions use different package names. Installing
the server package may start its default service; the separate instance below
does not require stopping or changing that service.

**macOS:** install Xcode Command Line Tools if needed (`xcode-select --install`),
then install the full server with Homebrew:

```sh
brew install postgresql@16
export POPGEN_PG_CONFIG="$(brew --prefix postgresql@16)/bin/pg_config"
```

This formula is [keg-only](https://formulae.brew.sh/formula/postgresql@16), so
select it explicitly. A different `pg_config` on PATH can select the wrong
version or report a nonexistent PGXS file. We use our own cluster below, so
`brew services start` is unnecessary.

**Windows:** use WSL with the Linux steps above, keeping the checkout in the WSL
Linux filesystem. Run both the PostgreSQL server and the extension build inside
WSL. A Windows GUI client may connect to a suitably configured server, but the
extension runs inside the server, not the GUI. A WSL-built `.so` cannot load into
Windows-native PostgreSQL. This repository has no tested native Windows/MSVC
build recipe; see [PostgreSQL's Windows build documentation](https://www.postgresql.org/docs/16/install-windows.html)
for that separate toolchain. The private socket setup below is intended for WSL
terminal access, not Windows GUI access.

## 2. Verify the selected installation and build

Use a regular OS account, not root. Open a terminal in the repository root and
keep using that terminal for the following commands. Stop at any error.

```sh
set -e
test "$(id -u)" -ne 0
"$POPGEN_PG_CONFIG" --version
test -f "$("$POPGEN_PG_CONFIG" --pgxs)"
test -f "$("$POPGEN_PG_CONFIG" --includedir-server)/postgres.h"
export POPGEN_BIN="$("$POPGEN_PG_CONFIG" --bindir)"
export PATH="$POPGEN_BIN:$PATH"
postgres --version
make --version
make PG_CONFIG="$POPGEN_PG_CONFIG" clean
make PG_CONFIG="$POPGEN_PG_CONFIG" -j2
```

Both PostgreSQL version outputs must say **16.x**, and make must be GNU make.
If either file check fails, install the matching server development package;
do not continue using a client-only installation. Cleaning removes old compiled
objects from another platform; the repository's `results/` evidence is preserved.

Install the generated library, control file and SQL into that PostgreSQL
installation. Choose the command for its directory permissions:

```sh
# Linux system-owned installation:
sudo make PG_CONFIG="$POPGEN_PG_CONFIG" install
```

```sh
# Homebrew or another installation owned by your account:
make PG_CONFIG="$POPGEN_PG_CONFIG" install
```

Do not run the whole build or tests with sudo. `make install` writes server-side
files; it does not start PostgreSQL or enable the extension in a database.
Explicit `PG_CONFIG` selection is supported by [PGXS](https://www.postgresql.org/docs/16/extend-pgxs.html).

## 3. Start an isolated development server

These commands create a **new** cluster under your home directory. The guard
refuses to overwrite an existing one. The socket directory is private to your
OS account; TCP listening is disabled. Local trust authentication is used only
within that private socket directory. Do not copy these settings to a shared
server.

```sh
export POPGEN_NATIVE="$HOME/.pg-popgen-native"
export POPGEN_DATA="$POPGEN_NATIVE/data"
test ! -e "$POPGEN_NATIVE"
mkdir -m 700 "$POPGEN_NATIVE"
mkdir -m 700 "$POPGEN_NATIVE/socket"
initdb -D "$POPGEN_DATA" -A trust --no-locale -E UTF8
pg_ctl -D "$POPGEN_DATA" -l "$POPGEN_NATIVE/server.log" \
  -o "-h '' -k $POPGEN_NATIVE/socket -p 55417" -w start
export PGHOST="$POPGEN_NATIVE/socket"
export PGPORT=55417
export PGUSER="$(id -un)"
export PGDATABASE=postgres
psql -X -v ON_ERROR_STOP=1 -c 'SELECT version(), current_user;'
```

`initdb` creates a superuser role matching your OS username, which is why this
does not assume a `postgres` role or Linux peer authentication. This local role
can install the extension and create the disposable regression database. If you
use an existing server instead, arrange the correct role/authentication and
installation permissions yourself; do not run the tests on a shared server.

## 4. Run seven regression suites and integration checks

From the repository root, with the connection variables above still set:

```sh
make PG_CONFIG="$POPGEN_PG_CONFIG" installcheck
```

**This recreates `contrib_regression`.** Never keep personal data or open sessions
there. Pass means all seven suites pass: regions, DNA, DNA TOAST, genotype,
genotype construction, aggregates and GIN. Expected SQL errors in the fixtures
are intentional. A failed suite is a failure; inspect `tests/regression.diffs`
instead of accepting changed expected output automatically.

The regression run installs `popgen` in that disposable database. Run these
additional checks as separate psql sessions:

```sh
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/require_full_extension.sql
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/gin.sql
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/components.sql
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/aggregates.sql
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/team_smoke.sql
```

Expect 3,882 GIN pattern checks, aggregate-oracle success and the final team-smoke
PASS. In the aggregate plan, verify **Workers Launched greater than zero**, plus
Partial and Finalize nodes. Equal answers alone do not prove parallel execution;
worker availability/settings can prevent it. The smoke plan should use
`team_gin_idx` in a Bitmap Index Scan.

Do **not** run `scripts/test_components.sh`, `scripts/test_checks.sh`, or
`tests/integration/reject_pairs.sh` directly on this native setup: those wrappers
assume container paths, credentials or sockets. The manual sequence above does
not include the wrapper's five malformed-input-pair rejection scenarios, so it
is not identical to the complete container runner. Use the documented container
runner for that exact recorded test bundle until a native wrapper is provided.

## 5. Practice and load the course data

Keep practice separate from regression tests:

```sh
createdb popgen_practice_native
psql -X -d popgen_practice_native -v ON_ERROR_STOP=1 -c 'CREATE EXTENSION popgen;'
psql -X -d popgen_practice_native -v ON_ERROR_STOP=1 \
  -c "SELECT * FROM counts('2:101-110 00100001?0'::genotype);"
```

Expected counts: **7, 2, 0, 1**. A psql terminal works without any browser editor.
The repository's optional pgweb Compose setup connects to the Docker server;
starting this native server does not redirect that editor. Commands such as
`\ir`, `\echo` and `\set` are psql commands, not SQL for a GUI query window.

For course data, obtain the private archive and extract it under
`data/local/genomics-dataset`. Use a new dedicated database: the supplied loader
and derived-table scripts replace their tables. From the repository root:

```sh
createdb popgen_course_native
(
  cd data/local/genomics-dataset
  psql -X -d popgen_course_native -v ON_ERROR_STOP=1 \
    -f schema.sql -f load.sql -c 'CREATE EXTENSION popgen;' -f tables.sql
)
psql -X -d popgen_course_native -v ON_ERROR_STOP=1 \
  -f scripts/10_build_sequences.sql \
  -f scripts/20_build_references.sql \
  -f scripts/30_build_genotypes.sql
psql -X -d popgen_course_native -v ON_ERROR_STOP=1 \
  -f scripts/q1_carriers.sql -f scripts/q2_closest_wolves.sql \
  -f scripts/q3_parallel_reference.sql -f scripts/q4_missing_data.sql \
  -f scripts/q5_compression.sql
```

Expect 3,240 DNA rows, 9 references and 1,620 genotypes. Compare query results and
plans with the [team test guide](team/final-test-guide.md), not exact timings.
See [pipeline notes](../scripts/README.md) for dataset prerequisites and
[integration evidence](../results/integration-2026-12-06.md) for the recorded run.

## 6. Stop and resume safely

Stop only this native development instance; its data remains on disk:

```sh
pg_ctl -D "$POPGEN_DATA" -m fast -w stop
```

To resume in a new terminal, restore `POPGEN_PG_CONFIG`, `POPGEN_BIN`, PATH,
`POPGEN_NATIVE`, `POPGEN_DATA` and the four `PG*` connection variables above, then
repeat only the `pg_ctl ... start` command. Do not rerun `initdb` or delete the
data directory. For C changes, stop this instance, rebuild/install with the same
explicit `PG_CONFIG`, restart and rerun checks. SQL declaration changes also
require fresh extension catalogs; rebuilding the library does not update an
extension already installed in your practice database.

## 🔌 Connections needed

| Needed | Why | What it enables |
|---|---|---|
| Native PostgreSQL 16 server, headers and PGXS | Prerequisite, not a stub; native OS testing is not yet recorded | Build, installation and the checks above |
| Private course archive | Not redistributed in Git | Real-data pipeline and Q1–Q5 |
| Team presentation and submission review | Separate from native development | Final package approval |
