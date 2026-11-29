# Architecture and code map

Status: proposed design. File names below describe future implementation files unless explicitly present. No storage layout or index-key scheme is approved merely because it appears here.

The [four-person team guide](team/README.md) refines this map with component-owned headers (`region.h`, `dna.h`, `genotype.h`, `aggregates.h`) behind the umbrella `popgen.h`, and ordered `sql/parts/` fragments assembled into one installation script. It defines proposed owners and interface agreements; implementation remains pending.

## One extension, several responsibilities

The repository is `pg-popgen`; the intended SQL package is `popgen`. A Linux build would normally produce `popgen.so`. The course image and PostgreSQL version must be verified before choosing build details.

![Extension lifecycle from source files to SQL calls.](images/extension-lifecycle.png)

| Planned file | Responsibility |
|---|---|
| `Makefile` | PGXS build/install targets; list object files; wire regression tests |
| `popgen.control` | Version and shared-library location |
| `sql/popgen--1.0.sql` | SQL objects in dependency order |
| `src/popgen.c` | Module declaration, once per shared library |
| `include/popgen.h` | Shared structures, representation contracts, declarations |
| `src/genomic_region.c` | Input/output, coordinates, comparisons and containment |
| `src/dna.c` | DNA representation, validation, input/output, constructor, length, slice |
| `src/genotype.c` | Run representation, validation, access, slicing, counts, matching |
| `src/reference.c` | Transition/combine/final/serialize/deserialize for reference |
| `src/genotype_build.c` | Two DNA copies plus reference to genotype runs |
| `src/genetic_distance.c` | Run-based distance and its aggregate support functions |
| `src/genotype_gin.c` | Operator-class support for genotype pattern search |

Separate input/output routines convert between SQL-visible text and internal representation. Converting to text deliberately expands the value for display; required computational operations must obey the handout's no-expansion rules.

## Follow one future call

```mermaid
sequenceDiagram
    participant U as SQL user
    participant P as PostgreSQL backend
    participant R as Region input function
    participant F as C start function
    U->>P: SELECT start('2:1000-2000'::genomic_region)
    P->>R: Parse and validate region text
    R-->>P: Internal region value
    P->>F: Call registered C implementation
    F-->>P: Integer 1000
    P-->>U: Result row
```

This is a logical trace; PostgreSQL may evaluate constant expressions during planning. The code runs in the server process. SQL registers the connection to C; it does not compile the source.

## Representation decisions

### Region
A chromosome number, start, and end. The proposed starting design is a fixed-size C structure with integer fields. Validate positive positions, start ≤ end, parsing boundaries, and arithmetic overflow. Define chromosome validation explicitly. A region alone does not identify a species.

### DNA
A region plus compact encoded letters. Handle A/C/G/T/N, not just four letters. Two bits alone cannot distinguish five symbols without an additional mechanism. Compare a packed three-bit representation with a two-bit base representation plus missing-value information before deciding.

Length should come from metadata. A small substring should access the required data rather than decode the whole chromosome. PostgreSQL's variable-length storage and TOAST access matter: “we only loop over ten letters” does not by itself prove we avoided fetching or decompressing a whole value. Test real stored values as well as constructed values. No arbitrary tiny limit; PostgreSQL and integer/allocator limits still apply.

### Genotype
A region and runs of (value, length). Keep runs positive, merge adjacent equal values, and require the total run length to match the region. Use run traversal for get, slice, counts, matching and distance. A straightforward expanded implementation may exist only as a small-data test oracle.

### Aggregates
Reference state counts A/C/G/T per position and validates a common region. Ignore N when readable letters exist; break ties A then C then G then T.

Distance state stores the sum of absolute differences and the number of jointly known positions. Combine sums and counts; divide once at the end. Averaging per-chromosome distances equally would be wrong when known-position counts differ.

For C `internal` states, implement transition, combine, final, serialization and deserialization. Allocate state in the aggregate memory context. Serialized states must contain data, not process-local pointer addresses. Declare parallel safety truthfully and verify worker execution.

### GIN
Design keys and query extraction to produce candidate rows for anchored `@>`. Recheck candidates when keys cannot prove the full condition. False positives can be removed by recheck; false negatives are unacceptable.

A scheme storing only nonzero mutations needs a deliberate strategy for patterns containing only 0 and ?, including all-wildcard patterns and region containment. Never silently return an empty candidate list for such a pattern. An index is not guaranteed to help an unselective query; Q1 is the required measured speedup case.

## Metadata and joins

Types carry chromosome coordinates, not species identity. Join through `individual` when grouping references, matching chromosome copies, comparing animals, and filtering wolves. Coordinates on two different species do not make those sequences biologically comparable.

The final operational schema must preserve the course names: `species`, `individual`, `raw_seq`, `individual_seq`, `reference_seq`, `individual_genotype`.

## Decisions not yet made

Storage packing, final counts return signature, index-key encoding, PostgreSQL target version, internal-state serialization layout, and empty-aggregate behaviour are tracked in [PROGRESS](../PROGRESS.md). Resolve them with examples, tests and the handout; do not let generated code decide them silently.

## 🔌 Connections needed

The course PostgreSQL image/version is needed before compiling or validating storage and aggregate API choices. No running service is required to review this design.
