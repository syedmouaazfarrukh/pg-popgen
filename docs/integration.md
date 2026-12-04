# Integration branch and next handoff

`integrate` combines Harry's build history, YANIS's region/DNA history and
`mouaaz/genotype`. Component integration is working. Full project readiness is
blocked by Luqman's aggregates and Harry's GIN/Q1, plus course-image verification.
Keep main unchanged until the full checks below pass.

## Run the available checks

Use this only for the isolated development database. No host port is published.

```sh
git switch integrate
git pull --ff-only origin integrate
docker compose -p pg-popgen-integration up -d --build --wait
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
```

This copies sources to a fresh container-local build folder, builds/installs,
recreates the disposable PGXS regression database and runs five suites, the
small pipeline, Harry's smoke function, Q4/Q5 and five rejection scenarios.
It preserves both original branch histories and repository evidence files.

The separate full-component gate currently **must fail**, with an explanation:

```sh
docker compose -p pg-popgen-integration exec -T db \
  psql -X -U postgres -d contrib_regression -v ON_ERROR_STOP=1 \
  -f /work/tests/integration/require_full_extension.sql
```

This checks presence of both real aggregates and a GIN opclass supporting the
actual genotype @> operator. Presence is only a prerequisite; it does not certify
correctness, speed or parallel execution. Do not remove the gate to turn a
partial pass into full success.

Stop only this project's services when finished:

```sh
docker compose -p pg-popgen-integration stop
```

## When the missing work arrives

1. Fetch the actual teammate branch names and inspect their diffs against the
   reviewed snapshots. Merge them into `integrate`, not main. Preserve each
   owner's work; resolve shared-file changes deliberately.
2. Add aggregate and GIN objects, ordered SQL fragments and regression names to
   Makefile. One module magic block, one generated SQL installation script.
3. Luqman should consume `dna.h` and `genotype.h`; Harry should consume the
   genotype run API and preserve the operator's exact match semantics. Agree
   helper changes with consumers before editing signatures/layouts.
4. Rerun the component suite and new owner suites, including partial-state
   merging/serialization, all-unknown distance and every GIN pattern category.
5. Load the original course data in a clean database. Build 3,240 DNA rows,
   **real aggregate** references (9 rows), and 1,620 genotypes. Compare them with
   the independent oracles as a separate validation step.
6. Run Q1-Q5 with actual result extracts and commented plans. Q1 needs equal
   scan/index results and measured benefit. Q3 needs actual worker execution and
   equal serial/parallel results. Q2 must exclude wolf 1 and handle ties/NULLs.
7. Repeat from a clean clone in the supplied course image. Record exact commit,
   versions, commands, results, limitations and presentation evidence.
8. The team explains the modules and practices a change. Merge integrate into
   main only after those checks pass. No milestone tag without Mo's approval.

For final submission, also assemble the requested SQL tests/Q1-Q5/results/plans
file, include the generated popgen--1.0.sql alongside its source fragments, and
verify the source ZIP builds in the course image. See the
[course audit](team/course-alignment.md) for exact lab references and remaining
API clarifications. The labs identify info-h417-course-image:latest and a PG16
restart helper; they do not supply the image artifact in the available folder.

## Q4/Q5 evidence before Luqman arrives

The provisional course run used `tests/oracles/course_reference.py` to derive
references from raw text. `check_course_genotypes.py` then checked every stored
result independently. This is useful validation of the available code, but it
is not an implementation of reference(dna), a parallel test or a complete course
pipeline. Keep that label in any presentation until the real rerun replaces it.

Mouaaz's walkthrough and practice questions: [genotype component](components/genotype.md).
Branch evaluation and fixes: [review](reviews/2026-12-04-team-integration.md).

## Connections needed

| Missing | Needed from | Checks enabled |
|---|---|---|
| Real reference/distance aggregates | Luqman's branch | Full pipeline, Q2, Q3, parallel/serialization tests |
| GIN implementation and Q1 | Harry's next commit(s) | Index equality, wildcard/zero cases, measured Q1 benefit |
| Supplied course image/instructions | Teaching team or teammate with access | Course-environment build/reproduction |
