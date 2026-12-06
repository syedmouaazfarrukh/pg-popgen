# Final code readiness — 6 December 2026

Mo requested preservation of his learning notes, final checks, current main,
comparison with the senior README, and non-Docker instructions. His latest
`src/genotype.c` is preserved byte-for-byte; independent token comparison found
all 2,151 executable tokens unchanged from the previously tested main. No
extension algorithm or SQL signature changed during this audit.

Harry's `harry/course-final-check` (`a84fd5c`) is merged. Its raw logs identify
main `af7d3d3`, course image SHA256 and PostgreSQL 16.15. Those are reviewed
teammate runs, not an independent local run of that unavailable image. The
current source also passed fresh local PostgreSQL 16.16 tests below.

## Requirements checklist

Compared directly with the four-page Population Genomics handout, including its
submission section. The senior's different k-mer project is a packaging reference,
not this year's specification: [comparison](../docs/senior-readme-comparison.md).

| Requirement | Evidence / status |
|---|---|
| Region type, accessors and overlap/containment/equality | `regions` regression PASS |
| DNA parsing/constructor/region/length/substr | `dna` and `dna_toast` PASS |
| DNA small access without full expansion | 5-million-base benchmark: 200 calls, stored length 0.173 ms; small slice 0.300 ms; full text 1301.644 ms |
| Genotype RLE, region/length/get/substr/counts/anchored match | `genotype` exhaustive checks PASS; stored unknown never satisfies required known value |
| Constructor validates regions, unknown-copy precedence, direct runs | `genotype_build` PASS; no expanded intermediate genotype string |
| Reference and distance aggregates, parallel support | `aggregates` plus 4,096 distance pairs / 125 reference triples, actual partial/final workers and serial/parallel equality PASS |
| Course population pipeline | Fresh DB: 3,240 DNA, 9 real references, 1,620 genotypes |
| Independent actual-course correctness | All 9 reference strings, all 1,620 genotype strings/counts, all 299 wolf-1 distances match raw-text oracles |
| GIN no missed rows, all-zero/wildcard cases, recheck | `genotype_gin` plus 3,882 text/seq/GIN comparisons incl writes, TOAST, max coordinates PASS |
| Q1–Q5 SQL, results, explained plans | All rerun; see interpretations below and assembled `submission/tests-and-queries.sql` |
| Course `make install` compatibility | Harry final-main PG16.15 raw logs PASS; local PG16.16 PASS |
| Extension source, control, Makefile, generated install SQL in ZIP | Reproducible source candidate via `scripts/prepare_submission.py` |
| One SQL file with tests and five queries, results/plans | `submission/tests-and-queries.sql`; runnable with psql in a dedicated loaded course DB |
| Technical presentation with code examples | **Not complete**: `presentation/README.md` is an outline; team must finish this before submission |
| Final ZIP review, deadline, UV upload | **Team action remains**; candidate is not an approved/submitted deliverable |

## Fresh local results and plan interpretation

These are single-run measurements, not fixed performance guarantees. Raw logs
are under [2026-12-06-final](2026-12-06-final/). No private DNA strings are included.

- **Q1:** wolves 12,34,77,121,182,255. Full scan 1.231 ms; default GIN 0.076 ms;
  forced indexed 0.029 ms. Default plan uses Bitmap Index Scan/Bitmap Heap Scan
  with exact recheck. Both EXCEPT ALL comparisons empty. Index filters candidates;
  it does not replace the exact predicate. [Raw Q1](2026-12-06-final/q1_carriers.txt).
- **Q2:** 7,26,55, distances 0.0014272121788772598, 0.0014956490210297317,
  0.0020333952603199057. Wolf 1 and wolf 7 both group 1. Join matching chromosome
  regions, aggregate jointly known positions, sort distances. GIN matching does
  not provide distance ordering. Plan 6.292 ms. [Raw Q2](2026-12-06-final/q2_closest_wolves.txt).
- **Q3:** serial 82.038 ms, parallel 37.440 ms; 3 workers actually launched;
  Partial/Finalize aggregation and 9 equal reference rows. CTAS materializes the
  exact measured queries, avoiding ordinary INSERT SELECT's PG16 parallelism
  restriction. [Raw Q3](2026-12-06-final/q3_parallel_reference.txt).
- **Q4:** 40,44,42,41,43; all wolves in group 1. Unknown counts 5072,5007,5005,
  4941,4933 out of 90,000 positions each. Approximately 5.64%,5.56%,5.56%,5.49%,5.48%.
  This is an observed common label, not a causal explanation. Full scans,
  per-genotype counts, HashAggregate, top-N sort; 5.059 ms.
  [Raw Q4](2026-12-06-final/q4_missing_data.txt).
- **Q5:** DNA text/stored ratios wolf3.82, fox3.86, jackal3.84; genotype ratios
  8.4,9.3,9.1. Long runs save space; alternating 0/1 takes 8020 bytes vs1009 text.
  Whole-dataset scans/hash joins and aggregation are appropriate; GIN does not
  avoid reading all values for a size total. DNA plan71.605ms/genotype5.644ms.
  [Raw Q5](2026-12-06-final/q5_compression.txt) and [explanation](q5-compression.md).

Seven suites, full presence gate, five bad input-pair rejection cases, independent
GIN oracle and aggregate checks all pass in [component log](2026-12-06-final/component-tests.txt).
[Team smoke](2026-12-06-final/team-smoke.txt), [DNA benchmark](2026-12-06-final/dna-benchmark.txt),
[reference oracle](2026-12-06-final/reference-oracle.txt),
[genotype oracle](2026-12-06-final/genotype-oracle.txt), and
[distance oracle](2026-12-06-final/distance-oracle.txt) also pass.

## Final artifact/runtime checks

The assembled SQL ran end-to-end with ON_ERROR_STOP in the dedicated course
validation database: [log](2026-12-06-final/assembled-sql.txt). The ZIP was extracted,
all manifest hashes verified, source compiled from scratch and installed into a
staging directory; generated SQL matched the Makefile output exactly:
[package build](2026-12-06-final/package-build.txt). No platform binary is shipped.

Both generated HTML pages pass deterministic/source-exact/link/desktop/mobile
and no-JavaScript checks; the genotype guide's refreshed code screenshot was
visually inspected. [README checks](2026-12-06-final/html-check.txt),
[guide checks](2026-12-06-final/guide-check.txt).
The primary database is healthy and the query editor was restarted to use fresh
backend code. Its API confirms course connection, counts 7/2/0/1 and Q4's five
IDs: [editor verification](2026-12-06-final/editor.json). Practice and original
course data were preserved; validation used a separate database.

## What changed

Preserved Mo's comments/formatting and the deliberate TESTING CHANGE error suffix.
Updated stale status/Q5 documents, added [native installation](../docs/native-install.md),
assembled SQL/source packaging, and refreshed embedded-code HTML. Fixed the HTML
annotation generator to ignore comment lines quoting code; it no longer mistakes
Mo's `memcpy(...)` comment for a second executable statement.

No new runtime dependencies or extension features were introduced. Native Linux,
macOS and WSL instructions are source-reviewed, not host-tested; native Windows
PostgreSQL needs a separate compatible build recipe. A Linux library cannot be
copied into a Windows server. Docker Desktop is not required by the extension.

## Remaining responsibilities

- All four teammates: finish and rehearse the technical presentation; follow the
  teach-back in [team guide](../docs/team/final-test-guide.md).
- Harry/team: review the generated candidate, add the final deck, repeat the
  package instructions and check UV deadline. No automatic upload occurred.
- Mo: continue SQL learning. Two imprecise comment phrasings were left intact:
  the input loop skips all whitespace; `region_check_inside` checks containment
  as well as chromosome. Unknown internal code 3 and SQL NULL are different
  representations. These notes do not change execution.
- Optional hardening for workloads beyond this dataset remains documented in
  [Luqman's review](../docs/reviews/2026-12-05-luqman-integration.md); not exercised
  by the supplied course workload. Counts' four-column typo interpretation and
  the explicit manually-supplied reference-N policy remain documented decisions.

## 🔌 Connections needed

| Item | Why | What it enables |
|---|---|---|
| Technical presentation and team review | Required submission artifact is not finished | Complete final submission and defence |
| Course image artifact and UV deadline | Harry's raw run is verified; artifact/deadline remain external | Local repeat and timely upload |
| Native PG16 toolchain for teammates using no Docker | No native host was installed or changed during this audit | Run the documented native checks |
