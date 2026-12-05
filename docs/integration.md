# Integration branch and next handoff

`integrate` combines Harry's build history, YANIS's region/DNA history,
Mouaaz's genotype work and Luqman's reference/distance aggregates (5 December).
Six suites, aggregate oracles/parallel execution and the real course pipeline
pass in provisional PostgreSQL 16.16. [Current evidence](../results/integration-2026-12-05.md).
**Harry can start GIN now:** [handoff](team/harry-gin-handoff.md).
[Simple Luqman review](reviews/2026-12-05-luqman-integration.md).
Keep main unchanged until GIN/Q1, full checks and course reproduction are ready.

## Run the available checks

Use this only for the isolated development database. No host port is published.

```sh
git switch integrate
git pull --ff-only origin integrate
docker compose -p pg-popgen-integration up -d --build --wait
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
```

This copies sources to a fresh container-local build folder, builds/installs,
recreates the disposable PGXS regression database and runs six suites, the
small pipeline, Harry's smoke function, Q4/Q5 and five rejection scenarios.
It also runs independent aggregate oracles and checks actual partial/final parallel
execution with launched workers. All owner histories and evidence are preserved.

The separate full-component gate currently **must fail for missing GIN**:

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

## When Harry’s GIN work arrives

1. Fetch the actual teammate branch names and inspect their diffs against the
   reviewed snapshots. Merge them into `integrate`, not main. Preserve each
   owner's work; resolve shared-file changes deliberately.
2. Add aggregate and GIN objects, ordered SQL fragments and regression names to
   Makefile. One module magic block, one generated SQL installation script.
3. Luqman already consumes `dna.h` and `genotype.h`; Harry should consume the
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

## Historical oracle-seeded evidence

The provisional course run used `tests/oracles/course_reference.py` to derive
references from raw text. `check_course_genotypes.py` then checked every stored
result independently. This is useful validation of the available code, but it
is not an implementation of reference(dna), a parallel test or a complete course
pipeline. That historical evidence retains its label. The [5 December rerun](../results/integration-2026-12-05.md) now uses the real aggregate and independently checks its output.

Mouaaz's walkthrough and practice questions: [genotype component](components/genotype.md).
Branch evaluation and fixes: [review](reviews/2026-12-04-team-integration.md).

## Connections needed

| Missing | Needed from | Checks enabled |
|---|---|---|
| GIN implementation and Q1 | Harry's next commit(s) | Index equality, wildcard/zero cases, measured Q1 benefit |
| Supplied course image/instructions | Teaching team or teammate with access | Course-environment build/reproduction |
