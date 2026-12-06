# Harry: GIN handoff — 5 December 2026

**Start from `origin/integrate`. You are unblocked.** It contains your build
setup, YANIS's regions/DNA, Mouaaz's genotype code and Luqman's aggregates.
Main is intentionally unchanged. The latest review is
[here](../reviews/2026-12-05-luqman-integration.md), with
[test evidence](../../results/integration-2026-12-05.md).

## Get the shared baseline

First commit any work you want to keep on your current branch. Then:

```sh
git fetch origin
git switch -c harry/gin origin/integrate
```

This creates a new GIN branch and keeps `harry/build` intact. If `harry/gin`
already exists, switch to it and merge `origin/integrate` instead; don't reset
or force-push over existing work. No need to merge the three owners individually.

## The interface you can use

Read [include/genotype.h](../../include/genotype.h) and
[genotype_matches](../../src/genotype.c). The genotype interface has not changed
in this aggregate integration.

| Helper | Use |
|---|---|
| `PG_GETARG_GENOTYPE_P(n)` | Get a fully detoasted argument; free temporary copies appropriately |
| `genotype_region(g, &r)` | Get chromosome and absolute inclusive bounds |
| `genotype_length(g)` | Number of genomic positions |
| `genotype_iter_init(&it, g)` | Start a borrowed run reader; keep g alive |
| `genotype_iter_next(&it, &offset, &value, &length)` | One run; offset is relative/zero-based |
| `GENOTYPE_UNKNOWN` | Internal 3, displayed as `?` |
| `genotype_matches(g, pattern)` | Exact truth predicate already used by SQL `@>` |

Absolute run start = `r.start + offset`. Use the helpers instead of assuming
raw run byte offsets. The SQL operator is already registered in
[20_genotype.sql](../../sql/parts/20_genotype.sql); preserve its semantics.

## What you implement

Suggested files: `src/genotype_gin.c`, `sql/parts/50_genotype_gin.sql`,
`tests/sql/genotype_gin.sql`, `tests/expected/genotype_gin.out`,
`scripts/q1_carriers.sql`, and `results/q1-gin.md`.
Add your object, ordered SQL fragment and regression name to Makefile.
Keep the existing module magic in src/popgen.c; don't add another.

Implement key extraction for stored values and queries, consistency/recheck
behaviour, key comparison as required by the chosen storage type, and the GIN
operator class for the **existing genotype `@>` operator**. The design is yours;
explain the key encoding, collision/bounds policy, and zero/wildcard handling.
[PostgreSQL 16's GIN interface](https://www.postgresql.org/docs/16/gin-extensibility.html)
is the API reference. GIN provides the index machinery; our callbacks define
keys and candidate matching. `GIN_SEARCH_MODE_ALL` can include every non-null
indexed item when a query has no usable keys, at the cost of a broad scan.

A recheck evaluates the original SQL operator (and thus `genotype_matches`).
It removes false positives; it **cannot recover true matches excluded by key
extraction**. Do not treat the GIN consistency callback as if it receives the
full heap genotype: it primarily receives key-presence information.

## Correctness rules and tests

- Pattern and stored value must have the same chromosome; the entire pattern
  region must be contained in the stored region.
- Pattern `?` is a wildcard. Stored `?` does not match required 0, 1 or 2.
- Include zero-only, wildcard-only, mixed 0/1/2/?, and all-unknown stored values.
  Indexing only nonzero variants requires a safe fallback for other patterns.
- Test shifted starts, both region endpoints, out-of-bounds patterns, different
  chromosomes, long runs and toasted values. Never reduce coordinates to just
  relative offsets or drop chromosome identity.
- Compare complete row IDs from sequential and indexed execution in both
  directions (`EXCEPT ALL`), and inspect plans to prove the index was used.
  Also check updates/deletes and NULL rows. Equal row counts alone are insufficient.
- Preserve all existing regressions and aggregate parallel tests.

## Build and test

Docker Desktop must be running. Use this isolated development environment:

```sh
docker compose -p pg-popgen-integration up -d --build --wait
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
```

Baseline: six regression suites, component/rejection fixtures, 4096 distance
pairs, 125 reference triples, and real partial/final parallel tests all pass.
After wiring your regression into Makefile, the same runner also runs it.
The script recreates its disposable regression database; close sessions using it.

Once your GIN is installed, this presence gate should pass:

```sh
docker compose -p pg-popgen-integration exec -T db \
  psql -X -U postgres -d contrib_regression -v ON_ERROR_STOP=1 \
  -f /work/tests/integration/require_full_extension.sql
```

It currently fails **only for missing GIN**. Passing it proves registration,
not correctness or performance. The course image is still unavailable; PG16.16
is our provisional development environment.

## Course data and Q1

Obtain the original archive from the course; it is deliberately not in Git.
Follow [scripts/README.md](../../scripts/README.md) to load raw tables and run
`10_build_sequences.sql` → `20_build_references.sql` → `30_build_genotypes.sql`.
Expected: 3240 DNA rows → 9 real references → 1620 genotypes.

Q1: wolves with genotype 1 at chromosome 2 positions 16002, 16008, 16016 and
16028. For example, four `gt @> '2:16002 1'::genotype` predicates (using each
position) on the same genotype row, joined to species/individual metadata.
The handout identifies wolf 12 as carrying this four-mutation pattern; return all wolves with it. Compare
scan/index answers, save complete `EXPLAIN (ANALYZE, BUFFERS)` output, index size,
settings and repeated timings. A forced index plan demonstrates the index path;
it does not by itself establish a speed benefit. Record honest results.

When done, push `harry/gin` and send Mo the branch/commit. We will merge it into
`integrate`, rerun the full checks/Q1–Q5, then consider main. Stop your project
when finished: `docker compose -p pg-popgen-integration stop`.

## Paste-ready team message

Harry, please start GIN from origin/integrate (new branch harry/gin). Your build,
YANIS's DNA, Mouaaz's genotype API and Luqman's aggregates are combined and tested.
The exact matching function and run iterator are ready in genotype.h/genotype.c.
Please add GIN + its tests + Q1, including zero-only and wildcard-only patterns.
This guide has the file map and commands. Push your branch when ready; we'll
integrate/test there before touching main.
