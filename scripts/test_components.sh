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
make installcheck
# installcheck just recreated this database and installed the current extension.
# Do not reuse stale extension catalogs from earlier versions in popgen_test.
psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f tests/integration/components.sql
sh tests/integration/reject_pairs.sh
printf '%s\n' 'Component checks passed. This does not certify aggregates, GIN or Q1-Q3.'
