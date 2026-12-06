# Documentation verification

## HTML project and code guide — 2026-12-04

Added README.html, generated from docs/readme-template.html and the actual source
by scripts/build_html_readme.py. The generator uses Python's standard library
and explicit UTF-8. Rebuilding unchanged inputs produces an identical file.

- Checked all 110 links/image references and 635 unique IDs; no missing local
  targets or duplicate anchors. Two read-only reviewers checked content and HTML.
- All 608 embedded source lines across 10 files match originals. Sixteen symbol
  targets are located from source markers rather than hardcoded line numbers.
- Headless Chrome/Playwright checks passed at 1440px, 390px and 320px widths;
  no page-wide horizontal overflow or JavaScript errors. Wide code/tables scroll
  within their containers.
- Tested folder expansion, source search/no-result state, line-link navigation
  after filtering, repeated same-hash navigation and automatic source opening.
- Copy command buttons worked; explicit clipboard-denial fallback selected the
  command and announced keyboard-copy instructions.
- Opened the lifecycle image and verified it loaded. No external asset requests;
  file:// loading works. With JavaScript disabled, core content and original-file
  links remain available and source details can be expanded manually.
- Checked print CSS hides navigation/code listings and displays the explanatory
  source note. No PDF was generated or claimed as visually validated here.
- Visually inspected desktop overview/structure/flow/code and mobile overview,
  genotype example and code reader. Screenshots/test helpers are ignored under
  .qa/html-readme/; testing dependencies are isolated in .qa/html-readme-venv/.

This verifies the documentation UI, not PostgreSQL correctness. Refer to the
dated results reports for extension validation. No server, publishing service or
database container was needed for this HTML work.

## Original scaffold — 2026-11-28

This verifies the repository scaffold, not an implemented PostgreSQL extension.

- Read the supplied course handout and checked the requirements map against it.
- Generated and visually inspected all three PNG diagrams; checked file integrity.
- Checked relative Markdown links: no missing local targets.
- Rendered the main README, architecture, user journey and future README in a local HTML preview using Markdown and Mermaid.
- All three Mermaid diagrams rendered successfully: data flow, SQL/C sequence, and workflow states.
- Browser checks at 1280px and 390px widths found no broken images, page-level horizontal overflow or JavaScript errors. Wide tables/code may scroll within their own region, as in GitHub-style rendering.
- Visually inspected the main README, data flow, state diagram and mobile layout. This is a local approximation of GitHub rendering, not a published GitHub-page test.
- Checked teaching-example counts, the 2/18 distance, slice 00110, and calculated table-row expectations with independent arithmetic.
- Confirmed that local data, raw result outputs and temporary QA artifacts are ignored by Git.
- Corrected the GIN reference to the current consolidated PostgreSQL GIN documentation page.

No extension code was compiled or tested. No data was imported, no performance claims were measured, no database/container was started, and no remote was created or pushed.

Temporary preview tooling/screenshots live under ignored `.qa/` and are not part of the repository submission. They can be regenerated or discarded independently of the documentation.

## Team guide verification — 2026-11-29

- Generated the printable PDF and readable Markdown from one JSON source; all four people have dedicated assignment and acceptance sections.
- Rendered all 13 PDF pages using Poppler and visually inspected the complete set, plus a full-size assignment page. Tables, diagram, headers, footers and page breaks are legible without overlap or clipping.
- Checked 13 pages and 13 navigation bookmarks with pypdf; checked all-page character bounds with pdfplumber.
- Independently checked the run count, category counts, slicing, 2/18 distance example, shared reference/genotype fixture and its 1/10 distance, and expected dataset row totals.
- Checked repository-relative Markdown links and Git whitespace checks; both passed.
- The PDF is `output/pdf/pg-popgen-team-guide.pdf`. Editable source and renderer are in `docs/team/`. Temporary page renders are ignored under `tmp/pdfs/`.

This validates a planning document. No extension compilation, SQL execution, dataset import, index benchmark or parallelism test was performed.

## Course-reading map verification — 2026-11-29

- Guide v1.1 expands to 16 pages, with original owner assignments on the same pages.
- Read all 4 handout pages and all 18 project-slide pages; visually checked slide footers and page numbering. References use PDF page numbers and additionally show printed slide numbers.
- Inspected ZIP entries, README.txt, schema.sql, load.sql, tables.sql and data column headers without changing or importing course data.
- Rebuilt and rendered all 16 guide pages, visually checked the full set and all three new pages at full size; no clipping or overlapping content found.
- Checked page count, bookmarks, character bounds, reference ranges and local Markdown links. No extension code or runtime results are involved.

## 🔌 Connections needed

The course PostgreSQL image/version enables implementation verification. A remote URL enables a separate clone/publish check when requested.


## Genotype code guide — 2026-12-05

- Generated docs/team/genotype-code-guide.html from actual src/genotype.c using
  scripts/build_genotype_guide.py; all 13 functions and 279 displayed lines match.
- Deterministic output, relative links/anchors, current source hash, examples and
  two read-only technical reviews passed. Accessible source-table headers added.
- Headless Chrome/Playwright at 1440,390,320px: no page horizontal overflow,
  external requests or JS errors; expand/collapse, no-JS native details and
  print-state open/restore checks pass. Desktop/mobile screenshots inspected.
- Temporary test script/screenshots: .qa/genotype-guide/. No database services
  started, no C code changed and no new PostgreSQL validation claimed.
