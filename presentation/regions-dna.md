# Presentation section: `genomic_region` and `dna` (YANIS)

These are the slides for the region/DNA part of the team deck: 6 slides, about 5
minutes. All numbers come from `results/dna-access.md` and `results/q5-compression.md`.
None are estimates. Speaker notes are under each slide.

---

## Slide 1 — Two types, one coordinate system

| | `genomic_region` | `dna` |
|---|---|---|
| Text form | `'2:1000-2000'`, `'2:7'` | `'2:1001-1007 GATTACA'` |
| Stored as | 3 × int32, fixed 12 bytes | header + N runs + 2 bits per letter |
| Operations | `chrom`, `start`, `"end"`, `&&`, `@>`, `<@`, `=` | `dna(region, text)`, `region`, `length`, `substr` |

* Positions are 1-based, and **both ends are included**: `2:100-110` has 11 positions.
* `'2:7'` is the same value as `'2:7-7'`.
* Invalid input raises an error: start > end, position 0, a bad letter, a wrong length.

> Notes: every other type of the extension reuses this region (a genotype is a region
> plus runs). Regions do not carry the species: the queries join through `individual`.

---

## Slide 2 — Region operators: inclusive ends and the same chromosome

```c
static inline bool region_overlaps(const GenomicRegion *a, const GenomicRegion *b)
{   return a->chrom == b->chrom && a->start <= b->end && b->start <= a->end; }

static inline bool region_contains(const GenomicRegion *a, const GenomicRegion *b)
{   return a->chrom == b->chrom && a->start <= b->start && b->end <= a->end; }
```

* `'2:1-10' && '2:10-20'` → **true** (a shared endpoint counts).
* `'2:1-10' && '3:1-10'` → **false** (another chromosome).
* We also added btree and hash operator classes, so regions can be used in
  `ORDER BY`, `GROUP BY` and hash joins.

> Notes: `<=` rather than `<` is what makes the ends inclusive. Containment and
> overlap are the same test with the inequalities rearranged.

---

## Slide 3 — DNA layout: 2 bits per letter, N on the side

```
| varlena | chrom | start | end | nnruns | (off,len) × nnruns | 2-bit letters |
    4 B      4 B     4 B    4 B    4 B         8 B each            ceil(n/4) B
```

* A=00, C=01, G=10, T=11, four letters per byte.
* **N needs a 5th symbol.** A 3rd bit would cost +50 % on every letter. Instead we keep
  a sorted list of N runs. In the data, N is 1.6 % of the letters, in about 34 runs
  per copy, so the list costs 3–4 % of the bytes.
* The encoding is canonical (N positions and unused bits are 0), so `dna = dna` is a
  plain `memcmp`.

> Notes: the position of a letter is computable from its offset (`byte = i/4`,
> `bits = 2·(i%4)`). That is what makes slicing possible: no letter's place depends
> on how many N come before it.

---

## Slide 4 — `length` and `substr` read only a few bytes

```c
struct varlena *v = PG_DETOAST_DATUM_SLICE(datum, off, len);   /* never PG_DETOAST_DATUM */
```

* `STORAGE = external`: big values go to TOAST **uncompressed**, so PostgreSQL can
  fetch just the chunks covering a byte range.
* `length` reads the 16-byte header. `substr` reads the header, the N-run table and
  the bytes of the slice. Those bytes are shifted by `2·(offset % 4)` bits so that the
  slice starts at 0.

| ×200 on a stored 5,000,000-letter value | buffers | time |
|---|---|---|
| `length(s)` | 601 | 0.3–0.4 ms |
| 10-letter `substr` | 1,201 | 0.45–0.67 ms |
| `length(s::text)` | 32,001 | 2,121 ms |

> Notes: 3 buffers per `length` call (TOAST index + 1 chunk) against 160 for the full
> text. A loop over 10 letters is not enough: if the function starts with a full
> detoast, the whole value has already been fetched. The buffer counts prove we do
> not do that.

---

## Slide 5 — Loading the dataset

```sql
INSERT INTO individual_seq (ind_id, copy, seq)
SELECT r.ind_id, r.copy, dna(s.chromosomes[r.chrom]::genomic_region, r.letters)
FROM raw_seq r JOIN individual i ON i.id = r.ind_id JOIN species s ON s.id = i.species;
```

* 3,240 rows: two copies of every chromosome of every animal, checked by the script.
* A sequence of the wrong length is rejected by `dna()`:
  `dna region 1:1-40000 has 40000 positions but 39999 letters were given`.

---

## Slide 6 — Q5: how big is the DNA?

| species | text form | `text` column (pglz) | our `dna` | bits per letter |
|---|---|---|---|---|
| wolf | 52 MB | 19 MB | **13 MB** | 2.09 |
| fox | 18 MB | 6761 kB | **4854 kB** | 2.07 |
| jackal | 13 MB | 4912 kB | **3417 kB** | 2.08 |

* About 3.8× smaller than the text form and 1.4× smaller than PostgreSQL's own
  compression, while keeping random access, which pglz does not have.
* **When it loses**: isolated N cost 8 bytes each. A 1,000-letter sequence with one
  letter in two being N takes 4,270 B, against 1,009 B in text.
* Genotype half of Q5 (run-length encoding): see Mouaaz's slides.

> Notes: long runs of N (unread chromosome ends, as in this dataset) cost 8 bytes per
> run whatever their length. The worst case is many short runs. That is the same
> trade-off as the genotype run-length encoding.
