# Stage 0 — clean-clone build and install

Date: 2026-12-03
Commit tested: 8648b92 (branch harry/build), cloned into a fresh folder
Environment: info-h417-course-image:latest, PostgreSQL 16.15 (Ubuntu, aarch64), Docker Desktop on macOS

## Commands

On the host:

    git clone --branch harry/build https://github.com/syedmouaazfarrukh/pg-popgen.git ~/popgen-clean
    docker run -it -v ~/info-h417-course/extension:/extension -v ~/popgen-clean:/popgen -v pgdata:/var/lib/postgresql/data -p 5432:5432 info-h417-course-image:latest

In the container (root, then the postgres user):

    cd /popgen
    make
    make install
    su postgres
    psql

In psql:

    DROP EXTENSION IF EXISTS popgen;
    CREATE EXTENSION popgen;
    SELECT popgen_version();

## Result

- make and make install completed without errors; popgen.so, popgen.control and popgen--1.0.sql were installed.
- DROP EXTENSION IF EXISTS printed a notice that the extension did not exist (clean state).
- CREATE EXTENSION succeeded; SELECT popgen_version() returned: popgen 1.0

## Limits

Only the smoke-test function popgen_version() was run. No real type, aggregate or index exists yet, and the course dataset was not loaded. This shows the build loop reproduces from a clean clone, nothing more.