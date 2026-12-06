# Q5. Compression

* Date: 2026-12-03 · branch `yanis/dna` · PostgreSQL 16.15 · course dataset (3,240 copies)
* Script: `scripts/q5_compression.sql`. Run `PGDATABASE=<db> psql -X -f scripts/q5_compression.sql`
  after `scripts/10_build_sequences.sql`.
* **Updated 2026-12-06:** both DNA and genotype measurements pass on the full
  implementation. The DNA table below retains its historical provenance; current
  results and plans are in [final Q5 log](2026-12-06-final/q5_compression.txt).

## Method

* *stored* = `sum(pg_column_size(seq))`: bytes PostgreSQL keeps for each value. For a
  value stored out of line, this is its size in the TOAST table, without the 18-byte
  pointer left in the row.
* *text* = `sum(octet_length(seq::text))`: the text form `'1:1-40000 ACGT…'`.
* *raw text column* = `sum(pg_column_size(raw_seq.letters))`: what an ordinary `text`
  column stores for the same letters. PostgreSQL compresses it with pglz, so it is
  smaller than the text form.

## Q5a. `individual_seq` (dna)

```sql
SELECT s.name, count(*), sum(length(q.seq)),
       sum(pg_column_size(q.seq)), sum(octet_length(q.seq::text))
FROM individual_seq q JOIN individual i ON i.id = q.ind_id JOIN species s ON s.id = i.species
GROUP BY s.id, s.name;
```

| species | copies | letters | dna stored | text form | text / stored | bits per letter | raw `text` column (pglz) |
|---|---|---|---|---|---|---|---|
| wolf | 1800 | 54,000,000 | 13 MB | 52 MB | 3.82 | 2.092 | 19 MB |
| fox | 480 | 19,200,000 | 4854 kB | 18 MB | 3.86 | 2.071 | 6761 kB |
| jackal | 960 | 13,440,000 | 3417 kB | 13 MB | 3.84 | 2.083 | 4912 kB |

Where the bytes go: 2 bits per letter, plus 8 bytes per N run (16–42 runs per copy,
3–4 % of the stored bytes), plus a 16-byte header. The result is 2.07–2.09 bits per
letter, against 8 bits in the text form and about 2.8 bits in the pglz-compressed text
column.

Plan (`EXPLAIN (ANALYZE, BUFFERS)`): a HashAggregate over a Hash Join of the two
sequential scans. The historical run took 118 ms and reported 12,614 shared-buffer accesses;
consult the raw plan for hit/read counters, not a physical-read assumption. Almost all of them
are TOAST chunks, because `seq::text` has to fetch and decode every value. No index is
used, and none would help: the query reads every row.

### When the DNA packing loses

| 1,000 letters | stored | text |
|---|---|---|
| no N | 270 B | 1009 B |
| one run of 100 N | 278 B | 1009 B |
| every second letter N | 4270 B | 1009 B |
| all N | 278 B | 1009 B |

Each separate run of N costs 8 bytes. Isolated, scattered N therefore make the value
larger than the text form. Long runs of N (unread chromosome ends, which is the
pattern in this dataset) cost almost nothing.

## Q5b. `individual_genotype` — final integrated result

Fresh local PG16.16 run on 2026-12-06:

| Species | Rows | Positions | Stored | Text form | Text / stored |
|---|---:|---:|---:|---:|---:|
| wolf | 900 | 27,000,000 | 3135 kB | 26 MB | 8.4 |
| fox | 240 | 9,600,000 | 1011 kB | 9377 kB | 9.3 |
| jackal | 480 | 6,720,000 | 723 kB | 6567 kB | 9.1 |

The full-table aggregation uses sequential scans/hash join and HashAggregate;
GIN cannot avoid reading rows when measuring all values. The measured plan took
5.644 ms in this run. DNA's corresponding plan took 71.605 ms. Timings vary.
DNA has two copies per animal/chromosome; genotype has one row. Each representation
is compared to its own text form, not to the other's total bytes.

Run-length encoding wins for long equal stretches: 1,000 zeros take 28 stored
bytes versus 1,009 text-form bytes. Ten isolated ones among zeros take 180 bytes.
Alternating 0/1 takes 8,020 bytes versus 1,009 text bytes: each one-position run
needs two int32 fields. PostgreSQL TOAST can further affect stored values, so
these direct-value examples and table measurements must be labelled separately.

[SQL](../scripts/q5_compression.sql) · [Raw current plan/results](2026-12-06-final/q5_compression.txt)
