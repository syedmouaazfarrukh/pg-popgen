# Q5. Compression

* Date: 2026-12-03 · branch `yanis/dna` · PostgreSQL 16.15 · course dataset (3,240 copies)
* Script: `scripts/q5_compression.sql`. Run `PGDATABASE=<db> psql -X -f scripts/q5_compression.sql`
  after `scripts/10_build_sequences.sql`.
* **Status:** the DNA part has been measured. The genotype part (Q5b) is already in the
  script and runs on its own once Mouaaz's `genotype` type and `individual_genotype`
  exist. Its results and the run-length encoding discussion must be added then.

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
sequential scans. It takes 118 ms and reads 12,614 shared buffers. Almost all of them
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

## Q5b. `individual_genotype` — pending the genotype type

To be completed by running the same script. Points to check:

* Compare like with like: one genotype row stands for one individual × chromosome.
  `individual_seq` has two copies for each of those. Report bytes per position
  (`bits_per_position`), not only the totals.
* Run-length encoding wins when values are mostly 0 with few, long runs. Its cost
  grows with the number of runs, not with the length.
* Run-length encoding loses on alternating values (`0101…`): each run costs the
  run-header bytes, against 1 byte per position in text. The script measures
  `all 0`, `ten 1 in 0` and `alternating 01` on 1,000 positions.
