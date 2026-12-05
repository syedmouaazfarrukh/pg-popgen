# Mouaaz's genotype learning and practice guide

For a short function-by-function companion, open [the genotype.c HTML guide](genotype-code-guide.html) locally. Each function has an example and expandable source-line explanations.


Your goal is to explain a function's input, output, algorithm, edge cases and
tests, then identify what must change for a new requirement. You do not need to
memorise the files. You do need to recognise the important C and PostgreSQL
constructs and trace them on a small example.

This guide follows the current `integrate` implementation. It also applies to
your `mouaaz/genotype` implementation; the complete component test runner lives
on `integrate`. None of the exercises require Luqman's aggregate or Harry's GIN.

Start with the [teacher-to-code reference map](course-alignment.md) to connect
each implementation decision to the exact slides/labs. Its Q4 plan-reading
exercise follows Lab 2 and its short defence distinguishes requirements from
our design choices. The unknown-copy precedence correction is on `integrate`;
use that branch for the current behaviour described here.

## 1. What your part does

For each animal and chromosome, you take two DNA copies and a reference. At
each position, count how many copies differ from the reference: 0, 1 or 2.
If either copy is unreadable (`N`), the genotype is unknown (`?`). These are counts of
differences, not the actual DNA letters and not a diagnosis.

| Reference | Copy 1 | Copy 2 | Result |
|---|---|---|---|
| A | A | A | 0 |
| A | A | G | 1 |
| A | G | T | 2 |
| A | A | N | ? |

The two differing copies do not have to equal each other to produce 2. Genotypes
lose information: from 2 alone you cannot recover the original letters.

```mermaid
flowchart TD
  A["YANIS: DNA copies 1 and 2"] --> C["Your constructor: compare each position"]
  B["Luqman: reference DNA — pending"] --> C
  C --> D["Your builder: merge equal neighbouring values into runs"]
  D --> E["genotype value: region + runs"]
  E --> F["Your operations: get / substr / counts / anchored matching"]
  F --> G["Your Q4: unknown positions / all positions per animal"]
  E --> H["Luqman distance and Harry GIN consume your run API"]
```

For practice we supply a tiny reference by hand. That tests your constructor;
it does not test the reference aggregate.

## 2. Learn the files in this order

| Read | What you should be able to explain |
|---|---|
| [presentation notes](../../presentation/genotype.md) | The two-minute story of your contribution |
| [genotype.h](../../include/genotype.h) | The data structures, iterator and shared contracts |
| [genotype_build.c](../../src/genotype_build.c) | Three DNA streams become genotype runs |
| [genotype.c](../../src/genotype.c) | Builder, input/output, get, counts, slicing, matching |
| [20_genotype.sql](../../sql/parts/20_genotype.sql) and [30_genotype_build.sql](../../sql/parts/30_genotype_build.sql) | How SQL calls your C functions |
| [30_build_genotypes.sql](../../scripts/30_build_genotypes.sql) | How copies and references are paired and validated |
| [q4_missing_data.sql](../../scripts/q4_missing_data.sql) | Weighted missing-data fraction and interpretation |
| [genotype tests](../../tests/sql/genotype.sql) and [constructor tests](../../tests/sql/genotype_build.sql) | How the behaviour is checked independently |

Course reading: sibling `Project/Database Project_ Genomic Data Types, Indexing,
and Analysis.pdf`, pages 2–3 for genotype, page 4 for Q4. In
`Project/slides_project.pdf`, read PDF pages 5, 11–12 (printed 4/15, 9/15,
10/15). See the [team reference map](README.md) for all owners' readings.

## 3. Understand one value completely

Use `'2:101-110 00100001?0'::genotype` throughout this lesson.

| Absolute position | 101 | 102 | 103 | 104 | 105 | 106 | 107 | 108 | 109 | 110 |
|---|---|---|---|---|---|---|---|---|---|---|
| Value | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 1 | ? | 0 |

Its runs are `(0,2), (1,1), (0,4), (1,1), (?,1), (0,1)`.
Each pair means **value, number of consecutive positions**. Internally `?` is 3.

The C value contains a variable-length header, a region, the number of runs,
and the run array. Every run has positive length; adjacent equal runs merge;
the total run length must equal `end - start + 1`. These are invariants: rules
that every valid constructed value must obey.

**Trace `get(g,103)`:** SQL registration maps it to `genotype_get`. The C wrapper
obtains a usable genotype pointer, checks the region, and changes absolute 103
to relative offset `103 - 101 = 2`. The first run covers offsets 0–1, so it is
skipped. The second covers offset 2, so the result is 1. At position 109 the
stored value is unknown, so the result is SQL NULL. At position 100 the result
is also NULL under our current policy.

**Trace `counts(g)`:** add run lengths into four counters. The result is
`n0=7, n1=2, n2=0, n_unknown=1`. Counting runs instead of their lengths would
give the wrong answer.

**Trace a slice:** `substr(g,'2:103-108')` gives `2:103-108 100001`. Internally
the requested range is offsets `[2,8)`. For each run, calculate
`left=max(from,offset)` and `right=min(until,offset+length)`. Keep it only when
`left < right`, and append length `right-left`.

**Trace matching:** `g @> '2:103-108 1????1'` is true. Both specified positions
have value 1. Pattern `?` accepts any stored value. Stored `?` does not satisfy
a required 0, 1 or 2. Coordinates matter: this is not a search for a substring
anywhere on the chromosome. An outside or wrong-chromosome pattern is false,
even when all its symbols are wildcards.

## 4. Run the tests yourself

Open Docker Desktop. In a terminal, use the repository and `integrate` branch:

```sh
cd '/Users/mouaazfarrukh/Documents/Study/SEM - 1/INFO-H417 - Database systems architecture/pg-popgen'
git status --short --branch
# If there are edits, preserve them before switching branches.
git switch integrate
docker compose -p pg-popgen-integration up -d --build --wait
docker compose -p pg-popgen-integration exec -T db sh /work/scripts/test_components.sh
```

Expected: five regression suites pass (`regions`, `dna`, `dna_toast`,
`genotype`, `genotype_build`), followed by successful fixture/rejection checks
and `Component checks passed`. Some regression queries deliberately cause
errors; their expected error output is part of the regression comparison.

This runner rebuilds and installs current code and recreates the disposable
`contrib_regression` database. Use only this isolated project. It checks the
available components, not the missing aggregates/index or full project.

Next open an interactive session:

```sh
docker compose -p pg-popgen-integration exec db \
  psql -X -U postgres -d contrib_regression
```

In psql:

```sql
\pset null '[NULL]'
SELECT get('2:101-110 00100001?0'::genotype,103);
SELECT * FROM counts('2:101-110 00100001?0'::genotype);
```

Work through [the SQL lab](mouaaz-practice.sql) **one SELECT at a time**.
Write your prediction first, execute it, then explain any difference. To run
the entire lab in a fresh session after predicting all answers:

```sh
docker compose -p pg-popgen-integration exec -T db \
  psql -X -U postgres -d contrib_regression \
  -f /work/docs/team/mouaaz-practice.sql
```

The lab uses temporary tables, so it leaves no permanent practice data. In
interactive psql, `\q` exits. Before rerunning the component runner, exit all
open `contrib_regression` psql sessions because it recreates that database.
After C changes, rerun the build/test command and
start a fresh psql session to use the rebuilt shared library. Editing C alone
does not update the running function. SQL registration changes are installed
into a new regression database by this runner.

When finished:

```sh
docker compose -p pg-popgen-integration stop
```

If a test fails: read the first failure, identify its input and expected
behaviour, reproduce the smallest case, then trace the responsible function.
Do not replace expected output merely to make a failure disappear. A useful
bug report includes the query, expected/actual output, branch and commit.

## 5. Practise changing the code in small steps

After saving unrelated edits, create a practice branch from `integrate`:

```sh
git switch -c mouaaz/practice-genotype
```

These are exercises, not changes to the team's agreed implementation. Keep
deliberate bugs and policy experiments out of `integrate` and `main`.

| Exercise | Your task | Evidence that you understand it |
|---|---|---|
| 1. Trace the constructor | Use reference `ACGTAC`, copies `ACGTAC` / `ATGTNC`. Write the six comparisons and append operations. | Result `0100?0`; explain how consecutive zeros merge. |
| 2. Boundary tests | Add cases for first/last positions and immediately outside a region starting at 101. | Predict 0, 0, NULL, NULL for our example, and locate the responsible checks. |
| 3. Break counting intentionally | Temporarily change `sums[value] += length` to `sums[value]++`. Predict a failing input before running it. | Explain why `00000` should count five zeros, not one. Undo your exact edit afterward. |
| 4. Slice a partial run | Trace `0000011000` over positions 4–8 using left/right calculations. | Result `00110`; explain why inclusive coordinates need the `+1` in `until`. |
| 5. Change a policy | On the practice branch, make outside-region `get` raise an error. | Change the C boundary branch, SQL comment, tests and docs. Unknown inside the region still returns NULL. Explain the disagreement this creates with DNA's policy. |
| 6. Break wildcard logic intentionally | Make stored unknown satisfy required zero, then design the smallest query that exposes it. | Stored `?` against pattern `0` must be false. Explain the consequence for GIN rechecks. Undo the edit. |
| 7. Extend Q4 output | Add a displayed percentage while preserving ranking by the unrounded fraction. | Fraction 0.5 displays as 50%; ordering and deterministic ID tie-break stay correct. |
| 8. Plan a larger change | Describe supporting a new genotype category without implementing it. | Identify parsing/output, code 3 already used by unknown, counters, validation, SQL return shape, constructor semantics, consumers and tests. |

For any genuine behaviour change, write the expected result first. Review
regression expected-output changes yourself. After each exercise restore the
agreed behaviour and rerun checks. Do not blindly discard the whole working
tree; undo only your known practice edits.

## 6. Questions an examiner could ask

These are preparation questions, not a prediction of the instructor's exact exam.
Try answering aloud before reading the answer column.

| Question | What a good answer includes |
|---|---|
| What does genotype 2 mean? | Both copies differ from the reference. They need not differ from each other. |
| Why runs? Is this always smaller? | Long repeated values need few runs; alternating values need many and can exceed text size. Measure stored sizes. |
| What are your invariants? | Positive lengths, valid codes, maximal adjacent runs, total coverage equals the valid region. |
| Why store region metadata? | Values have chromosome and absolute positions; matching and slicing must respect them. |
| Is `?` equivalent to NULL? | A genotype containing `?` is a non-NULL object. `get` exposes an unknown position as SQL NULL. A pattern `?` is a wildcard. |
| Why is 103 offset 2? | Subtract the region start 101; C offsets start at zero. |
| Why use `right-left` for slices? | Internal intervals have an exclusive end; conversion from inclusive coordinates adds one. |
| How does matching avoid expanding runs? | Compare equal-value overlapping spans, advance by the smaller remaining span, advance exhausted cursors. |
| What is the constructor formula? | For readable inputs `(ac != rc) + (bc != rc)`; in C each comparison contributes 0 or 1. A missing copy produces unknown. |
| What if reference is N? | An unknown copy still produces ?. If both copies are readable, we reject the inconsistent reference. That case cannot arise from the actual species-reference pipeline; the rejection is our explicit policy, still needing course clarification. |
| Why return four counts? | Four categories, and the course example uses four. The handout's wording says three; clarification is pending. |
| How do other teammates use your code? | DNA iterators come from YANIS; Luqman/Harry consume our run API. Coordinate/wildcard changes affect distance/index correctness. |
| Is `@>` already an index? | No. It is an exact truth predicate. Harry's GIN must find candidates without missing real matches and use appropriate rechecking. |
| Why not average chromosome missing percentages? | Chromosomes can have different lengths. Sum unknown positions and total positions, then divide once. |
| Why cast to numeric in Q4? | Preserve the fractional result explicitly; `NULLIF` protects a zero denominator. Do not claim the existing sum types necessarily perform integer division. |
| What does LATERAL do here? | `counts(g.gt)` is evaluated using the current genotype row; its four columns join that row. |
| Why pair by species and full region? | A reference belongs to a species; chromosome number alone does not ensure the same interval. Validate missing/duplicate rows before replacement. |
| What happens if building one row fails? | The replacement is inside a transaction, so the truncate/inserts roll back. Index creation and ANALYZE occur after that transaction. |
| What makes your tests convincing? | Hand-derived examples, malformed/boundary cases, long stored values and a separate simple text oracle. Expected results do not call the same C algorithm. |
| What have you not validated yet? | Full pipeline with real aggregates, GIN/Q1, parallel aggregate behaviour, and supplied course image. Past provisional results are labelled. |

## 7. Explain the actual C and SQL words

| Construct | Explain it in this code |
|---|---|
| `Genotype *g` / `g->nruns` | A pointer to a genotype / access a field through that pointer. |
| `&builder` | Address of the local builder, so helper functions can update it. |
| `const Genotype *g` | Code cannot modify the pointed-to value through this pointer. It does not allocate or copy it. |
| `static inline` | A helper defined locally per translation unit; compiler may inline it, but inlining is not guaranteed. |
| `extern` | Declares a function supplied elsewhere, so another C file can call it. |
| `int32`, `int64`, `Size` | Fixed-width signed fields/counters; allocation sizes use PostgreSQL's size type. |
| `FLEXIBLE_ARRAY_MEMBER` | Runs occupy variable space after the fixed header; allocation must include them. |
| `offsetof`, `sizeof` | Find header-to-runs offset / byte size of a type or object; avoid magic byte offsets. |
| `palloc`, `palloc0`, `repalloc`, `pfree` | PostgreSQL memory-context allocation, zeroed allocation, resizing and freeing. |
| `SET_VARSIZE` | Set the total size recorded in the variable-length object's header. |
| `Datum`, `PG_GETARG_*`, `PG_RETURN_*` | PostgreSQL's generic value carrier and typed argument/return adapters. |
| `PG_FUNCTION_INFO_V1` | Exposes metadata for PostgreSQL's version-1 C calling convention. |
| `PG_DETOAST_DATUM` | Obtain a usable full representation when PostgreSQL storage may use an external or alternative form. |
| `PG_DETOAST_DATUM_SLICE` | Fetch only a payload slice; region/length need the fixed region metadata. |
| `PG_FREE_IF_COPY` | Free a detoasted argument copy if one was made, without freeing the original argument. |
| Iterator borrows input | Its source pointer must stay valid; the iterator does not own/copy the genotype. |
| `ereport(ERROR, ...)` | Raise a PostgreSQL error with details, rather than returning an invalid value. |
| `CHECK_FOR_INTERRUPTS()` | Let long C loops respond to cancellation and other pending interrupts. |
| `TupleDesc`, `heap_form_tuple` | Describe and form the four-column composite return value of counts. |
| `STRICT` | SQL NULL argument makes the SQL function return NULL without calling its C body. |
| `IMMUTABLE` | Same arguments always give the same result; allows planner assumptions. |
| `PARALLEL SAFE` | Declares suitability for parallel workers; does not force parallel execution or prove aggregate correctness. |
| `MODULE_PATHNAME` | Extension installation substitutes the shared-library path used by SQL registration. |

For API details, consult PostgreSQL's [C-function documentation](https://www.postgresql.org/docs/16/xfunc-c.html)
and [CREATE FUNCTION documentation](https://www.postgresql.org/docs/16/sql-createfunction.html).
Then point to the actual use in this repository rather than reciting a definition.

## 8. Four practice sessions

1. **Meaning and SQL, 45 minutes:** draw the ten-position example, predict lab
   outputs, run them. Explain 0/1/2/? without looking at notes.
2. **Representation and C, 60 minutes:** draw the structures; trace constructor,
   builder, get and counts. Explain pointers, memory ownership and SQL registration.
3. **Algorithms and changes, 60 minutes:** trace slicing and both matching
   cursors; do one intentional bug exercise and one policy-change exercise.
4. **Q4 and mock viva, 45 minutes:** explain weighting, run tests, give a
   two-minute contribution summary, then answer random questions with code open.

Use AI as a tutor: "Ask me one question about genotype_get. Wait for my answer.
Give a hint before the solution. Then ask me to trace a boundary case." For a
change: "Do not edit yet. Let me name the files, behaviour and tests first. Review
my plan, then help me implement only that change."

Self-score each topic: 0 = cannot explain; 1 = repeat a definition; 2 = trace a
fresh example; 3 = propose a change and a test. Aim for 3 on your core functions,
and learn the surrounding modules well enough to explain how the whole pipeline
connects. Passing the suite does not replace the explain-back.

## Lab answer key — open after predicting

<details>
<summary>Expected results and why</summary>

- A: region `2:101-110`, length 10; counts `(7,2,0,1)`.
- B: `0,1,NULL,NULL`; slice `2:103-108 100001`.
- C: `true,false,true,false,false`.
- D: `1:1-6 0100?0`; the singleton gives `1:1 2` because A and G both differ from C.
- E: weighted share `(1+4)/(6+4) = 0.5`; averaging `1/6` and `4/4` gives about
  0.58333 and gives the shorter chromosome too much weight.
- F: uniform should be far smaller than alternating. This temporary-table lab
  on provisional PG16.16 measured 25 and 8016 bytes on 2026-12-04,
  respectively, versus 1009 text bytes each. Earlier direct-value measurements
  were 28 and 8020: PostgreSQL's stored representation can change overhead.
  Re-measure rather than assuming
  every platform/storage context gives identical overhead.
- G: true and 1. An unknown position still occupies one position.
- Error drills: length mismatch; invalid symbol 3; slice outside region;
  inconsistent unknown reference.

</details>

## 🔌 Connections needed

| Item | Needed for | What becomes testable |
|---|---|---|
| Nothing additional for this lab | Docker Desktop and existing development image/build | Your component with hand-derived examples |
| Luqman's aggregates | Actual reference/distance implementation | Full real-reference pipeline and Q2/Q3 |
| Harry's GIN work | Index implementation and query evidence | Q1 index correctness and benefit |
| Course image | Supplied image/build instructions | Reproduction in the instructor's environment |
