# Team branch review and integration - 4 December 2026

Reviewed published snapshots: YANIS `6be8fe6` (`yanis/dna`), Harry `c1f4d16`
(`harry/build`). Integration code baseline: `4c3b167`. Dates crossed midnight in
Europe/Brussels; the first component/Q4 run is recorded under 2026-12-03.

## YANIS

**Assessment:** region/DNA implementation is usable in the integrated build.
Original regression suites pass; Mouaaz's constructor consumes the actual DNA
iterator. Static review found no confirmed C correctness or memory-safety defect.
This is evidence from the reviewed cases, not a proof of absence of bugs.

| Finding at reviewed commit | Severity | Integration action |
|---|---|---|
| `scripts/q5_compression.sql:71` checks genotype via a nested psql that loses the outer connection arguments | P2: Q5b can silently skip | Replaced with current-session `SELECT ... \gset` / `\if`; added ON_ERROR_STOP |
| `results/dna-access.md:31-32` claims sequence-length-independent substring cost | P3: overclaim | Explain dependence on the N-run table and slice length |
| Q5 has no captured plan and genotype numbers are pending | Submission gap | Captured both real plans and genotype numbers; reference source explicitly labelled as test oracle |
| Existing large TOAST test has no N, while N tests are short | Coverage gap | Added two 100,000-letter stored cases, isolated N and a long N run, checking all packing alignments and boundaries |

Q5's same-session fix is exercised with TEMP fixture tables: an independent
connection cannot see them. Q5b now runs in the same fixture session and on the
course dataset. We did not rewrite YANIS's storage algorithm or push his branch.

## Harry

**Assessment:** Stage 0 smoke build is implemented. GIN/Q1 is **not** present.
His results file accurately describes the limited scope; the team should not
interpret "build done" as "Harry's full assignment done".

- No confirmed defect in `popgen_version()` or its original registration.
- There is no genotype GIN C source/opclass, Q1 query/evidence or index regression
  coverage in the published branch. Those remain Harry's open tasks.
- Merge conflicts were in Makefile, control metadata and the shared module.
  We preserved the version function and one PG_MODULE_MAGIC, moved its SQL to
  `sql/parts/00_module.sql`, and used the ordered build plus regression wiring.
- The generated installation SQL is no longer tracked. It is assembled from all
  fragments, avoiding a stale smoke-only script.
- PGXS clean still preserves top-level `results/`; regress output is in tests/.
- Historical smoke evidence was rerun on the integrated build; it is not used as
  proof of GIN, aggregate or full-query correctness.

## Mouaaz

Implemented run storage, get/substr/counts/matching, direct genotype construction,
public iterator/builder helpers, population script and Q4. Independent code review
found no confirmed arithmetic, alignment, memory-ownership or matching defect.
Runtime evidence is in [genotype validation](../../results/genotype-validation.md).

The constructor's policy for an inconsistent manually supplied reference N is
explicit and tested. Four counts follow the course example. Both are still
teaching-team clarification items; they are not silently presented as confirmed
instructor choices.

## Luqman and the main-merge boundary

No Luqman branch was available during this review; Mo confirmed it was still
pending. `reference(dna)` and `genetic_distance(genotype,genotype)` are absent.
Q2/Q3, parallel-state correctness and the real full data pipeline cannot pass yet.

The course image is unavailable to Mo. Tests used a provisional PostgreSQL 16.16
Debian/aarch64 container, with server and development package pinned together.
This does not certify the instructor's image. Component tests passing therefore
leave `integrate` open; **main has not been merged or pushed**.
