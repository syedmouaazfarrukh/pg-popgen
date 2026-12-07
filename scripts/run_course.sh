#!/bin/sh
# Load a fresh course database and run the tests and all five questions.
set -eu
if [ "$#" -ne 2 ]; then
    echo "Usage: sh scripts/run_course.sh DATASET_DIRECTORY NEW_DATABASE_NAME" >&2
    exit 1
fi
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
dataset_dir=$(CDPATH= cd -- "$1" && pwd)
database_name=$2
for file in schema.sql load.sql tables.sql species.csv individual.csv raw_seq.tsv; do
    test -f "$dataset_dir/$file" || { echo "Missing dataset file: $file" >&2; exit 1; }
done
# The optional Docker image runs this script as root and uses the postgres role.
if [ "$(id -u)" = 0 ] && [ -z "${PGUSER:-}" ]; then
    export PGUSER=postgres
fi
createdb -- "$database_name"
cd "$dataset_dir"
psql -X -v ON_ERROR_STOP=1 -d "$database_name" \
    -f schema.sql -f load.sql -c 'CREATE EXTENSION popgen' -f tables.sql \
    -f "$project_dir/scripts/10_build_sequences.sql" \
    -f "$project_dir/scripts/20_build_references.sql" \
    -f "$project_dir/scripts/30_build_genotypes.sql" \
    -f "$project_dir/results/tests-and-queries.sql"
