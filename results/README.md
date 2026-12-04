# Evidence

Dated component results exist: [integration validation](integration-2026-12-04.md)
and [genotype validation](genotype-validation.md). Course-data Q4/Q5 currently
use independent oracle references; they are not full aggregate/GIN validation.
Read each result's commit and environment before claiming it applies to new code.

For each query save: date/commit/version/environment/dataset; exact SQL and settings; short result extract; EXPLAIN (ANALYZE, BUFFERS); interpretation; correctness comparisons and measurement limits.

Q1-Q3 still need completed components and evidence. Q4/Q5 extracts and a clean-run
transcript are under `2026-12-04/`; DNA access notes are in `dna-access.md`.
Temporary large output goes in ignored `local/`. Add reviewed evidence deliberately.

Q3 reports actual workers, not just a configured maximum. Q5 states stored/text measurement methodology and PostgreSQL storage effects. DNA has two copies versus one genotype row; total differences alone do not establish compression.
