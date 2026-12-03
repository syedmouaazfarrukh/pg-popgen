# DNA access: `length` and `substr` do not unpack the sequence

* Date: 2026-12-03 · branch `yanis/dna`
* Environment: PostgreSQL 16.15 (Ubuntu 24.04), 2 vCPU, 7 GB RAM, default settings,
  `max_parallel_workers_per_gather = 0`, warm cache.
* Script: `tests/bench_dna.sql` (`psql -X -f tests/bench_dna.sql`)

Value: `dna('1:1-5000000', repeat('ACGT', 1250000))`, stored in a table. Its stored size
is 1,250,016 bytes (2 bits per letter plus a 16-byte header), versus 5,000,012 bytes of
text. Each expression was evaluated 200 times.

| Expression (×200) | Buffers | Execution time | Per call |
|---|---|---|---|
| `length(s)` | 601 | 0.30–0.40 ms | ≈ 0.002 ms |
| `substr(s, '1:2500001-2500010')` | 1,201 | 0.45–0.67 ms | ≈ 0.003 ms |
| `length(s::text)` (unpacks everything) | 32,001 | 2,121 ms | ≈ 10.6 ms |

The value was also built in the query (a MATERIALIZED CTE, never toasted). There,
`length` and `substr` ×200 took 0.5–0.6 ms, and `length(s::text)` took 2,175 ms.

## Reading the plans

* `length(s)`: 3 buffers per call. That is the TOAST index lookup plus the one chunk
  that holds the 16-byte header.
* `substr`: 6 buffers per call. That is two slice fetches (the header, then the 3
  bytes of letters), each with an index lookup. This value has no N, so the N-run
  table is empty and is not read.
* `length(s::text)`: 160 buffers per call. All 1.25 MB of chunks are fetched, and
  5 M letters are decoded and counted.

For this no-N benchmark, the two required functions were about 3,500–5,000 times
faster per call. This is not a general constant-cost claim: substr fetches the
complete N-run table before the requested base bytes, so its work depends on the
number of N runs and the slice length. length reads fixed metadata. These timings
are historical evidence from YANIS's environment; current integration measurements
are recorded separately.
