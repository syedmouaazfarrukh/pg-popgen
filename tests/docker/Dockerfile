# Provisional development image; this is not the supplied course image.
FROM postgres:16.16-bookworm
# Match the development headers to the base server, avoiding an implicit upgrade.
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential "postgresql-server-dev-16=$PG_VERSION" \
    && rm -rf /var/lib/apt/lists/*
