#!/bin/sh
# Run inside the isolated development container; never against a shared database.
# PGXS installcheck creates/drops its regression database, so use disposable DBs.
set -eu
cd /work
build_dir=$(mktemp -d /tmp/popgen-build.XXXXXX)
trap 'rm -rf "$build_dir"' EXIT
cp -R Makefile popgen.control src include sql tests scripts "$build_dir/"
cd "$build_dir"
# Avoid consuming host macOS build artifacts copied alongside sources.
make clean
make -j2
make install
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
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/aggregates.sql > "$build_dir/parallel.log" 2>&1 || {
    cat "$build_dir/parallel.log"
    exit 1
}
cat "$build_dir/parallel.log"
grep -Eq 'Workers Launched: [1-9][0-9]*' "$build_dir/parallel.log"
grep -q 'Partial' "$build_dir/parallel.log"
grep -q 'Finalize' "$build_dir/parallel.log"
printf '%s\n' 'Seven regression suites, full-component gate, GIN/text oracle, component fixtures and aggregate oracle/parallel checks passed. Run course Q1-Q5 separately; course-image validation remains.'
