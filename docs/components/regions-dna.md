# Component: `genomic_region` and `dna` (owner: YANIS)

Status: **implemented and tested** on PostgreSQL 16.15 (Ubuntu 24.04, x86-64). The
course image version is still to be confirmed (PROGRESS D04). The code builds on
PostgreSQL 13 or later: `varatt.h` is included only from version 16.

| File | Content |
|---|---|
| `include/region.h` | `GenomicRegion` struct, inline predicates, parse/format helpers |
| `src/genomic_region.c` | I/O, constructor, accessors, operators, btree and hash support |
| `include/dna.h` | `Dna` layout, letter codes, reader, iterator and builder API |
| `src/dna.c` | I/O, `dna(region, text)`, `region`, `length`, `substr`, `get`, `=` |
| `sql/parts/00_regions.sql`, `sql/parts/10_dna.sql` | SQL registration |
| `tests/sql/{regions,dna}.sql`, `tests/expected/*.out` | `make installcheck` regression tests |
| `tests/bench_dna.sql` | the handout's "no full unpack" demonstration |
| `scripts/10_build_sequences.sql` | fills `individual_seq` from `raw_seq` |
| `scripts/q5_compression.sql` | Q5 (DNA part now, genotype part once the type exists) |

Bootstrap wiring for Harry to take over: `Makefile`, `popgen.control` and `src/popgen.c`
(the one `PG_MODULE_MAGIC`) exist so this part can be built. To add a component,
append its object to `OBJS`, its SQL part to `SQL_PARTS` (in order) and its test to
`REGRESS`.

## SQL interface

```sql
'2:1000-2000'::genomic_region      -- chromosome 2, positions 1000..2000, both included
'2:7'::genomic_region              -- = '2:7-7'; printed back as '2:7'
genomic_region(2, 1000, 2000)      -- constructor
chrom(r), start(r), "end"(r)       -- int
length(r)                          -- end - start + 1
r1 && r2   r1 @> r2   r1 <@ r2   r1 = r2   r1 <> r2   <  <=  >  >=   (btree + hash opclasses)

'2:1001-1007 GATTACA'::dna         -- input case-insensitive, output upper case
dna('2:1-7', 'GATTACA')            -- error if not exactly one letter per position
region(d), length(d)               -- read the 16-byte header only
substr(d, '2:1002-1004')           -- '2:1002-1004 ATT'; error if not inside the region
get(d, pos)                        -- one letter as text, NULL outside the region
d1 = d2, d1 <> d2                  -- same region and same letters
```

Errors: start > end, position or chromosome 0, negative or overflowing numbers,
garbage text, a letter other than A/C/G/T/N, a wrong number of letters, a slice
outside the value. Every message names the offending value.

## Representation

**Region**: 3 × int32 = 12 bytes, fixed length, passed by reference. There is no varlena
header because every value has the same size.

**DNA** (varlena, `STORAGE = external`):

```
| varlena hdr | chrom | start | end | nnruns | N runs: (off,len) x nnruns | bases: 2 bits/letter |
     4 B        4 B     4 B     4 B    4 B        8 B each                    ceil(len/4) B
```

* A=0, C=1, G=2, T=3 are packed four per byte. Offset *i* is in byte *i/4*, bits 2(*i*%4).
* N cannot fit in 2 bits, so it is stored as a sorted list of maximal runs `(off, len)`.
  The base bits under an N are 0. N is rare in the course data: 1.6 % of the letters
  and about 34 runs per chromosome copy, so the run list costs 3–4 % of the bytes.
  A third bit per letter would cost 50 % more on every letter.
* The encoding is canonical: there is only one byte string per sequence. So `=` is a
  `memcmp`, and Luqman can compare two reference builds directly in Q3.
* Why `STORAGE = external`: a 30,000-letter chromosome takes about 7.5 kB, which is
  above the 2 kB TOAST threshold, so it is stored out of line. *External* means
  "out of line, never compressed". A pglz-compressed value would have to be
  decompressed from its first byte to reach any slice. The 2-bit packing already
  removes most of the redundancy that pglz could find.

### Why `length` and `substr` do not unpack the sequence

They never call `PG_DETOAST_DATUM` (full fetch). They call `PG_DETOAST_DATUM_SLICE`, which
for an uncompressed out-of-line value reads only the TOAST chunks that cover the
requested bytes:

* `length` / `region`: bytes 0–15 (the header).
* `substr(d, r)`: the header, the N-run table (`8 × nnruns` bytes; it is small, so it is
  read whole and searched by binary search), then only the bytes holding positions of
  `r`. Those bytes are copied with a 2-bit shift so that the slice starts at offset 0.

Measured (see `results/dna-access.md`): on a stored 5,000,000-letter value, each
`length` call reads 3 buffers and takes about 0.002 ms. Each 10-letter `substr` reads 6
buffers and takes about 0.003 ms. `length(s::text)` reads 160 buffers and takes about
10.6 ms per call.

## API for the other modules (`#include "dna.h"`)

Contract: offsets are **0-based relative to `start`**; `const Dna *` must be fully
detoasted (`PG_GETARG_DNA_P`); every returned `Dna *` is a new `palloc` in the current
memory context, owned by the caller.

| Helper | Use |
|---|---|
| `DNA_A..DNA_T` (0..3), `DNA_N` (4), `dna_code_letter[]` | letter codes |
| `dna_region(d, &r)`, `dna_length(d)` | metadata |
| `DnaIter it; dna_iter_init(&it, d); c = dna_iter_next(&it);` | sequential read, O(1) per letter, no allocation (genotype construction, reference counting) |
| `dna_decode(d, from, n, out)` | decode `n` codes into a `uint8` buffer |
| `dna_code_at(d, off)` | one code, O(log nnruns) |
| `dna_from_codes(&r, codes)` | builder from one code (0..4) per position (reference final function) |
| `dna_fetch_slice(datum, &r)` | slice of a possibly-toasted Datum without a full fetch |
| `region_parse`, `region_append`, `region_to_cstring`, `region_check_inside`, `region_contains`, `region_overlaps`, `region_length` | for `genotype_in/out` and `substr(genotype, region)` |

Example (Mouaaz, `genotype(c1, c2, ref)`):

```c
Dna *c1 = PG_GETARG_DNA_P(0), *c2 = PG_GETARG_DNA_P(1), *ref = PG_GETARG_DNA_P(2);
GenomicRegion r1, r2, rr;
DnaIter i1, i2, ir;
dna_region(c1, &r1); dna_region(c2, &r2); dna_region(ref, &rr);
if (!region_equals(&r1, &rr) || !region_equals(&r2, &rr)) ereport(ERROR, ...);
dna_iter_init(&i1, c1); dna_iter_init(&i2, c2); dna_iter_init(&ir, ref);
for (int32 k = 0; k < dna_length(ref); k++) {
    int a = dna_iter_next(&i1), b = dna_iter_next(&i2), x = dna_iter_next(&ir);
    /* a == DNA_N || b == DNA_N -> '?', else (a != x) + (b != x) */
}
```

## Tests

`make installcheck` runs `regions` and `dna`. They cover the handout examples, singleton
and boundary cases, chromosome-aware comparisons, ordering and grouping, every error
case, an oracle check of 5,060 random slices (every 2-bit alignment, through N runs)
against plain `substr(text)`, round trips, and a stored 5 M-letter value.
`check.sql` from the course gives PASS on all 12 region/DNA checks.

## Teach-back answers

* **What does the pointer point to?** To a varlena copied into the function's memory
  context (`PG_GETARG_DNA_P` detoasts it if needed). It is freed when the
  per-call/per-tuple context is reset. Persistent data (aggregate states) must be
  copied into the aggregate context.
* **How is N represented, and why does it suit slicing?** As a sorted run list
  outside the bit array. Every letter's bits stay at a computable position, and a
  slice only clips the runs that overlap it.
* **Why can a 10-letter loop still hide a full fetch?** Because `PG_GETARG_DNA_P`
  (or a compressed TOAST value) brings in the whole value before the loop starts.
  Only `PG_DETOAST_DATUM_SLICE` on an uncompressed external value avoids it.
  The 160 versus 6 buffers above show the difference.
* **Which SQL connects the call to C?** `CREATE FUNCTION substr(dna, genomic_region) ...
  AS 'MODULE_PATHNAME', 'dna_substr' LANGUAGE C`. `MODULE_PATHNAME` becomes
  `$libdir/popgen` from `popgen.control`.

## Known limits

* `substr` reads the whole N-run table: about 300 bytes here. This is O(nnruns), not
  O(1). A pathological sequence with many isolated N would have a large table.
* The worst case for storage is an isolated N every other letter: 8 bytes per N
  against 1 byte in text (shown in Q5).
* Regions do not carry the species; joins through `individual` must ensure it.
* `get(dna, pos)` returns NULL outside the region. `substr` raises an error instead,
  because the handout requires that the slice lie inside.
