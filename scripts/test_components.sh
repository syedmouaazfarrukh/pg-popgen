#!/bin/sh
# Run inside the isolated development container; never against a shared database.
# Works in the provisional image and in the course image (info-h417-course-image).
# PGXS installcheck creates/drops its regression database, so use disposable DBs.
# Build and install need root; the checks run as the postgres OS user (peer auth).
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
if [ "$(id -u)" = 0 ] && command -v runuser >/dev/null 2>&1; then
    chown -R postgres "$build_dir"
    runuser -u postgres -- sh "$build_dir/scripts/test_checks.sh" "$build_dir"
else
    sh "$build_dir/scripts/test_checks.sh" "$build_dir"
fi
printf '%s\n' 'Seven regression suites, full-component gate, GIN/text oracle, component fixtures and aggregate oracle/parallel checks passed. Run course Q1-Q5 separately; see results/course-image-check.md for recorded course-image verification.'
