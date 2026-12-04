# Defending our design using the course material

Reviewed 2026-12-04 against the local `course material/` folder and the project
handout in `Project/`. Both folders are siblings of this repository; course
documents are not copied into Git. All page numbers below mean **PDF viewer
pages**, with printed slide labels supplied where useful.

**Conclusion:** the implemented C/SQL/PGXS architecture and Mouaaz's run-based
algorithms follow the taught approach. One constructor edge case was corrected
to follow the project's unknown-copy rule. Full-project compliance still needs
the real aggregates, GIN/Q1, course-image reproduction and final submission
packaging. This audit is not teacher approval.

## 1. Which source decides what?

1. `Project/Database Project_ Genomic Data Types, Indexing, and Analysis.pdf`
   defines the genomic project's required behaviour and deliverables.
2. `course material/slides_tp3.pdf`, `complex.pdf`, the `complex` archives and
   `complex-test.sql` show how to implement and exercise an extension.
3. TP4, indexing and optimisation labs teach operator classes and performance
   reasoning. Their complex-number B-tree example does not replace the genomic
   project's explicit GIN requirement.
4. Our builders, helper names, directory split and automated oracles are design
   choices supporting those requirements. Do not claim the teacher prescribed
   their exact implementation.

The supplied archives contain exercise placeholders. Treat them as teaching
examples, not a fully implemented reference solution to copy unchanged.

## 2. Teacher-to-code map

All filenames in the first column are relative to `course material/` except the
explicitly marked project handout. Read the indicated page beside our linked code.

| Teacher's material | What it teaches or requires | Where we apply it and how to defend it |
|---|---|---|
| `slides_tp3.pdf` pp.5–6 (printed 4/14–5/14) | A versioned extension consists of SQL objects, native implementation, control metadata and a build recipe. | [popgen.control](../../popgen.control), [Makefile](../../Makefile), [module](../../src/popgen.c), [SQL declarations](../../sql/parts/20_genotype.sql). SQL declares the interface; C implements it. |
| `slides_tp3.pdf` pp.8–10 (printed 6/14–8/14); `complex.pdf` pp.1–2 | PGXS compilation, installation, then CREATE EXTENSION; rebuild/reload after changes. | [Component runner](../../scripts/test_components.sh) builds, installs and creates a fresh regression database. Editing C alone does not update a running backend's loaded library. |
| `complex.zip`, `Makefile` | MODULE_big with multiple object files, including complex.o and complex_btree.o. | Our MODULE_big/OBJS layout follows this supplied example. The earlier template uses one-file MODULES because its example is smaller. |
| `slides_tp3.pdf` p.12 (printed 9/14) | SQL signature → MODULE_PATHNAME/C symbol; IMMUTABLE, STRICT, PARALLEL SAFE. | [get/region/counts declarations](../../sql/parts/20_genotype.sql) and [constructor declaration](../../sql/parts/30_genotype_build.sql). Explain each attribute and the explicit symbol mapping for overloaded SQL names. |
| `slides_tp3.pdf` p.13 (printed 10/14) | Type input/output and representation matching CREATE TYPE. | [Genotype layout](../../include/genotype.h) has variable runs; its SQL type is variable-length with int4 alignment. Complex's fixed 16-byte/double layout is specific to two doubles. |
| `slides_tp3.pdf` pp.16–17 (printed 12/14–13/14) | postgres.h, fmgr.h, module magic, Datum, function-info/argument/return macros, allocation and copy cleanup. | [genotype.c](../../src/genotype.c), [genotype_build.c](../../src/genotype_build.c), one PG_MODULE_MAGIC in [popgen.c](../../src/popgen.c). These are the same C calling conventions. |
| `slides_tp3.pdf` p.14 (printed 11/14) | Operator calls a function; only declare commutators/negators when their semantics are true. | Our @> calls genotype_contains → genotype_matches. Anchored containment is not commutative; do not declare @> as its own commutator. |
| Project handout p.2 | Genotype stores region + (value,length) runs; operations work without expanding runs. | [Builder, iterator and run algorithms](../../src/genotype.c). get walks runs, substr clips them, counts adds lengths, matching compares overlapping spans. Text output expands only to display a value. |
| Project handout p.3 | Constructor reads stored DNA and produces runs directly; missing copy produces ?. | [genotype_build](../../src/genotype_build.c) reads three DNA iterators and appends directly to the run builder. No intermediate genotype text/position array. |
| Project handout p.4; Lab 1 questions p.1, Q6/Q8–10 | Project defines missing share across chromosomes; labs practise joins, grouping and top results. | [Q4](../../scripts/q4_missing_data.sql) joins metadata, sums unknowns and lengths per animal, divides once, sorts and limits. The weighting comes from the project, not the DVD examples. |
| Lab 2 Questions pp.1–2 A1–A6; Answers pp.1–3 | Explain plans, blocking operators, actual timing, join choices and CTE examples. | [Saved Q4 plan](../../results/2026-12-04/q4-course-oracle.txt): scans → joins → counts → aggregate → sort → limit. Practise explaining the actual nodes rather than memorising one preferred join algorithm. |
| Lab 2 Questions p.3 B1–B3; Answers p.4; `questions (1).pdf` p.1 | Statistics and selectivity estimates. | Our loading scripts ANALYZE. Compare estimated/actual rows. pg_stats.null_frac measures SQL NULL rows, not ? positions inside genotype values. |
| `slides_tp4-1.pdf` pp.12–13 (printed 9/16–10/16) | Scan choices depend on estimated selectivity/cost; bitmap scans and rechecks. | Q4/Q5 need all relevant rows, so sequential scans can be appropriate. Q1 is the selective-pattern index demonstration. |
| `slides_tp4-1.pdf` pp.15,18–20; `complex-btree.pdf` p.1 | Access method + support functions + operators + operator class; test before/after indexing. | Apply that architecture to GIN, but do not copy the B-tree strategy numbers/comparator as a GIN recipe. GIN implementation and measured benefit are still missing. |
| `ULB-M2-Postgres-Extensibility.pdf` p.23 | GIN has extraction and consistency support functions, and can support @>. | Conceptual starting point for Harry's work; project handout p.3 additionally requires no false negatives, including zero/wildcard patterns. |

Useful broader readings: `INFO_H417 Database System Architecture 2026-27.pdf`
pp.3,62–63,92,98 for abstract data types, costs and statistics;
`Lecture 5 - Physical Query Plans.pdf` pp.2–7 for physical implementations and
block costs; `Evolving PostgreSQL through Extensions - ULB 2026.pdf` p.19 for
extension SQL objects and native modules. These explain context, not a special
genotype layout you must reproduce.

## 3. Differences from the small complex example

| Difference | Reason it is appropriate | What to avoid claiming |
|---|---|---|
| Multiple C files and shared headers | The supplied completed-layout archive already uses multiple objects; our data types have separate responsibilities. | The teacher requires one huge C file. |
| Ordered SQL fragments and DATA_built | make produces one correctly named popgen--1.0.sql install script, preserving declaration dependencies. | Fragments alone are the final installed artifact. Include the generated SQL in the final submission package. |
| Variable-length storage and TOAST handling | Chromosomes/run arrays have variable sizes; the fixed complex representation cannot model them. | The exact builder capacity, run field widths or STORAGE external choice are stated on a slide. They are ours to justify. |
| Explicit CREATE TYPE shell declaration | Gives the I/O functions a placeholder type before the full definition. | The implicit placeholder illustrated in the lab is the only valid ordering. |
| No custom binary send/receive for DNA/genotype | Required text input/output and project operations exist; binary transport for those two types is separate functionality not demanded by this handout. genomic_region already has binary I/O. | We support binary COPY for DNA/genotype. |
| Separate simple test oracle | Compares production run algorithms against independently computed answers. Only test code expands strings for that check. | The no-expansion requirement forbids expanded test expectations, or a Python oracle implements Luqman's aggregate. |
| Isolated Compose database/fresh sessions | Supports repeatable development builds and avoids stale shared libraries/catalogs. | This is already a run in the course image. |

The historical base36 lecture includes PostgreSQL 9.3/9.4 version guards
(PDF p.41). Those illustrate an old example; they are not this course's current
version requirement. Likewise, do not add B-tree comparison selectivity helpers
to anchored genotype matching without establishing that they fit its semantics.
The current @> has no custom estimator; GIN/Q1 work must assess actual planner
estimates and measured behaviour before calling search performance complete.

## 4. Correction found during this audit

Project handout p.3 requires unknown genotype when either DNA copy is N. The
previous implementation could reject a manually supplied N reference first:

| Copy 1 | Copy 2 | Reference | Previous result | Corrected result |
|---|---|---|---|---|
| N | A | N | Error | ? |
| A | N | N | Error | ? |
| N | N | N | ? | ? |
| A | A | N | Error | Error under our explicit invalid-reference policy |

The constructor now checks unknown copies first. The remaining both-readable
case cannot arise when the reference is built from all actual species copies;
its rejection is our policy, not a specified course rule. Keep that distinction
in the presentation and confirm with teaching staff if they test arbitrary
manually inconsistent references.

The regression now covers all 125 singleton A/C/G/T/N combinations: 109 results
against a text-only oracle and 16 rejected both-readable/N-reference inputs.
The new tests failed on the old constructor and passed after the change. See
[audit validation](../../results/course-alignment-2026-12-04.md).

## 5. Practise explaining Q4 like Lab 2

Open the [recorded Q4 plan](../../results/2026-12-04/q4-course-oracle.txt).
It is a dated provisional run with oracle references, not a new timing claim.

1. Identify 1,620 genotype rows entering the calculation, 1,620 invocations of
   Function Scan on counts, 540 actual aggregate groups and five final rows.
2. Explain why LIMIT 5 does not avoid processing all genotype rows: every
   animal's total must be known before ranking. HashAggregate and the top-N
   Sort must process their inputs before delivering this ranking.
3. Compare HashAggregate's estimated 1,620 groups with actual 540 groups. An
   estimate is not an observed row count. Connect this to the statistics lab.
4. Explain the nested loop here: it invokes counts for each genotype row.
   A nested loop is not inherently a defective plan. The other joins use hash
   tables in this recorded plan.
5. Distinguish estimated cost from actual milliseconds, rows from loops, and
   buffer hits from buffer reads. A shared buffer hit is not a physical disk
   read. Do not sum parent and child timings/buffers as independent totals.
6. Explain why pg_stats.null_frac cannot answer Q4: unknown bases are inside a
   non-NULL genotype object. The project requires counts for that reason.
7. Q5 currently prints COSTS OFF. For a statistics exercise, run its SELECT
   separately with EXPLAIN (ANALYZE, BUFFERS) to display estimated rows too.
   Do not assume its CTEs must materialise, or that every CTE always inlines;
   inspect the actual plan, as the lab does for its specific examples.

## 6. A short defence you can adapt

> I followed TP3's separation between SQL declarations and C implementation,
> using PGXS to build and install the extension. Our multiple source files use
> the same MODULE_big/OBJS pattern as the supplied complex archive. The project
> specifically requires genotype runs, so get, slicing, counting and matching
> operate on those runs. Construction reads DNA and writes runs directly. I
> tested small results by hand and against an independent oracle. For Q4, I
> aggregate unknown positions and total lengths per animal, then inspect the
> actual execution plan using the Lab 2 method.

Be ready to demonstrate each sentence in a file or query. Then state the limits:
the aggregate and GIN work are pending; current course-data references are test
oracles; and the provisional container is not the supplied course image.

## 7. Gates before saying the whole project follows the specification

- **Types/functions:** available components implement the required interfaces;
  corrected missing-copy propagation; four counts follows the four categories
  and example despite the handout's contradictory three-column wording.
- **Unspecified edges:** outside-region get returns NULL; N reference with two
  readable copies errors. These are documented choices needing clarification
  if the instructor expects another policy.
- **Aggregates:** real reference/distance states, transition/combine/final and
  serialization/deserialization, plus actual serial/parallel results, remain
  required. PARALLEL SAFE on scalar functions cannot replace them.
- **GIN:** correct candidates and exact rechecks, including only-zero/wildcard
  patterns, equal scan/index answers and measured Q1 benefit remain required.
- **Environment:** `complex.pdf` p.1 and TP3 p.10 name
  `info-h417-course-image:latest`; `build-extension.sh` uses `/extension` and
  `pg_ctlcluster 16 main restart`. The image name and PostgreSQL 16 target are
  now supported by local material, but the image/build recipe is not supplied
  in this folder. Our Debian PG16.16 image remains provisional. USE_PGXS=1 is
  harmless with our Makefile, which already includes PGXS unconditionally.
- **Submission:** project p.4 requests source, a versioned SQL file, control,
  Makefile, an SQL file with tests and all five queries/results/plans, and a
  technical presentation. Our modular tests/docs are preparation; final
  assembled submission SQL/package and full Q1–Q5 evidence remain to be built.
  No main merge or teacher approval is implied by this audit.

## 🔌 Connections needed

| Missing or open | Why it matters | Check enabled |
|---|---|---|
| Course image artifact/build instructions from UV Guide & Image | Local lab files name the image but do not provide it | make install and complete reproduction in the course environment |
| Luqman's aggregates | Required reference/distance and parallel states | Full real-reference pipeline, Q2/Q3 |
| Harry's GIN | Required selective pattern search | Index equality and measured Q1 benefit |
| Instructor clarification on counts wording and unspecified edges | Avoid presenting team policies as explicit course rules | Confirmed final API expectations |
