# Submission candidate

The handout requires source/build files, one SQL file containing tests, Q1–Q5,
results and commented plans, and a technical presentation. This candidate
assembles the first two. **The presentation is still only an outline and must be
completed before uploading the final ZIP.** No UV upload has been made.

## Rebuild

From the repository root, with Python 3 available:

```sh
python3 scripts/prepare_submission.py
```

Outputs:

- `submission/tests-and-queries.sql`: generated, self-contained psql script with
  assertion tests, the long-DNA access benchmark, Q1–Q5, explanations, and recorded
  result/plan comments. Expected-error regression fixtures remain in `tests/` and
  are verified by `make installcheck` rather than silently accepting errors here.
- `output/submission/pg-popgen-source-candidate.zip`: source, headers, Makefile,
  control file, generated `sql/popgen--1.0.sql`, tests, evidence, docs and any
  Git-tracked presentation files, plus `SUBMISSION-MANIFEST.json` with SHA256 hashes.

Only tracked/staged files are packaged (plus generated SQL). Stage new intended
files before rebuilding; ignored course data, credentials, QA backups, Git
metadata and compiled platform-specific binaries are not packaged. The ZIP is
ignored by Git and reproducible from the checkout. Add the final deck to Git,
rerun this command, extract the candidate into a clean directory, and repeat
build/test before submission.

## Run the assembled SQL

First follow [pipeline instructions](../scripts/README.md) to create and populate
a **new dedicated course database**. Then, inside the development container:

```sh
docker compose -p pg-popgen-integration exec -T db \
  psql -X -U postgres -d YOUR_DISPOSABLE_COURSE_DB -v ON_ERROR_STOP=1 \
  -f /work/submission/tests-and-queries.sql
```

Or use native psql with the connection settings in [native installation](../docs/native-install.md):

```sh
psql -X -d YOUR_DISPOSABLE_COURSE_DB -v ON_ERROR_STOP=1 \
  -f submission/tests-and-queries.sql
```

The script rebuilds its named Q1 GIN index and creates/drops `bench_dna`; never
use a shared database containing work you need to preserve. It does not import
the private course dataset. Unlike the browser-only Q4 query, this uses psql
backslash commands and must run through psql.

## Before the team submits

1. Review [the final requirements checklist](../results/final-readiness-2026-12-06.md).
2. Complete the technical presentation with code examples and actual plans.
3. Everyone runs [the team smoke/teach-back](../docs/team/final-test-guide.md).
4. Check the UV deadline and final ZIP contents; Mo decides when to submit.

The preserved `TESTING CHANGE` error-message suffix is a learning exercise and
has matching regression expectations. It does not alter genotype semantics.
