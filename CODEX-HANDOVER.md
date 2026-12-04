# pg-popgen continuity

## Course alignment audit — 2026-12-04

Mo requested alignment with the teacher's slides/labs in sibling course material.
Read TP3/TP4, complex example/template archives/build helper, optimisation labs,
extension lectures and project handout. Added docs/team/course-alignment.md with
exact PDF/printed-page map, justified differences, defence script, Q4 plan
exercise and remaining gates. Source documents unchanged and outside Git.

Found and fixed a constructor edge: project p.3 requires ? for any unknown copy;
old ref-N validation ran first. On integrate, unknown copies now take precedence,
while ref=N with TWO readable copies still errors as an explicit team policy.
Tests cover all125 singleton combinations (109 results/16 expected rejections).
New tests failed old code, then all5 suites + pipeline/rejection fixtures passed
with the fix in provisional PG16.16. Results: results/course-alignment-2026-12-04.md.
No full dataset rerun or main merge. Code correction is on integrate; standalone
mouaaz/genotype has not been rewritten. Current practice/presentation docs updated.

Lab complex.pdf p.1 names info-h417-course-image:latest; supplied build helper
targets pg_ctlcluster16 and /extension. Actual image/build recipe still absent,
so course reproduction remains a gate (name/major no longer wholly unknown).
Final submission must include generated versioned SQL and assembled tests/Q1-Q5
SQL/results/plans; current modular repo is preparation. Two read-only reviewer
passes confirmed code/page mapping, with binary-I/O wording narrowed to DNA/genotype
(region already has recv/send). Container stopped after validation.

## Learning handoff — 2026-12-04

Mo requested help understanding, testing and practising his implementation for
code questions. Added docs/team/mouaaz-practice.md and its executable SQL lab,
linked from README and genotype component notes. Includes a traced example,
file reading order, C/API glossary, examiner questions, four study sessions,
controlled change exercises and answer key. All five component suites plus
fixtures passed again; the lab ran successfully on provisional PG16.16.
Its actual stored temporary-table sizes were 25/8016 bytes for uniform/alternating
1000-position values (direct-value historical figures were 28/8020); guide
records context instead of assuming byte overhead. Two read-only reviewer
passes found no blocking issue; added explicit instruction to close psql
sessions before the runner recreates its regression database. Docker project
pg-popgen-integration stopped afterward. No implementation changes or new
full-project claims; aggregate/GIN/course-image blockers remain.

## Status — 2026-12-04

Available components merged on integrate. Code baseline 4c3b167 combines Harry c1f4d16 and Mouaaz 875ac84 (which already merges YANIS 6be8fe6). Resolved add/add build/control/module conflicts, preserved popgen_version in sql/parts/00_module.sql, untracked the generated install SQL. Fixed Q5 nested-psql connection bug and overstated DNA benchmark wording. Added toasted N regression, same-session Q5 fixture, five invalid input-pair scenarios and a full-component readiness gate. Five suites + fixtures pass from a fresh clone in pinned PostgreSQL 16.16; Q4/Q5 and DNA benchmark rerun, all 1,620 genotypes/counts compared with raw-text oracle. Read results/integration-2026-12-04.md and docs/integration.md.

Main remains unchanged. Full gate fails as expected because Luqman's aggregates are absent; Harry's GIN/Q1 is also absent. Mo says Luqman may push tomorrow and he has no course image. Test-only references must be replaced with actual reference(dna) for full validation. Do not equate available-component pass with project completion or approval. No teammate branches were rewritten.

## Earlier work — 2026-12-03

Mo explicitly requested implementation on his own branch, review of YANIS/Harry, and an integrate branch before merging main when everything works. This supersedes the older documentation-only scope below. Created mouaaz/genotype from origin/main b9334de, merged YANIS 6be8fe6 as dependency, and implemented genotype operations/construction, Q4, tests and teaching notes in 80b942b. Shared header is include/genotype.h. Four regression suites and small pipeline pass. All 1,620 course genotypes/counts matched an independent raw-text oracle; real reference aggregate was unavailable, so Q4 evidence is explicitly provisional. See results/genotype-validation.md.

Mo confirmed he has no course image and Luqman has not replied; expects his push tomorrow. origin/harry/build c1f4d16 is Stage 0 smoke build only; no GIN/Q1. Do not claim full integration or merge main while these parts are absent. Review found YANIS Q5 script opens the wrong connection and a benchmark wording overclaim; fixes belong on integrate. Provisional isolated Compose project pg-popgen-integration has no host ports or shared pgdata. Runtime measured PostgreSQL 16.16 (development package initially upgraded base; final Dockerfile pins matching server/headers). No milestone approval inferred.

## Historical status — 2026-11-29

Created a documentation/scaffold repository at Mo's request. Repository: pg-popgen; planned SQL extension: popgen. No extension implementation, import, benchmark, service or skill has been created.

Read README.md, PROGRESS.md and docs/requirements.md before continuing. Supplied course files remain in sibling Project and were not changed or redistributed.

Authorised scope: team README, generated images, architecture and user/state flows, implementation/learning plan, exercises, folder structure and separate future README. Do not treat this scaffold request as permission to generate the full solution without learning checkpoints.

Learning agreement: implement a small piece, explain/test it, ask the learner to explain back and direct a change. Separate course work from Mo's optional PostDNA/skill work. No milestone is approved merely because code/docs exist.

Validation: three generated PNGs saved with exact prompts; relative links checked; three Mermaid diagrams rendered; four key pages previewed at desktop/mobile widths without broken images or page overflow. Teaching-example arithmetic checked. See docs/verification.md. Temporary previews are ignored under .qa/.

Mo subsequently supplied https://github.com/syedmouaazfarrukh/pg-popgen.git and authorised the push. Origin is connected; main was pushed and tracks origin/main. The initial attempt used an obsolete macOS credential for syedmo777 and received a 403. The correct syedmouaazfarrukh account was already active in gh. Repository-local Git credential configuration now uses gh auth git-credential; global credentials were not changed.

Next: verify course image/version, establish Stage 0 build/install/test loop, then regions. Track the counts typo and interface questions in PROGRESS.md.

On November 29, Mo requested a PDF with individual assignments for YANIS, Mouaaz, Luqman and Harry. Created docs/team/guide-content.json, its ReportLab renderer build_guide.py, generated docs/team/README.md and output/pdf/pg-popgen-team-guide.pdf (13 pages). Proposed split: YANIS regions/DNA + Q5; Mouaaz genotype operations/construction/matching + Q4; Luqman reference/distance/parallel aggregates + Q2/Q3; Harry GIN/build/registration/test wiring + Q1. Each owner writes their own tests and SQL fragment; shared headers and ordered fragments are proposed refinements, not implemented code. C0-C5 checkpoints integrate incrementally. Everyone must learn all submitted functions. No team agreement or milestone approval is inferred.

PDF validation: rendered and visually inspected all 13 pages, checked page count/bookmarks/text bounds, and independently checked the synthetic genotype/distance examples. See docs/verification.md. Rebuild from JSON using python3 docs/team/build_guide.py with ReportLab; both PDF and Markdown are generated. Temporary rendering artifacts are ignored under tmp/pdfs/. No extension tests or benchmarks were run.

Follow-up: Mo asked for references from Project inside the PDF. Guide v1.1 is now 16 pages, preserving assignment pages 4-11 and adding Read first pointers plus material maps on pages 14-16. Verified all 4 handout pages, all 18 slide PDF pages (printed numbering differs) and dataset ZIP filenames/schema. Maps distinguish course specification, generated illustration and supplementary implementation reading. No source course files were copied into Git.

Global agreement applies. Preserve uncommitted work; update this handover rather than existing Claude files. Do not publish/push without applicable authorisation.

## Connections needed

Course image/version. GitHub is connected; future pushes require the authorised account's write access.
