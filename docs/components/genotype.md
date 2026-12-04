# Mouaaz: genotype implementation

For guided study, runnable SQL, examiner questions and change exercises, start
with [Mouaaz's practice guide](../team/mouaaz-practice.md).

This component supplies the genotype type, its operations, direct DNA-to-run
construction, the typed-table population script and Q4. It depends on YANIS's
region/DNA API. It does not supply Luqman's aggregates or Harry's GIN.

## Start with this example

`'1:1-10 00100001?0'::genotype` becomes six runs:
`(0,2), (1,1), (0,4), (1,1), (?,1), (0,1)`.
The internal value is a PostgreSQL varlena header, a 12-byte region, a run count,
and 8 bytes per run (two int32 fields). Unknown has internal code 3.
Adjacent equal runs merge. Lengths are positive and sum exactly to the region
length. Long uniform strings compress well; alternating values can use more
space than text. PostgreSQL's external storage keeps TOAST data uncompressed;
our own representation is already run-length encoded.

## Trace a call

1. PostgreSQL resolves `get(g,103)` to the C function registered in
   `sql/parts/20_genotype.sql`.
2. `PG_GETARG_GENOTYPE_P` fetches an aligned, detoasted representation.
3. For region `2:101-110`, absolute position 103 becomes offset 2.
4. The iterator skips the first run's two positions and finds the next run: 1.
5. The function releases a detoasted copy if one was made, and returns smallint 1.

`PG_FUNCTION_INFO_V1` describes the PostgreSQL calling convention. `Datum` is
PostgreSQL's value carrier; it is not always an integer or pointer of one kind.
`palloc` allocates within PostgreSQL's current memory context. Helpers returning
new objects transfer ownership to the caller's context. Iterators borrow values
and must never outlive them. See `include/genotype.h` for the public contracts.

## Algorithms and their cost

| Operation | Algorithm | Cost after obtaining runs |
|---|---|---|
| input | Validate text, append maximal runs | O(positions) |
| output | Expand each run for display | O(positions) |
| region / length | Read fixed metadata via TOAST slice | No run expansion |
| get | Walk runs to target offset | O(runs visited) |
| substr | Clip intersecting runs to requested interval | O(runs visited) |
| counts | Add each run's length to its category | O(runs) |
| @> | Align two run streams, compare overlapping spans | O(runs visited in both) |
| genotype(c1,c2,ref) | Read three DNA iterators, append/merge values directly | O(DNA positions), O(output runs) storage |

Fetching/detoasting a complete run representation for get/substr/counts/matching
can cost O(total stored runs). It does not expand runs into a per-position array.
Only text I/O expands. A constructor necessarily reads each DNA position, but
never creates an intermediate genotype string or array.

## Defined edge behaviour

- SQL NULL inputs produce NULL (STRICT functions).
- `get` returns NULL for unknown **or out-of-region** positions, matching the DNA
  helper's policy. These two cases can be distinguished by checking the region.
- Slicing outside the region or on a different chromosome raises an error.
- Matching outside the region or across chromosomes returns false, even for an
  all-wildcard pattern. Stored unknown does not match required 0/1/2.
- Empty/reversed regions, bad symbols, overflow and incorrect text lengths fail.
- Counts are four bigint OUT columns `n0,n1,n2,n_unknown`. This follows the four
  categories/example; the handout's three-column typo still needs clarification.
- Constructor regions must agree exactly. An unknown copy always yields ?, even
  if a manually supplied reference is N. If both copies are readable but the
  reference has N at that position, reject it. A reference produced from
  all actual species copies cannot have that inconsistency. This explicit policy
  remains a teaching-team clarification, not a quoted assignment requirement.

## Files and consumers

- `include/genotype.h`: iterator, builder, region/length and exact match helpers.
- `src/genotype.c`: storage, parsing, output, access, slicing, counts, matching.
- `src/genotype_build.c`: conversion using YANIS's DNA iterators.
- `sql/parts/20_genotype.sql`, `30_genotype_build.sql`: SQL registration.
- `scripts/30_build_genotypes.sql`: validate exact copy/reference pairs, then
  atomically replace `individual_genotype`. Species and full region are joined.
- `scripts/q4_missing_data.sql`: sum unknowns and lengths per animal, divide once;
  deterministic ID tie-break, plus group context for interpreting actual results.

Harry should consume `genotype_iter_*` and the operator's exact semantics, not
copy private byte offsets into GIN. Luqman should use the run iterator for distance.
Notify both before changing a public helper signature.

## Explain-back and change exercise

1. Why does SQL position 103 map to offset 2 for a region starting at 101?
2. Explain every field of GenotypeBuilder and why append checks remaining length.
3. Trace the slice `0000011000` over positions 4-8 into `00110`.
4. Trace a stored unknown versus a wildcard and versus required zero.
5. Explain why adding chromosome percentages equally would make Q4 wrong.
6. Change an out-of-region get from NULL to an error: identify C, SQL comment,
   tests and documentation affected before editing. Keep the agreed policy unless
   the team chooses to change it.

Tests include an independent exhaustive text oracle for all three-position values,
all contained intervals and all three-position patterns (24,576 comparisons),
constructor combinations, malformed inputs and stored TOAST values. A separate
Python reference oracle permits **provisional** full-dataset Q4/Q5 checks; it is
not Luqman's aggregate and must never be reported as aggregate/parallel validation.

Course readings: handout pp.2-3, Q4 on p.4; slide PDF pp.5,11-12 (printed 4/15,
9/15,10/15). PostgreSQL API references:
[C functions](https://www.postgresql.org/docs/16/xfunc-c.html) and
[custom types](https://www.postgresql.org/docs/16/xtypes.html).
