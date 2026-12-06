# Progress and decisions

Last updated: 2026-12-06.

## Current status

**All components integrated and tested for main, at Mo's explicit request.** Harry's
GIN branch07033de is merged, all learning comments preserved. Seven suites,
3,882 GIN/text/scan comparisons, real parallel workers and fresh course Q1–Q5 pass.
All9 references,1620 genotypes and299 wolf-1 distances match independent oracles.
[Fresh evidence](results/integration-2026-12-06.md) and
[team test guide](docs/team/final-test-guide.md).

The unavailable course image, final presentation and submission packaging remain.
No course milestone or submission is approved merely by merging code to main.
[Luqman's optional hardening tasks](docs/reviews/2026-12-05-luqman-integration.md).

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
| 4 Reference and genotype creation | Integrated; real references and parallel checks pass | Team explain-back, course image |
| 5 Distance | Integrated; 4096 short pairs + all 299 course distances pass | Team explain-back, tracked hardening |
| 6 GIN | Integrated; independent oracle and Q1 benefit pass | Harry teach-back, course image |
| 7 Queries and presentation | Q1–Q5 rerun on full implementation | Final packaging and presentation |

## Decisions

| ID | Decision / question | Status |
|---|---|---|
| D01 | Repository pg-popgen; SQL extension popgen | Working names; public availability unchecked |
| D02 | C implementation + SQL registration | Planned; supported course approach |
| D03 | Four counts (0,1,2,?) despite handout typo | Interpretation; confirm final signature |
| D04 | Course image/version and deadline | Harry reports course image PG16.15 in results/course-image-check.md; final main rerun/image access and deadline still needed |
| D05 | DNA packing, state layouts and GIN keys | DNA implemented: 2 bits/letter + N-run list; aggregate states implemented; GIN bigint keys for chromosome/position/1-or-2 |
| D06 | Null/empty/out-of-range inputs; inconsistent manually supplied reference N | Unknown copy now takes precedence; two readable copies with reference N are rejected by explicit team policy; clarify unspecified edges |
| D07 | PostDNA and reusable skill | Optional future scope; no team obligation |
| D08 | GitHub URL, license and redistribution | Remote connected; license and redistribution decisions remain open |
| D09 | Four-person component split and helper/SQL-fragment contracts | Proposed in team guide; agree together at C0 |

## Next session

Each owner runs the team test guide and explains their code. Obtain the actual
course image, prepare the presentation and assembled source/SQL evidence package.
Mo's learning path resumes at genotype_builder_append. Preserve his comments.

## Evidence convention

Store commands, versions, settings, result extracts, plans, timings and interpretations in [results](results/README.md) after actual runs. Write “not run” when appropriate. Historical evidence is not current validation.

The documentation checks are recorded in [verification](docs/verification.md). They do not establish extension correctness or performance.

## 🔌 Connections needed

Course environment. GitHub is connected. Dataset instructions are in [data](data/README.md).
