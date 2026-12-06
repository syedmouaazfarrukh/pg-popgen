# Harry: genotype GIN design

Status: **design only**. No GIN code exists yet. This note is the plan asked for
in Stage 6 of the [implementation plan](../implementation-plan.md) and in the
[GIN handoff](../team/harry-gin-handoff.md). It was written before coding and
must be checked against the real course data and by tests.

The GIN index only has to find **candidate rows**. The exact meaning of
`genotype @> pattern` stays in `genotype_matches` (Mouaaz). A false positive is
removed by the recheck. A false negative can never be repaired, so the design
must never leave out a real match.

## Start with this example

Fixture from the team guide: A is `1:1-6 0100?0`, B is `1:1-6 000000`.

| Pattern | Keys | Candidates | After recheck |
|---|---|---|---|
| `1:2 1` | (1, 2, 1) | A | A |
| `1:5 0` | none | A, B (search mode ALL) | B (A has `?` at position 5) |
| `1:1-6 000000` | none | A, B (search mode ALL) | B |

## 1. Keys of a stored genotype

One key for each position whose stored value is **1 or 2**:
(chromosome, absolute position, value). Absolute position is
`region.start + offset`, where `offset` comes from `genotype_iter_next`.

No key for `0` and no key for `?`.

- `0` means "same as the reference", so it is the large majority of positions.
  A key that is present almost everywhere does not reduce the candidates, and the
  index would be huge.
- `?` is never required by a pattern: a pattern `?` is a wildcard, and a stored
  `?` never satisfies a required 0, 1 or 2.

Key type: chromosome (31 bits), position (31 bits) and value (2 bits) fit in a
64-bit `bigint`. Plan: use the default B-tree comparison for this key type, so
no custom `compare` function should be needed (to be checked in the PostgreSQL 16
documentation when the operator class is written).

**Long runs.** A run of length L of `1` or `2` gives L keys. The index grows with
the number of non-zero positions, not with the number of runs, and
`extractValue` builds all keys of one genotype in memory (one `palloc` is limited
to 1 GB; the code checks this limit). Decision: one key per position (exact
keys), no block size. Measured on the course data (1620 genotypes): 205232 keys
in total, at most 269 keys in one genotype, longest non-zero run 2 positions.
The index is 944 kB for a table of 5504 kB. If another dataset had very long
non-zero runs, a block key (one key for a block of positions) could be added: it
would add false positives that the recheck removes, never false negatives.

## 2. Zeros and wildcards in patterns

- A required `0` has no key. Only the recheck checks it.
- A pattern `?` has no key. It requires nothing.
- A pattern that has only `0` and `?` has **no key at all**: see section 4.
- A mixed pattern uses the keys of its 1 and 2 positions to narrow the
  candidates, and the recheck verifies the rest.

## 3. Keys of a pattern

One key for each position where the pattern requires **1 or 2**, with the same
encoding as section 1. Example, Q1: `gt @> '2:16002 1'::genotype` gives the key
(2, 16002, 1). A run of L positions gives L keys.

A single function builds a key from (chromosome, position, value). Both
`extractValue` and `extractQuery` call it, so the two sides cannot disagree.

## 4. Patterns without keys

When the pattern has only `0` and `?`, or only `?`, `extractQuery` returns no key
and sets the search mode to `GIN_SEARCH_MODE_ALL`. Every non-null indexed item is
then a candidate, and the recheck decides. With the default search mode such a
pattern would return nothing, and an all-zero genotype would be lost: a false
negative.

Cost: a full index scan. These queries are not selective anyway.

To prove with tests: a stored genotype with no key (all zero, all unknown) is
found by search mode ALL; NULL rows never match (`@>` is STRICT).

## 5. consistent and recheck

`consistent` receives `check[]`, which says which query keys the indexed item
contains. It does not see the full genotype. For `@>` it returns true only if
**all** query keys are present, and it always sets `recheck = true`. If it is
called with no key, it returns true with recheck.

The keys do not prove:

- required zeros: the stored value may be 1, 2 or `?`;
- containment of the region: a zero or wildcard of the pattern can be outside the
  stored region;
- the exact position, if block keys are used.

The recheck runs the original SQL operator, which calls `genotype_matches`. In
`EXPLAIN` it appears as `Recheck Cond`.

## Tests to write before the code

Compare complete row IDs between a sequential scan and the index, in both
directions (`EXCEPT ALL`), and check the plan uses the index.

| Case | Why |
|---|---|
| One variant `1:2 1` | The basic key path |
| Zero only `1:1-6 000000` | No key, search mode ALL |
| Wildcard only | No key, search mode ALL |
| Required 0 against stored `?` | `1:5 0` must not match A |
| Mixed 0, 1, 2 and `?` | Keys narrow, recheck verifies |
| All-unknown stored value | Must still be handled |
| Shifted start, both region endpoints | Absolute positions |
| Pattern outside the region, other chromosome | Never a match |
| Long runs and toasted values | Key count and detoasting |
| UPDATE, DELETE and NULL rows | Index stays correct |

## Questions to answer in the teach-back

- Which keys does one stored genotype give, and which does one query give?
- Why can a query with zero keys still have valid matches?
- What does the recheck verify that the keys have not proved?
- Why must the index never skip a real match, while extra candidates are fine?

## Open points

- Decided: one key per position, no block size (see "Long runs").
- Done: `RESTRICT = contsel` and `JOIN = contjoinsel` on `@>`, added with
  `ALTER OPERATOR` in `50_genotype_gin.sql`, so Q1 uses the index without
  forcing the planner. To confirm with Mouaaz: `@>` must stay exact, because the
  recheck relies on it.
- Done: the `CREATE OPERATOR CLASS` form works in PostgreSQL 16
  (`\dAc gin genotype`).
- Integration tested: toasted values and 10,000-position dense/zero/unknown examples
  in tests/integration/gin.sql, plus high chromosome and INT32_MAX keys.
- The exact @> contract is preserved on main; the ALTER stays in Harry’s fragment.
