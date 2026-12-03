# pg-popgen continuity

## Status — 2026-12-03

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
