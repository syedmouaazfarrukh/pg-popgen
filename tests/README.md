# Test plan — pending implementation

Use small deterministic fixtures, then supplied data. No extension tests have run.

| Area | Necessary cases |
|---|---|
| Regions | Singletons, inclusive endpoints, chromosomes, malformed bounds, overflow |
| DNA | Case, N, mismatched length, contained slice, invalid region, long stored values |
| Genotypes | Canonical/long/alternating runs, all 0, all ?, get/count/slice |
| Patterns | Anchoring, wildcard-only, zero-only, mixed, unknown stored values |
| Reference | Ties, ignored N, all N, mismatched regions, state merging |
| Distance | Hand examples, unknowns, no known positions, unequal chromosome weights |
| Parallelism | Serial/parallel equality, actual workers, serialization |
| GIN | Indexed/unindexed equality, Q1 benefit, recheck/fallback |
| Compression | Stored/text sizes and run-overhead counterexamples |

An expanded representation may be an independent small-test oracle; required production operations remain on packed data/runs. Avoid duplicating the implementation as the expected-value calculation.

Future PGXS regression tests belong in `tests/sql/` and `tests/expected/`; wire paths in the eventual Makefile. Performance evidence belongs in `results/`, not machine-dependent golden outputs.
