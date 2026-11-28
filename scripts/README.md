# Workflows — planned

Implement after the required modules exist:
1. Load supplied schema.sql and load.sql into a dedicated database.
2. Enable the installed extension and create supplied typed tables.
3. Fill individual_seq, reference_seq and individual_genotype in dependency order.
4. Build GIN and update statistics.
5. Run tests and Q1–Q5 with settings and evidence recorded.

Use `psql -X -v ON_ERROR_STOP=1` for reproducibility and error handling. Document connection parameters without credentials. Never silently drop a shared database.

These are planned responsibilities, not runnable scripts. See [teacher journey](../docs/user-journey.md).
