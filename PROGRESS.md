# Progress and decisions

Last updated: 2026-12-04.

## Current status

**Available components integrated on integrate; full-project merge blocked.** YANIS's region/DNA code is included as a dependency. Five regression suites and fresh-clone component integration pass; all 1,620 course genotypes match an independent raw-text oracle. Q4/Q5, DNA benchmark and limits are in [integration evidence](results/integration-2026-12-04.md). The runtime is provisional PostgreSQL 16.16, not the unavailable course image. No course milestone is approved.

Luqman's aggregates have not been pushed. Harry's published branch contains Stage 0 build wiring, not GIN/Q1. These remain blockers to a complete merge into main.

Course-material audit: [teacher-to-code map](docs/team/course-alignment.md).
TP3/complex packaging and C conventions match. Corrected unknown-copy precedence
in the constructor; all 125 singleton combinations are now exercised and all
five component suites pass again. Course image name/PG16 target are found in the
labs, but its artifact is still unavailable. Final assembled submission SQL and
packaging are also required before full completion.

Prepared: team README; three generated images and editable Mermaid diagrams; requirements, architecture, plan, teacher journey and learning guide; 24 exercises and answer guide; component folders; optional future scope. GitHub remote: https://github.com/syedmouaazfarrukh/pg-popgen; main has been pushed and tracks origin/main.

Added a [16-page team assignment guide](docs/team/README.md) and printable PDF: two pages per owner, shared contracts, file map, acceptance tests, Q1-Q5 ownership, early integration fixture, teach-backs and handoff rules. The proposed division is YANIS (regions/DNA, Q5), Mouaaz (genotype, Q4), Luqman (aggregates, Q2/Q3), Harry (GIN/build wiring, Q1). Ownership is not a limit on understanding the submitted code. Version 1.1 adds owner-specific reading pointers and a three-page course-material map with verified PDF pages, printed slide numbers and dataset archive paths.

## Implementation tracker

| Stage | Status | Next evidence |
|---|---|---|
| 0 Environment and build loop | Development loop passes; course image unverified | Reproduce in supplied image |
| 1 Genomic regions | Implemented on branch `yanis/dna` (YANIS); awaiting review by Luqman | `tests/sql/regions.sql`; course check.sql region checks PASS |
| 2 DNA | Implemented on branch `yanis/dna` (YANIS); awaiting review by Luqman | `tests/sql/dna.sql`, `results/dna-access.md`, `individual_seq` filled (3,240 rows), Q5a in `results/q5-compression.md` |
| 3 Genotype runs | Implemented; exhaustive oracle passes | Team explain-back |
| 4 Reference and genotype creation | Constructor passes; reference aggregate missing | Integrate Luqman, validate parallel state |
| 5 Distance | Not started | Known-position arithmetic and merging |
| 6 GIN | Not started | No missed matches and Q1 benefit |
| 7 Queries and presentation | Q4/Q5 provisional evidence; teach-back notes ready | Full pipeline Q1-Q5 and team presentation |

## Decisions

| ID | Decision / question | Status |
|---|---|---|
| D01 | Repository pg-popgen; SQL extension popgen | Working names; public availability unchecked |
| D02 | C implementation + SQL registration | Planned; supported course approach |
| D03 | Four counts (0,1,2,?) despite handout typo | Interpretation; confirm final signature |
| D04 | Course image/version and deadline | Labs name info-h417-course-image:latest and helper targets PG16; need actual image/build instructions and deadline |
| D05 | DNA packing, state layouts and GIN keys | DNA proposed: 2 bits/letter + N-run list, STORAGE external (docs/components/regions-dna.md); state layouts and GIN keys pending |
| D06 | Null/empty/out-of-range inputs; inconsistent manually supplied reference N | Unknown copy now takes precedence; two readable copies with reference N are rejected by explicit team policy; clarify unspecified edges |
| D07 | PostDNA and reusable skill | Optional future scope; no team obligation |
| D08 | GitHub URL, license and redistribution | Remote connected; license and redistribution decisions remain open |
| D09 | Four-person component split and helper/SQL-fragment contracts | Proposed in team guide; agree together at C0 |

## Next session

Harry's smoke function is preserved, Q5 connection handling is fixed, and review/guard tests are recorded in [the review](docs/reviews/2026-12-04-team-integration.md). Receive Luqman's aggregates and Harry's GIN/Q1. Rerun full pipeline and all five query checks before main; keep learning/approval checkpoints.

## Evidence convention

Store commands, versions, settings, result extracts, plans, timings and interpretations in [results](results/README.md) after actual runs. Write “not run” when appropriate. Historical evidence is not current validation.

The documentation checks are recorded in [verification](docs/verification.md). They do not establish extension correctness or performance.

## 🔌 Connections needed

Course environment. GitHub is connected. Dataset instructions are in [data](data/README.md).
