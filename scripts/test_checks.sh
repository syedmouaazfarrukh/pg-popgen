#!/bin/sh
# Second half of test_components.sh. Runs inside the scratch build directory
# (first argument), as the postgres OS user: the course image only accepts the
# postgres database role over the local socket for that OS user.
set -eu
cd "$1"
export PGHOST=/var/run/postgresql PGUSER=postgres PGDATABASE=popgen_test
if ! make installcheck; then
    # Print the useful failure before the EXIT trap removes the scratch build.
    cat tests/regression.diffs
    exit 1
fi
# Require every submitted component and independently validate indexed matching.
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/require_full_extension.sql
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/gin.sql
# installcheck just recreated this database and installed the current extension.
# Do not reuse stale extension catalogs from earlier versions in popgen_test.
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/components.sql
sh tests/integration/reject_pairs.sh
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/aggregates.sql > "$1/parallel.log" 2>&1 || {
    cat "$1/parallel.log"
    exit 1
}
cat "$1/parallel.log"
grep -Eq 'Workers Launched: [1-9][0-9]*' "$1/parallel.log"
grep -q 'Partial' "$1/parallel.log"
grep -q 'Finalize' "$1/parallel.log"
