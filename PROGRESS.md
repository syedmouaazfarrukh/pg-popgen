# Progress and decisions

Last updated: 2026-12-06.

## Current status

All extension components and Q1–Q5 are implemented, integrated on main, and
retested on 6 December 2026 with Mo's latest learning comments preserved exactly.
Seven suites, 3,882 GIN checks, aggregate parallel/oracle tests and fresh course
pipeline pass. All 9 references, 1,620 genotypes and 299 wolf-1 distances match
independent raw-text oracles. Harry's `a84fd5c` adds raw course-image PG16.15
validation of main `af7d3d3`; executable C tokens are unchanged by Mo's comments.

[Final evidence and requirement checklist](results/final-readiness-2026-12-06.md).
[Native installation](docs/native-install.md). [Submission candidate](submission/README.md).
The technical presentation is still an outline, so this is not a complete final
submission. Senior README comparison confirms a different k-mer/SP-GiST assignment; our handout is the authority. No milestone tag
or UV submission is authorised by a main push. Preserve all Mo learning notes.

## Implementation tracker

| Stage | Status | Next evidence |
|---|---|---|
| 0 Environment and build loop | Local PG16.16 and Harry course PG16.15 pass | Team explain-back |
| 1 Genomic regions | Implemented on branch `yanis/dna` (YANIS); awaiting review by Luqman | `tests/sql/regions.sql`; course check.sql region checks PASS |
| 2 DNA | Implemented on branch `yanis/dna` (YANIS); awaiting review by Luqman | `tests/sql/dna.sql`, `results/dna-access.md`, `individual_seq` filled (3,240 rows), Q5a in `results/q5-compression.md` |
| 3 Genotype runs | Implemented; exhaustive oracle passes | Team explain-back |
| 4 Reference and genotype creation | Integrated; real references and parallel checks pass | Team explain-back |
| 5 Distance | Integrated; 4096 short pairs + all 299 course distances pass | Team explain-back, tracked hardening |
| 6 GIN | Integrated; independent oracle and Q1 benefit pass | Harry teach-back |
| 7 Queries and presentation | Q1–Q5 rerun on full implementation | Review source-package candidate and prepare presentation |

## Decisions

| ID | Decision / question | Status |
|---|---|---|
| D01 | Repository pg-popgen; SQL extension popgen | Working names; public availability unchecked |
| D02 | C implementation + SQL registration | Implemented; supported course approach |
| D03 | Four counts (0,1,2,?) despite handout typo | Interpretation; confirm final signature |
| D04 | Course image/version and deadline | Harry final-main PG16.15 raw logs verified; local artifact access and UV deadline remain external |
| D05 | DNA packing, state layouts and GIN keys | DNA implemented: 2 bits/letter + N-run list; aggregate states implemented; GIN bigint keys for chromosome/position/1-or-2 |
| D06 | Null/empty/out-of-range inputs; inconsistent manually supplied reference N | Unknown copy now takes precedence; two readable copies with reference N are rejected by explicit team policy; clarify unspecified edges |
| D07 | PostDNA and reusable skill | Optional future scope; no team obligation |
| D08 | GitHub URL, license and redistribution | Remote connected; license and redistribution decisions remain open |
| D09 | Four-person component split and helper/SQL-fragment contracts | Proposed in team guide; agree together at C0 |

## Next session

Mo continues studying SQL registration/pipeline/Q4. Team completes the technical
presentation, reviews the generated submission candidate, and checks UV deadline.
Compare the senior README once provided; it cannot override this year's handout.

## Evidence convention

Store commands, versions, settings, result extracts, plans, timings and interpretations in [results](results/README.md) after actual runs. Write “not run” when appropriate. Historical evidence is not current validation.

The documentation checks are recorded in [verification](docs/verification.md). They do not establish extension correctness or performance.

## 🔌 Connections needed

Course image artifact for local reproduction; senior README; team presentation and UV deadline. GitHub is connected. Dataset instructions are in [data](data/README.md).
