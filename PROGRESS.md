# Progress and decisions

Last updated: 2026-11-29.

## Current status

**Documentation scaffold created; extension implementation not started.** No course milestones are approved. No database has been started, dataset imported, or extension benchmarked.

Prepared: team README; three generated images and editable Mermaid diagrams; requirements, architecture, plan, teacher journey and learning guide; 24 exercises and answer guide; component folders; optional future scope. GitHub remote: https://github.com/syedmouaazfarrukh/pg-popgen; main has been pushed and tracks origin/main.

Added a [16-page team assignment guide](docs/team/README.md) and printable PDF: two pages per owner, shared contracts, file map, acceptance tests, Q1-Q5 ownership, early integration fixture, teach-backs and handoff rules. The proposed division is YANIS (regions/DNA, Q5), Mouaaz (genotype, Q4), Luqman (aggregates, Q2/Q3), Harry (GIN/build wiring, Q1). Ownership is not a limit on understanding the submitted code. Version 1.1 adds owner-specific reading pointers and a three-page course-material map with verified PDF pages, printed slide numbers and dataset archive paths.

## Implementation tracker

| Stage | Status | Next evidence |
|---|---|---|
| 0 Environment and build loop | Pending environment | Verified image/version, reproducible build/install |
| 1 Genomic regions | Implemented on branch `yanis/dna` (YANIS); awaiting review by Luqman | `tests/sql/regions.sql`; course check.sql region checks PASS |
| 2 DNA | Implemented on branch `yanis/dna` (YANIS); awaiting review by Luqman | `tests/sql/dna.sql`, `results/dna-access.md`, `individual_seq` filled (3,240 rows), Q5a in `results/q5-compression.md` |
| 3 Genotype runs | Not started | Run operations versus independent oracle |
| 4 Reference and genotype creation | Not started | Outputs and parallel state behaviour |
| 5 Distance | Not started | Known-position arithmetic and merging |
| 6 GIN | Not started | No missed matches and Q1 benefit |
| 7 Queries and presentation | Not started | Clean reproduction and submission evidence |

## Decisions

| ID | Decision / question | Status |
|---|---|---|
| D01 | Repository pg-popgen; SQL extension popgen | Working names; public availability unchecked |
| D02 | C implementation + SQL registration | Planned; supported course approach |
| D03 | Four counts (0,1,2,?) despite handout typo | Interpretation; confirm final signature |
| D04 | Course image/version and deadline | Need course information |
| D05 | DNA packing, state layouts and GIN keys | DNA proposed: 2 bits/letter + N-run list, STORAGE external (docs/components/regions-dna.md); state layouts and GIN keys pending |
| D06 | Null/empty/out-of-range inputs; inconsistent manually supplied reference N | Specify and clarify expectations |
| D07 | PostDNA and reusable skill | Optional future scope; no team obligation |
| D08 | GitHub URL, license and redistribution | Remote connected; license and redistribution decisions remain open |
| D09 | Four-person component split and helper/SQL-fragment contracts | Proposed in team guide; agree together at C0 |

## Next session

Verify the course environment and establish Stage 0's smallest build/install/test loop. Then implement regions with learner explanation and a change exercise. Do not generate the entire extension in one pass.

## Evidence convention

Store commands, versions, settings, result extracts, plans, timings and interpretations in [results](results/README.md) after actual runs. Write “not run” when appropriate. Historical evidence is not current validation.

The documentation checks are recorded in [verification](docs/verification.md). They do not establish extension correctness or performance.

## 🔌 Connections needed

Course environment. GitHub is connected. Dataset instructions are in [data](data/README.md).
