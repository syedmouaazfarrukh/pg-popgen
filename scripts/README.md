# Run the integrated pipeline

Use a dedicated database with the extension installed. Obtain the course archive
separately and extract it under data/local/genomics-dataset (ignored by Git).
In the Docker setup the repository is mounted at /work. Replace DB_NAME below
with your own disposable course database; no shared database should be replaced.

From the extracted dataset directory, load schema.sql and load.sql, enable
`CREATE EXTENSION popgen`, then run tables.sql. Example inside our container:

```sh
docker compose -p pg-popgen-integration exec -T db createdb -U postgres DB_NAME
docker compose -p pg-popgen-integration exec -T -w /work/data/local/genomics-dataset db \
  psql -X -U postgres -d DB_NAME -v ON_ERROR_STOP=1 \
  -f schema.sql -f load.sql -c 'CREATE EXTENSION popgen' -f tables.sql
```

Run build scripts in dependency order (they replace only their derived tables):

```sh
docker compose -p pg-popgen-integration exec -T db \
  psql -X -U postgres -d DB_NAME -v ON_ERROR_STOP=1 \
  -f /work/scripts/10_build_sequences.sql \
  -f /work/scripts/20_build_references.sql \
  -f /work/scripts/30_build_genotypes.sql
```

Expect 3240 DNA rows, 9 real aggregate references and 1620 genotypes.
Run `q1_carriers.sql`, `q2_closest_wolves.sql`, `q3_parallel_reference.sql`, `q4_missing_data.sql`
and `q5_compression.sql` with the same connection arguments. Each prints results
and plans. Q3 materializes temporary serial/parallel results and checks equality;
inspect actual launched workers in its plan. Q1 creates the GIN index, compares
scan/index answers and fails on mismatches. Use a disposable course database.
See [the team test guide](../docs/team/final-test-guide.md).

Before loading course data, run `test_components.sh` in the isolated container
to build/install and validate the extension. It recreates the disposable
contrib_regression database, not your course database. Don't keep sessions open
to that regression database. Harry’s final-main course-image verification is recorded in
[course evidence](../results/course-image-check.md). For a non-Docker setup use
[native installation](../docs/native-install.md).
