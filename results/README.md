# Evidence

Latest: [5 December aggregate integration](integration-2026-12-05.md), including
real reference construction, parallel tests, Q2–Q5 and independent checks.
[4 December](integration-2026-12-04.md) and [earlier genotype evidence](genotype-validation.md)
remain dated history; those earlier course runs used oracle-seeded references.
Read the recorded commit/environment before applying evidence to new code.

For each query save: date/commit/version/environment/dataset; exact SQL and settings; short result extract; EXPLAIN (ANALYZE, BUFFERS); interpretation; correctness comparisons and measurement limits.

Q1 still needs Harry's GIN and measured scan/index evidence. Q2/Q3 fresh results are under `2026-12-05/`. Q4/Q5 extracts and a clean-run
transcript are under `2026-12-04/`; DNA access notes are in `dna-access.md`.
Temporary large output goes in ignored `local/`. Add reviewed evidence deliberately.

Q3 reports actual workers, not just a configured maximum. Q5 states stored/text measurement methodology and PostgreSQL storage effects. DNA has two copies versus one genotype row; total differences alone do not establish compression.
