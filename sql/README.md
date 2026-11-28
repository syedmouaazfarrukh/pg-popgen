# Extension SQL — planned

Future `popgen--1.0.sql` registers types, functions, operators, aggregates and the GIN operator class in dependency order. The future root `popgen.control` supplies version/library metadata; the PGXS Makefile installs the SQL.

Dataset workflows belong in `scripts/`. Enabling the extension should not silently import course data. No executable extension SQL is present. See [architecture](../docs/architecture.md).
