# Run queries and tests locally

Open <http://127.0.0.1:18081>. The default configuration connects to `popgen_practice`,
with the `popgen` extension already installed. No login is needed on this local
editor. Open its Query tab, paste one SQL statement and click Run Query.

Start with:

```sql
SELECT * FROM counts('2:101-110 00100001?0'::genotype);
```

Expected: `n0=7`, `n1=2`, `n2=0`, `n_unknown=1`.
More examples: [query-playground.sql](query-playground.sql). Run one statement
at a time. The existing `mouaaz-practice.sql` and regression SQL files contain
psql commands such as `\echo`; use Terminal for those files.

## Mo's current course-data connection

For Q4 and other course queries the running editor is connected to
`popgen_course_20261206`. Verify with `SELECT current_database();`.
The local override is ignored by Git and contains no changes to database data:

```sh
docker compose -p pg-popgen-query -f compose.query.yaml -f .qa/query-course.override.yaml up -d query
```

This command applies only to Mo's existing local setup. Other teammates create
and load their own course database first, then set the database name in their
local editor configuration. Running only the base compose file switches back to
practice. Run complete SQL statements in the editor; backslash commands such as
`\set` belong to psql. A temporary view is scoped to a connection; use a `WITH`
query when running independent browser statements.

## Automated tests

In Terminal, from the `pg-popgen` repository folder:

```sh
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
```

This compiles and installs the working source, runs seven regression suites, and
then runs the integration checks. Look for all seven suites passing and a successful
exit from the final checks. It recreates the disposable `contrib_regression`
database; keep practice work in `popgen_practice`.

Run the smaller teaching lab with:

```sh
docker compose -p pg-popgen-integration exec -T db psql -X -U postgres -d popgen_practice -f /work/docs/team/mouaaz-practice.sql
```

After rebuilding C code, restart the query container to use a fresh database
connection. Changes to SQL declarations also need to be applied to the practice
database; rebuilding alone does not update an already installed extension's SQL.

## Reopen or stop

The database and editor are running now. To reopen after stopping them:

```sh
docker compose -p pg-popgen-integration start db
docker compose -p pg-popgen-query -f compose.query.yaml up -d
```

To stop only this project's services:

```sh
docker compose -p pg-popgen-query -f compose.query.yaml stop
docker compose -p pg-popgen-integration stop db
```

The editor uses only localhost port 18081. The existing integration database
stores data in its container, without a persistent volume: stopping preserves it,
but removing/recreating that container loses practice data. This setup uses our
provisional PostgreSQL 16.16 image, not the unverified course image.

Editor: [pgweb official repository](https://github.com/sosedoff/pgweb).
