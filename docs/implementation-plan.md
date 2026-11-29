# Implementation and learning plan

Build the course solution in small, explainable stages. The scope of the current repository is documentation and preparation; these stages are pending.

Use the [team guide](team/README.md) for individual assignments and cross-component checkpoints C0-C5. These checkpoints coordinate the stages below; they do not replace their correctness and learning requirements.

## The cycle for every stage

1. Describe the desired behaviour with examples before writing code.
2. Decide representation, errors, and interfaces.
3. Implement the smallest coherent capability.
4. Review code, then run the relevant tests and inspect evidence.
5. Have a teammate explain it and direct a small modification.
6. Record issues or approval in [PROGRESS](../PROGRESS.md).

Correctness evidence and human understanding are separate checks. Do not mark a milestone approved based only on an AI report.

## Stage 0 — Verify environment and build loop

**Build:** identify the exact course image/PostgreSQL version; establish an isolated development database; add PGXS Makefile, control file, versioned SQL registration and module setup; wire a minimal test loop.

**Understand:** compiler versus PostgreSQL server versus psql; install versus CREATE EXTENSION; where C code executes.

**Done evidence:** clean build and installation in the course environment; extension creation verified; a clean clone can reproduce the setup.

**Change exercise:** explain which files must change if the SQL extension name changes.

Use an isolated Compose project if Docker is used. Do not assume a PostgreSQL version, reuse another project's database, or stop other containers. Choose an available dedicated port when necessary.

## Stage 1 — Genomic regions

**Build:** parsing/output, structure, getters, equality, overlap and containment. Quote `"end"` in SQL.

**Understand:** C structs/pointers; the PostgreSQL function interface; positive inclusive coordinates and validation.

**Done evidence:** `2:7` equals `2:7-7`; invalid ranges rejected; shared endpoint overlaps; different chromosomes do not overlap; input/output round trip.

**Change exercise:** add a region-length helper and identify its C implementation, SQL registration and tests.

## Stage 2 — DNA

**Build:** compare candidate representations, then implement input/output, constructor, metadata getters and selective slicing.

**Understand:** packed symbols, N representation, variable-length values, PostgreSQL allocation/TOAST, bounds and overflow.

**Done evidence:** correct letter validation and lengths; 5,000,000-letter benchmark comparing length and 10-letter substring with full text decoding. Report actual timings and methodology; no invented target ratio.

**Change exercise:** accept lowercase input while documenting the output convention.

## Stage 3 — Run-length-encoded genotypes

**Build:** validated runs, access, counts, slicing and anchored matching.

**Understand:** run boundaries, canonical representation, absolute coordinates, unknown data versus pattern wildcard.

**Done evidence:** compare each operation with a small independent expanded oracle; test short, long, alternating, all-zero and all-unknown inputs. Production operations stay on runs.

**Change exercise:** slice through the middle of a run and explain the new boundary lengths.

## Stage 4 — Reference and genotype construction

**Build:** reference aggregate including merge/serialization functions; populate reference_seq; construct genotype runs directly from the two copies and reference.

**Understand:** state lifetimes, memory contexts, deterministic ties, ignoring N, parallel worker data transfer, joins by species/chromosome.

**Done evidence:** hand-calculated references, region mismatch errors, state merge tests, serial/parallel equality, correct conversion into runs.

**Change exercise:** explain all places affected by a hypothetical tie-break rule change; keep the submission's required A/C/G/T rule.

## Stage 5 — Genetic distance

**Build:** traversal of two run streams; aggregate numerator and known count across chromosomes; merge/serialize/final functions.

**Understand:** weighted aggregation, unknown exclusion, NULL for no jointly known positions.

**Done evidence:** example distance 2/18, split-run boundaries, unequal chromosome lengths, mismatched regions, empty/all-unknown cases.

**Change exercise:** predict how one unknown position changes both numerator eligibility and denominator.

## Stage 6 — GIN operator class

**Build:** document a candidate-key design, query-key extraction, consistency/recheck and fallback behaviour before coding.

**Understand:** an index narrows candidates; exact operator semantics still decide results. False positives may be rechecked; false negatives cannot be repaired after omission.

**Done evidence:** indexed versus unindexed equality for varied patterns, especially zero-only and wildcard-only; measured Q1 benefit on course data.

**Change exercise:** describe why indexing only nonzero values needs an explicit all-zero query strategy.

## Stage 7 — Reproduction and presentation

**Build:** reproducible loading/derivation scripts, final tests, all five queries and evidence, submission package and presentation.

**Understand:** plans, buffers, actual worker counts, comparable benchmark conditions, compression overhead, limits of biological interpretation.

**Done evidence:** clean-environment run, all required files, Q1–Q5 explained, and a teammate can answer code questions and make a change.

**Change exercise:** receive an unfamiliar input bug, locate the relevant module, describe a fix, add a regression test and demonstrate it.

## Review and manual handoff

For each implementation stage provide exact commands, expected output and a short pass/fail checklist. Team members run the manual check and record approval or issues. Use parallel reviewer agents only when explicitly authorised by the applicable working rules; team understanding cannot be delegated.

No long-term public-product work is a prerequisite for these stages. [Future work](../future/README.md) is optional.

## 🔌 Connections needed

Stage 0 needs the course image/version. Later stages need the supplied dataset. Other work here is design and learning until those dependencies and implementation are ready.
