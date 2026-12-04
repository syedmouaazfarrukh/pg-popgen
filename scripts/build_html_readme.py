#!/usr/bin/env python3
"""Build the offline HTML README, embedding current source with real line links.

Run from any directory: python3 scripts/build_html_readme.py
Edit prose/styles in docs/readme-template.html; edit code in its original files.
Only Python's standard library is required. No network or database access.
"""
from html import escape
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
SOURCES = [
    ("include/genotype.h", "The shared contract", "Run layout, iterator and builder declarations."),
    ("src/genotype_build.c", "DNA → genotype", "The constructor: compare DNA positions and append runs."),
    ("src/genotype.c", "Storage and operations", "Input/output, builder, get, slice, counts and exact matching."),
    ("sql/parts/20_genotype.sql", "Register the type", "Expose the C type, functions and @> operator to SQL."),
    ("sql/parts/30_genotype_build.sql", "Register the constructor", "Map the SQL constructor to its C symbol."),
    ("scripts/30_build_genotypes.sql", "Populate the table", "Validate pairs, build genotypes and replace rows transactionally."),
    ("scripts/q4_missing_data.sql", "Answer Q4", "Calculate weighted missing-data shares and inspect the plan."),
    ("Makefile", "Build and install", "PGXS objects, ordered SQL fragments and regression suites."),
    ("src/popgen.c", "Load the module", "One module magic block and the version smoke function."),
    ("popgen.control", "Describe the extension", "Version and installed shared-library path."),
]
TARGETS = {
    "layout": ("include/genotype.h", "typedef struct Genotype\n"),
    "iterator": ("include/genotype.h", "static inline bool genotype_iter_next"),
    "build": ("src/genotype_build.c", "genotype_build(PG_FUNCTION_ARGS)"),
    "unknown": ("src/genotype_build.c", "        if (ac == DNA_N || bc == DNA_N)"),
    "append": ("src/genotype.c", "genotype_builder_append(GenotypeBuilder *b"),
    "finish": ("src/genotype.c", "genotype_builder_finish(GenotypeBuilder *b"),
    "input": ("src/genotype.c", "genotype_in(PG_FUNCTION_ARGS)"),
    "output": ("src/genotype.c", "genotype_out(PG_FUNCTION_ARGS)"),
    "metadata": ("src/genotype.c", "genotype_fetch_region(Datum datum)"),
    "get": ("src/genotype.c", "genotype_get(PG_FUNCTION_ARGS)"),
    "slice": ("src/genotype.c", "genotype_substr(PG_FUNCTION_ARGS)"),
    "counts": ("src/genotype.c", "genotype_counts(PG_FUNCTION_ARGS)"),
    "match": ("src/genotype.c", "genotype_matches(const Genotype *g"),
    "sql": ("sql/parts/20_genotype.sql", "CREATE FUNCTION get(genotype"),
    "q4": ("scripts/q4_missing_data.sql", "CREATE TEMP VIEW popgen_q4_totals AS"),
    "populate": ("scripts/30_build_genotypes.sql", "BEGIN;"),
}


def file_id(path):
    return "source-" + re.sub(r"[^a-zA-Z0-9]+", "-", path).strip("-")


def main():
    texts = {path: (ROOT / path).read_text(encoding="utf-8") for path, _, _ in SOURCES}
    parts = []
    for path, title, description in SOURCES:
        fid = file_id(path)
        lines = "\n".join(
            f'<span class="code-line" id="{fid}-L{i}" tabindex="-1">'
            f'<span class="line-number" aria-hidden="true">{i}</span>{escape(line)}</span>'
            for i, line in enumerate(texts[path].splitlines(), 1)
        )
        parts.append(
            f'<details class="source" id="{fid}">'
            f'<summary><span><strong>{escape(path)}</strong><small>{escape(title)}</small></span>'
            '<span class="expand-label" aria-hidden="true">Open code +</span></summary>'
            f'<div class="source-meta"><p>{escape(description)}</p>'
            f'<a href="{escape(path)}">Open original file ↗</a></div>'
            f'<pre aria-label="Source code: {escape(path)}"><code>{lines}</code></pre></details>'
        )
    replacements = {"code-browser": "\n".join(parts)}
    for name, (path, needle) in TARGETS.items():
        text = texts[path]
        if text.count(needle) != 1:
            raise ValueError(f"Expected exactly one source marker: {path}: {needle!r}")
        line = text[:text.index(needle)].count("\n") + 1
        replacements[name + "-link"] = f"#{file_id(path)}-L{line}"
        replacements[name + "-line"] = str(line)
    template = (ROOT / "docs/readme-template.html").read_text(encoding="utf-8")
    for name, value in replacements.items():
        template = template.replace("{{" + name + "}}", value)
    if re.search(r"\{\{[^}]+\}\}", template):
        raise ValueError("Unresolved template placeholder")
    (ROOT / "README.html").write_text(template, encoding="utf-8")
    print(f"Built README.html with {len(SOURCES)} source files and {len(TARGETS)} code targets.")


if __name__ == "__main__":
    main()
