# Senior README comparison — 6 December 2026

Compared the [supplied repository README](https://github.com/imadsharof/DNA-Sequence-Database-Extension)
with this year's four-page handout. This is a documentation comparison, not an
audit or execution of the senior's implementation. No source was copied.

| Aspect | Senior README | Our current assignment |
|---|---|---|
| Types | DNA, kmer, qkmer | genomic_region, dna, genotype |
| Index | SP-GiST | GIN for anchored genotype matching |
| PostgreSQL | Primarily 17 | Course image 16.15; local development 16.16 |
| Build | PostgreSQL headers, pg_config, make/install | Same PGXS mechanism, with explicit version selection |
| Presentation | PPTX is present in repository | Our outline needs conversion into the final technical presentation |

The senior's project is a useful packaging example, but its functional scope is
different. We must not add k-mers or replace GIN with SP-GiST to imitate it.
Our [requirements map](requirements.md) and [fresh evidence](../results/final-readiness-2026-12-06.md)
cover this year's types, operations, two parallel aggregates and Q1–Q5.

Useful improvements made here: explicit native installation instructions,
version/header checks, reproducible source package, and an assembled SQL evidence
file. The [native guide](native-install.md) explains why an existing PostgreSQL
installation alone does not provide every build prerequisite. The final package
includes source instead of relying on a binary built on another operating system.
