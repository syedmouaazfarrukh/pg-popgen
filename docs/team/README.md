# Four-person implementation and learning guide

**Version 1.1 | 29 November 2026 | Proposed work split**

[Download the PDF](../../output/pdf/pg-popgen-team-guide.pdf) | [Project overview](../../README.md)

This is a proposed assignment plan, not completed implementation or team approval. Each person owns a component and teaches it; everyone learns the complete system.

## 1. Four owners. One working extension.

*pg-popgen | INFO-H417 | Team assignment guide | 29 November 2026*

For YANIS, Mouaaz, Luqman and Harry. This is a proposed work split based on component dependencies, not an assessment of anyone's ability. Confirm the split together and rebalance if a component proves harder than expected.

> **The recommendation**

> Divide ownership, agree on interfaces first, and integrate small working pieces throughout. Four independently generated solutions do not become compatible just because their files are copied into one folder.

| Owner | Primary assignment | Query evidence |
| --- | --- | --- |
| YANIS | Genomic regions + compact DNA | Q5: compression |
| Mouaaz | Genotype runs + construction + matching | Q4: missing data |
| Luqman | Reference + genetic-distance aggregates | Q2: closest wolves; Q3: parallel reference |
| Harry | GIN operator class + build/test wiring | Q1: carriers with/without index |

### What every person hands over

- A tested component, its SQL registration, and a short design explanation.
- The agreed input/output contract, invalid-input behaviour, and dependencies.
- Reproducible commands and evidence for their assigned query or queries.
- A teach-back and a small modification exercise led by another teammate.

### How to use this guide

Read pages 1-3 together. Give each person their two-page assignment: YANIS 4-5, Mouaaz 6-7, Luqman 8-9, Harry 10-11. Use pages 12-13 for integration, handoff and the mock evaluation. Use pages 14-16 to locate the course readings. H means the project handout; S means slides_project.pdf.

Status: planning only. The repository contains documentation; extension code has not been implemented or benchmarked. The course PostgreSQL image/version and deadline remain to be confirmed. This guide does not approve a milestone or expand the team assignment into the optional PostDNA project.

## 2. How the pieces connect

*The interfaces matter more than the number of files.*

There is no application main() that repeatedly calls everyone's classes. PostgreSQL is the running server. We compile a C library, register its types and functions using SQL, and PostgreSQL calls the appropriate functions when a query runs.

```mermaid
flowchart TD
    A["YANIS: regions + DNA"] --> B["Luqman: reference"]
    A --> C["Mouaaz: genotype runs + matching"]
    B --> C
    C --> D["Luqman: distance"]
    C --> E["Harry: GIN search"]
```

| Planned location | Owner / rule |
| --- | --- |
| src/genomic_region.c; src/dna.c | YANIS: coordinate and DNA implementations |
| src/genotype.c; src/genotype_build.c | Mouaaz: run operations and two-copy conversion |
| src/reference.c; src/genetic_distance.c | Luqman: both aggregates and their support functions |
| src/genotype_gin.c; src/popgen.c | Harry: index support; one module declaration |
| include/region.h, dna.h, genotype.h, aggregates.h | Owned by the corresponding component; shared public contracts |
| include/popgen.h; Makefile; popgen.control | Harry maintains common wiring; all owners review changes |
| sql/parts/*.sql -> sql/popgen--1.0.sql | Each owner supplies their fragment; build assembles one installation script |

### Why this split

Storage owners publish helpers; consumers use those helpers instead of duplicating byte layouts. Matching semantics belong to Mouaaz; Harry accelerates the same operation. Luqman can develop aggregates on small fixtures while the full dataset is prepared.

The header and SQL-fragment structure is a proposed refinement of the repository's initial file map. These files are not created by this guide. Final signatures and build details are agreed at checkpoint C0.

## 3. Agree on this before generating code

*A contract says what crosses a module boundary and what must stay true.*

| Boundary | Contract to agree |
| --- | --- |
| Coordinates | SQL positions are absolute, 1-based and inclusive. Proposed helper offsets are 0-based relative to the region; convert explicitly and check bounds. |
| Regions and species | A region stores chromosome/start/end, not species. Query joins enforce the right species and chromosome. |
| DNA reader / builder (YANIS) | Expose region, length, one-base access or iterator, and a builder. Consumers must not unpack or reinterpret private bytes. |
| Genotype iterator / builder (Mouaaz) | Expose region and runs with value + positive length. Builder merges adjacent equal values; run lengths sum to region length. |
| Ownership and lifetime | Document whether each helper returns borrowed data or a new allocation; which memory context owns it; and who may modify it. |
| Unknowns and matching | N is unreadable DNA. Stored ? is unknown genotype; pattern ? is wildcard. Unknown never equals a required 0/1/2. |
| Nulls and errors | Specify SQL NULL, empty values, out-of-range get, malformed input, overflow and region mismatch consistently. |
| counts output | Propose four bigint columns: n0, n1, n2, n_unknown. The handout's three-count wording is a typo to clarify before freezing the signature. |

### Public names versus private helpers

Keep the assignment's SQL names and table names unchanged. Final C prototypes live in the shared headers. Write one small example per helper, including allocation/lifetime rules; do not let four AI sessions invent four incompatible signatures.

### Common registration order

Proposed SQL fragments: 00_regions.sql, 10_dna.sql, 20_genotype.sql, 30_genotype_build.sql, 40_aggregates.sql, 50_gin.sql. Each type fragment orders shell type, input/output functions, and full type correctly. The build concatenates these into popgen--1.0.sql; do not put psql-only include commands in the extension installation script.

> **Change protocol**

> Before changing a shared layout or function signature: tell its consumers, update the contract, update all affected code/tests, and integrate the change together. A private layout change is safe only if helper contracts still hold.

## 4. Build the region and DNA foundation

*Primary reviewer: Luqman | You supply the data access used by the other modules.*

### Your mission

Make PostgreSQL accept valid regions and DNA values, store them compactly, and access a small region efficiently. Implement this foundation before attempting advanced optimisation.

| Input | Output / behaviour |
| --- | --- |
| '2:1000-2000' or '2:7' | Validated genomic_region; singleton equals 2:7-7 |
| Two regions | &&, @>, <@, = with chromosome-aware inclusive semantics |
| dna('2:1-7', 'GATTACA') | DNA value over exactly seven positions |
| region(d), length(d), substr(d,r) | Region, integer length, or a DNA slice preserving absolute coordinates |
| Bad letters / wrong length / invalid range | Clear SQL error, never a silently truncated or corrupted value |

### Your files and deliverables

- Own src/genomic_region.c, src/dna.c, include/region.h and include/dna.h.
- Supply 00_regions.sql and 10_dna.sql; register chrom, start, quoted "end", operators, constructors and input/output functions.
- Add tests/sql/regions.sql and dna.sql with expected results; provide the helpers consumed by Mouaaz and Luqman.
- Own scripts/10_build_sequences.sql to fill individual_seq from raw_seq and species metadata; own Q5 SQL and interpretation.

### Work in this order

- Start with region parsing, output and validation; then getters and comparisons.
- Agree on DNA packing with explicit N handling. Four letters fit in two bits; five symbols need an additional mechanism or more bits.
- Implement input/output, constructor and metadata, then selective substring access.
- Expose safe readers/builders, integrate a tiny fixture, then benchmark long stored values.

> **Your boundary**

> Do not implement genotype compression, aggregate arithmetic or GIN. Help their owners use your interfaces. Two different species sharing chromosome number 2 are not interchangeable.

**Read first: H p.2; S PDF pp.9-10. Q5: H p.4. File key and full topic map: guide pp.14-16.**

## 5. Prove access is correct and efficient

*Finish with tests, Q5 evidence and an explanation the others can repeat.*

| Check | Expected result / evidence |
| --- | --- |
| 2:100-110; 2:7 versus 2:7-7 | Length reasoning gives 11; singleton equality is true |
| 2:1-10 && 2:10-20; versus chromosome 3 | True for the shared endpoint; false across chromosomes |
| dna('2:1-7','GAT') | Reject length mismatch |
| substr('2:1001-1007 GATTACA','2:1002-1004') | 2:1002-1004 ATT |
| Lowercase, N, invalid letter, malformed/overflowing bounds | Document canonical output; valid N accepted; invalid inputs rejected |
| 5,000,000-letter stored DNA value | length and 10-letter substring do not unpack everything and are clearly faster than length(s::text) |

### Q5 is your measurement assignment

For each species, compare pg_column_size of stored DNA and genotype values with the sizes of their text forms. Obtain genotype data from Mouaaz. Report the measurement method, representation overhead and cases where short/alternating runs can lose. Two DNA copies versus one genotype row is not itself proof of compression.

### Questions you must answer

- What does the C pointer point to, and how long does that memory live?
- How is N represented, and why is that choice compatible with slicing?
- Why can a ten-base loop still hide a full-value fetch/decompression?
- Which SQL declaration connects the user's function call to your C function?

### Teach-back change

Add or explain a region-length helper without changing the coordinate convention. Name the C, header, SQL and test changes first. Another teammate must predict the singleton and boundary results before you run it.

> **Handoff checklist**

> Region/DNA tests pass; helpers documented; length/slice benchmark saved; Q5 evidence saved; Luqman can use the reader/builder; everyone can trace one input. Report complexity and limitations rather than claiming all operations are constant-time.

## 6. Build compressed genotypes and matching

*Primary reviewer: Harry | Your @> semantics are the index's source of truth.*

### Your mission

Represent genotype values as runs and implement the operations directly on those runs. Convert two DNA copies plus their reference into runs without building an expanded intermediate genotype string.

| Input | Output / behaviour |
| --- | --- |
| '1:1-10 00100001?0' | Validated genotype stored as six runs |
| region(g), length(g), get(g,pos) | Region, position count, or smallint; get returns SQL NULL for ? |
| substr(g,r), counts(g) | Contained slice; counts of 0, 1, 2 and ? |
| g @> pattern | True only for a contained region and equal values wherever pattern is not ? |
| genotype(c1,c2,ref) | One 0/1/2/? per position represented directly as runs; all input regions agree |

### Your files and deliverables

- Own src/genotype.c, src/genotype_build.c and include/genotype.h.
- Supply 20_genotype.sql and 30_genotype_build.sql, including input/output, functions and @>.
- Add genotype, construction and pattern tests. Publish a run iterator and builder for Luqman and Harry.
- Own scripts/30_build_genotypes.sql and Q4 SQL/evidence. Coordinate team checkpoints; coordination does not make you responsible for fixing everyone else's code.

### Work in this order

- Implement validated runs and text input/output using tiny examples.
- Add metadata, absolute-position get, slices, counts and exact anchored matching.
- Expose the iterator/builder and integrate Harry's and Luqman's consumer tests.
- Using YANIS's DNA API and Luqman's reference values, construct genotypes and populate the course table.

> **Your boundary**

> Decide exact matching once. Harry may optimise candidate retrieval but must not change @> meaning. Agree on counts' four-column signature before writing Q4; do not silently follow the handout's inconsistent three-count wording.

**Read first: H pp.2-3; S PDF pp.5,11-12. Q4: H p.4. File key and full topic map: guide pp.14-16.**

## 7. Protect the meaning of zero and unknown

*A numerically correct answer can still fail the no-expansion requirement.*

| Check | Expected result / evidence |
| --- | --- |
| counts('1:1-10 00100001?0') | (7,2,0,1) in category order |
| get at 3; get at 9 | 1; SQL NULL |
| Slice '1:1-10 0000011000' to 1:4-8 | 1:4-8 00110; runs (0,2),(1,2),(0,1) |
| 00100001?0 @> pattern 1:3-8 1????1 | True |
| Pattern requires 0 at the unknown position | False; ? in stored data is not zero |
| All-? pattern, wrong chromosome, outside region | Wildcards still require contained coordinates |
| Reference A; copies A/G, G/G, N/G | Genotype 1, 2, ? respectively |

### Q4 is your analysis assignment

Sum unknown counts over all chromosomes for each animal, then divide by total genotype length. Rank the five largest shares and inspect what those animals have in common. Do not average chromosome percentages equally; do not invent the common feature before running the data.

### Questions you must answer

- Why must adjacent equal runs merge, and what checks keep a run representation valid?
- How does a slice change a run crossing its start or end?
- How do you locate an absolute chromosome position within runs?
- Why is expansion acceptable in a small independent test oracle but not in the required production operations?

### Teach-back change

Trace the five-position slice above. Then have a teammate choose a different boundary inside a run. Predict the result and identify the branch of the iterator that changes before modifying or running code.

> **Handoff checklist**

> Run operations match independent small-data expectations; constructor rejects mismatched regions; exact matching is available without GIN; Q4 is reproducible; Harry can consume your iterator. Document unresolved empty/out-of-range cases instead of making inconsistent guesses.

## 8. Build reference and distance aggregates

*Primary reviewer: YANIS | Own the arithmetic and the parallel state lifecycle.*

### Your mission

Turn many rows into a reference sequence and many chromosome comparisons into one distance. Both aggregates must support partial states that can be combined without changing the result.

| Input | Output / behaviour |
| --- | --- |
| reference(dna), same species/chromosome group | Most common readable letter per position; tie order A,C,G,T; N only when all unreadable |
| genetic_distance(g1,g2), one pair per chromosome | Sum of absolute differences / (2 x jointly known positions), accumulated across chromosomes |
| Two partial states | Merged state equivalent to processing their rows together |
| Internal C state | Serialize contents to bytes and deserialize into owned state; do not transfer pointer addresses |
| No jointly known positions | Distance is SQL NULL |

### Your files and deliverables

- Own src/reference.c, src/genetic_distance.c and include/aggregates.h.
- Supply 40_aggregates.sql: transition, combine, final, serialize, deserialize and CREATE AGGREGATE registrations for both aggregates.
- Use YANIS's DNA API and Mouaaz's run API; add aggregate and state-combination tests.
- Own scripts/20_build_references.sql, Q2 and Q3 SQL/evidence. Group references by species and chromosome.

### Work in this order

- Write the state fields and merge equations before implementation.
- Implement reference on a tiny fixture, then its combine/serialization and parallel path.
- Implement distance by walking two run streams and adding overlap-length contributions.
- Run full reference construction and Q2/Q3 only after the small arithmetic and integration checks agree.

> **Your boundary**

> A reference aggregate sees DNA values; the surrounding SQL must preserve species grouping. A distance aggregate combines chromosome contributions, not an unweighted average of chromosome distances. Allocate persistent state in the aggregate memory context.

**Read first: H p.3; S PDF pp.14-16. Q2/Q3: H p.4. File key and full topic map: guide pp.14-16.**

## 9. Make serial and parallel results agree

*Parallel-safe is a claim to verify, not just a keyword to add.*

| Check | Expected result / evidence |
| --- | --- |
| Reference inputs A, C, N, C, A at one position | A wins the readable-letter tie |
| Only N at a reference position | Output N |
| Different regions in one reference group | Error |
| 0000000010 versus 00100001?0 | 9 known positions; numerator 2; distance 2/18 |
| Numerator/count pairs (20,100) and (10,10) | 30 / (2 x 110) = 0.13636..., not 0.3 |
| Split rows into two partial states, then combine | Same result as one full state |
| Serialize/deserialize, NULL initial state, all-unknown distance | Correct state ownership and defined edge behaviour |

### Your two query assignments

Q2: compare wolf 1 with every other wolf across matching chromosomes, rank the three closest, and check the closest animal's group. Exclude wolf 1 itself; report NULL/no-data handling and tie ordering.

Q3: build references with max_parallel_workers_per_gather = 0 and then 4. If needed, set parallel_setup_cost and min_parallel_table_scan_size to 0 as the brief permits. Inspect actual workers and partial/final aggregation; compare outputs and timings under documented conditions.

### Questions you must answer

- Why can you add states but not average final distances equally?
- What happens on the first transition call when the state is NULL?
- Why is memory valid in one worker not automatically valid in another?
- Which evidence shows a parallel plan actually ran?

### Teach-back change

Given two runs of unequal lengths, trace the shorter overlap, update numerator/count, and advance the exhausted run. A teammate should predict the next overlap. Then explain the effect of making one overlapping run unknown.

> **Handoff checklist**

> Reference agrees with hand calculations; both aggregate merge paths work; serialized states reconstruct data correctly; distance works on runs; Q2/Q3 evidence exists; YANIS can explain your state lifecycle.

## 10. Build GIN and the integration harness

*Primary reviewer: Mouaaz | You wire components together; owners fix their own modules.*

### Your mission

Make genotype @> searches use GIN without losing true matches, and give the team one reproducible build/install/test entry point. Index design is a major task; do not become the default author of everyone else's tests or query explanations.

| Input | Output / behaviour |
| --- | --- |
| Stored genotype | Index keys and candidate-row information |
| Pattern genotype | Query keys and an explicit search mode, including no-key cases |
| Candidate row | Consistent result or recheck request preserving exact @> semantics |
| Owned C modules + SQL fragments | One installed popgen extension |
| Fresh course environment + supplied data | Reproducible test/query run with saved evidence |

### Your files and deliverables

- Own src/genotype_gin.c and 50_gin.sql; consume Mouaaz's run iterator and matching semantics.
- Own Makefile, popgen.control, src/popgen.c and include/popgen.h wiring. Put the module declaration in exactly one C file.
- Set up explicit SQL-fragment assembly into sql/popgen--1.0.sql; list dependencies so changes rebuild the script. Do not rely on filesystem wildcard order.
- Own tests/integration and a master run script that invokes each owner's tests and workflow scripts. Own Q1 SQL/evidence.

### Work in this order

- At C0 establish the course build/test loop and shared-file rules with all owners.
- Design GIN keys and show how each pattern category preserves candidates.
- Implement support functions, then compare indexed and unindexed results.
- Run Q1 on course data and assemble the final combined tests/query evidence with the owners.

> **Your boundary**

> GIN returns candidates; Mouaaz's operator defines truth. False positives can be rechecked; false negatives cannot. An index may be slower for broad queries, but the assignment requires a measured improvement for Q1.

**Read first: H pp.3-4; S PDF pp.8,12. Dataset: D/README.txt. File key and full topic map: guide pp.14-16.**

## 11. Prove the index never hides a match

*Installation, candidate correctness and performance each need separate evidence.*

| Check | Expected result / evidence |
| --- | --- |
| Fresh build/install and CREATE EXTENSION popgen | One extension registers the intended objects |
| Same dataset and pattern, index enabled/absent | Identical matching row IDs |
| Only 0 and ?, all ?, mixed values, stored ? | Correct fallback/search behaviour; no missing matches |
| Wrong chromosome or pattern outside region | Never returned as a final match |
| Q1 four positions: 16002, 16008, 16016, 16028 on chromosome 2 | Find wolves with genotype 1 at each position; compare real plans/times |
| Clean clone in the course image | All owners' modules and SQL register; tests/query scripts stop on failure |

### What to record for Q1

Save the exact wolf filter and anchored pattern, result equality, EXPLAIN (ANALYZE, BUFFERS), actual index usage, settings and repeated timings. A forced index plan alone is not evidence of a benefit. Refresh statistics and keep data and query semantics identical.

### Questions you must answer

- What key does one genotype contribute, and what does one query request?
- Why can extracting zero nonzero keys still leave valid matches?
- What does recheck verify that the index has not proved?
- How do the Makefile, control file and installed SQL script differ?

### Teach-back change

A teammate supplies an all-zero or all-wildcard pattern. Trace key extraction and candidate selection before running it. Then deliberately remove a required registration in a scratch branch and explain why installation or query execution fails.

> **Handoff checklist**

> Build works in a clean course environment; index equality tests cover difficult patterns; Q1 shows the required benefit; one master run invokes owners' tests; registration changes are reviewed. Harry coordinates wiring; every owner resolves failures in their component.

## 12. Connect the parts before they are finished

*Use checkpoints, not a last-day file-copy exercise. No calendar is assumed.*

| Checkpoint | Team result that must work |
| --- | --- |
| C0 - shared contract | Confirm course image; agree helper signatures, memory ownership, SQL names and errors. Harry provides build loop; all owners write tiny examples. |
| C1 - types installed | YANIS's regions/DNA and Mouaaz's basic genotype can round-trip in one database. Harry integrates their registration. Luqman starts tiny aggregate tests. |
| C2 - small pipeline | Four DNA copies produce a reference and two genotypes. Exact pattern search and distance return hand-calculated answers before adding GIN. |
| C3 - parallel + index | Luqman's serial/parallel outputs agree. Harry's indexed and unindexed row sets agree. Owners debug their respective modules. |
| C4 - course dataset | Each owner runs their query assignments; check 3,240 DNA rows, 1,620 genotype rows, 9 reference rows against dataset metadata. |
| C5 - fresh reproduction | A teammate who did not wire the build starts from a clean clone and reruns the complete submission. Hold the mock evaluation. |

### Shared tiny fixture for C2

| Animal | Copy 1 | Copy 2 | Expected genotype |
| --- | --- | --- | --- |
| A | 1:1-6 ACGTAC | 1:1-6 ATGTNC | 1:1-6 0100?0 |
| B | 1:1-6 ACGTAC | 1:1-6 ACGTAC | 1:1-6 000000 |

All four copies belong to the same species and chromosome. Expected reference: 1:1-6 ACGTAC. A versus B has numerator 1 over 5 jointly known positions, so distance = 1/10. A pattern requiring 1 at position 2 matches A only. These are synthetic expected values, not measured course results.

### What can happen in parallel?

After C0, YANIS builds storage while Mouaaz builds runs, Luqman designs aggregate states and fixtures, and Harry builds the harness and GIN design. Real consumer integration follows shared helpers. Temporary test doubles must be labelled and removed from the submission; they do not count as integration.

## 13. Finish as a team, explain as individuals

*Every person owns a component; every person learns the complete path.*

### Git and shared-file rules

- Use short component branches such as yanis/dna, mouaaz/genotype, luqman/aggregates and harry/gin. Integrate a small reviewed change at each checkpoint; do not wait for a whole component.
- Each owner edits their module, tests and SQL fragment. Harry coordinates shared Makefile/control/umbrella-header edits. Notify consumers before changing any public helper or data layout.
- Reviewer pairs: Luqman reviews YANIS; Harry reviews Mouaaz; YANIS reviews Luqman; Mouaaz reviews Harry. Everyone contributes tests and presentation material.

### The same handoff for all four

Provide: commit/branch; files changed; input/output contract; memory ownership; commands and expected outputs; actual test evidence; query SQL/result/plan/comment; known limits; and one five-minute code trace. Then another person performs a small modification and reruns the relevant tests.

### AI-assisted work rule

Use AI for implementation, explanation and review, but do not accept code solely because it compiles. Ask it to stay within the agreed interfaces. Each owner must explain important symbols, trace an input, justify the design, and identify how a requested change affects tests and consumers.

### Readiness check

- Each owner leads their component. After teach-backs, everyone must be able to explain the purpose and important lines of any submitted function; ownership is not a limit on exam preparation.
- Each teammate can trace SQL -> registered C function -> internal representation -> result, and locate the source of a bug outside their own files.
- The final ZIP contains C/headers, SQL/control/Makefile, the combined tests and Q1-Q5 evidence, plus a presentation. Future PostDNA/skill work is outside this commitment.

### Sources and open connections

Based on the supplied INFO-H417 2026-2027 project handout and slides, plus the repository's requirements/architecture notes. For implementation use the PostgreSQL documentation matching the verified course version: PGXS, C functions, user-defined types, aggregates and GIN. The current documentation links are listed in docs/sources.md.

| Needed before coding / evaluation | Who follows up |
| --- | --- |
| Exact course image/version and deadline | Mouaaz coordinates; Harry verifies the build |
| counts four-output clarification and ambiguous edge cases | Mouaaz records; all owners apply the answer |
| Team agreement on ownership and shared interfaces | All four at C0; proposed split is not approval |
| Query results, timings and presentation evidence | Each query owner; no results exist yet |

Repository: https://github.com/syedmouaazfarrukh/pg-popgen | Guide version 1.1 | 29 November 2026

## 14. Find the original course material

*Use these source keys wherever the guide says H, S or D.*

Open the course folder INFO-H417 - Database systems architecture. Project/ and pg-popgen/ are sibling folders. From the repository root, the materials are in ../Project/. Keep your own course copies: they are not included in the GitHub repository.

| Key | Exact location inside Project/ | What to use it for |
| --- | --- | --- |
| H | Database Project_ Genomic Data Types, Indexing, and Analysis.pdf | 4-page assignment: required behaviour, five queries, submission and evaluation. |
| S | slides_project.pdf | 18 PDF pages: visual introduction and worked examples. |
| D | genomics-dataset.zip -> genomics-dataset/ | Extract locally to read README.txt, SQL scripts and supplied data files. D/path means a file inside this directory. |
| E | explanations/extension-flow.png | Earlier AI-generated overview of build/install/use. Supporting illustration, not an instructor specification. |

> **PDF page and printed slide number are different**

> All references use the PDF viewer page, counting the cover as page 1. For S, the printed footer is also supplied, for example PDF p.11 = printed 9/15. Section-divider pages are why the numbers differ. H has 4 PDF pages; use the viewer page number.

### Start here together

| Concept | Where to open | What to understand |
| --- | --- | --- |
| Biology and coordinates | H p.1; S PDF p.4 (3/15) | Two copies per individual; species, chromosome, region and N. |
| Reference and genotype | H p.1; S PDF p.5 (4/15) | Reference letter versus an individual's 0/1/2/? values. |
| Why a database extension? | S PDF p.6 (5/15) | Storage, small-region access, search and aggregation. |
| Complete data pipeline | H p.3, opening paragraph; S PDF p.8 (6/15) | raw_seq -> individual_seq -> reference_seq -> individual_genotype. |
| Submission and evaluation | H p.4, Submission / Evaluation | Source/build files, tests, query evidence and presentation. |

Course requirements take precedence over this proposed team plan. The ownership split, helper API, file layout and checkpoints are our design choices; the course does not prescribe these names or owners.

## 15. Read for your component

*H = handout; S = slides. Parentheses give the printed slide footer.*

| Owner / concept | Exact course reference | Read with this question in mind |
| --- | --- | --- |
| YANIS: regions | H p.2, section 1; S PDF p.9 (7/15), Type 1: genomic_region | Why are bounds inclusive? When do regions overlap or contain each other? |
| YANIS: compact DNA and slicing | H p.2, section 2; S PDF p.10 (8/15), Type 2: dna | How do we validate letters/length and access a slice without unpacking all DNA? |
| YANIS: Q5 compression | H p.4, Q5; S PDF p.11 (9/15) explains runs | What exactly do pg_column_size and the text baseline compare? Q5 details are in H. |
| Mouaaz: runs, access, counts | H p.2, section 3; S PDF p.11 (9/15), Type 3: genotype | How do get, substr and counts operate on runs? S shows the four count categories. |
| Mouaaz: anchored matching | H p.2, final bullet; S PDF p.12 (10/15), genotype: the pattern match @> | Why is ? a wildcard in the pattern but unknown in stored data? |
| Mouaaz: construction and Q4 | H p.3, genotype(c1,c2,ref) bullet; H p.4, Q4; S PDF p.5 (4/15) | How do two DNA copies and a reference become runs? How are missing counts combined? |
| Luqman: aggregate lifecycle | H p.3, aggregate introduction; S PDF p.14 (11/15), Aggregates in PostgreSQL | Transition, combine, final, serialization, NULL initial state and memory context. |
| Luqman: reference and Q3 | H p.3, reference bullet; H p.4, Q3; S PDF p.15 (12/15) | How are ties/N handled? How do serial and parallel results agree? |
| Luqman: distance and Q2 | H p.3, genetic_distance bullet; H p.4, Q2; S PDF p.16 (13/15) | Why add numerator/count across chromosomes, then divide only once? |
| Harry: GIN and Q1 | H p.3, Index Structure and Q1; S PDF p.12 (10/15), Then: an index | How do we preserve every true match, including only-0/? patterns, and prove Q1 is faster? |
| Harry: build and integration | H p.4, Submission; H p.3, opening paragraph; S PDF p.8 (6/15); D/README.txt | Which files must install, and which tables can exist before the extension? |

For every Q1-Q5 result, also read H p.3, Test Data and Queries: SQL, result extract, plain-language explanation and EXPLAIN (ANALYZE, BUFFERS) commentary are required. S PDF p.12 illustrates Q1; the full five-query specification is in H pp.3-4.

Shared issue: H p.2 says three counts but lists four categories and a four-value example; S PDF p.11 also shows four. Confirm the final SQL signature with teaching staff.

## 16. Locate the data and deeper concepts

*Exact archive filenames, useful sections and the limits of the project slides.*

Extract Project/genomics-dataset.zip locally. It contains a genomics-dataset/ directory. Run its loading commands from that directory: load.sql uses relative data paths. The guide does not load data or change the supplied scripts.

| File inside D | Relevant contents | Who uses it |
| --- | --- | --- |
| README.txt | Steps 1-3: loading order; species IDs, animal counts and chromosome lengths; optional Going further section. | Everyone; Harry coordinates loading. |
| schema.sql | CREATE TABLE species, individual, raw_seq. Raw letters and chromosome regions are text. | Harry; YANIS for joins and validation. |
| load.sql | Three \copy commands and ANALYZE; loads species.csv, individual.csv and raw_seq.tsv. | Harry; all owners reproducing data. |
| tables.sql | CREATE TABLE individual_seq, reference_seq, individual_genotype. Requires the extension types first. | All owners; keep these exact names. |
| species.csv | id, name, chromosomes: per-species chromosome regions. | YANIS; Luqman for species grouping. |
| individual.csv | id, species, grp: animal identity, species and group. | Luqman Q2; Harry Q1; Mouaaz Q4. |
| raw_seq.tsv | ind_id, copy, chrom, letters; both chromosome copies, including unreadable N. | YANIS for DNA; Mouaaz for copy pairing. |

### Where the supplied project materials stop

The Project folder has one 18-page presentation and one 4-page handout. They specify behaviour and illustrate algorithms; they are not a complete tutorial on C pointers, PGXS, TOAST or GIN support functions. Do not search for a detailed implementation slide that is not there.

| Missing implementation detail | Next reading in the repository |
| --- | --- |
| C interface, ownership, custom types and TOAST | docs/sources.md: C functions; User-defined types. Start with docs/learning-guide.md. |
| Control/SQL packaging and Makefile / PGXS | docs/sources.md: Extension packaging; PGXS. See docs/architecture.md for our file map. |
| GIN keys, support functions and search modes | docs/sources.md: GIN indexes and extensibility. |
| Aggregate API and parallel-state details | S PDF p.14 gives pitfalls; docs/sources.md: User-defined aggregates. |

Use PostgreSQL documentation matching the verified course version. Optional future ideas are in S PDF p.17 (14/15), You can go further, and D/README.txt, Going further. They are outside the required team scope.

## Editing and rebuilding

Edit guide-content.json, then run python3 docs/team/build_guide.py from the repository root. Requires ReportLab; regenerates this Markdown and the PDF. Update the JSON source instead of editing generated sections independently.

This guide refines the initial architecture with owner-specific headers and ordered SQL fragments. All implementation files are still planned. Shared-interface decisions remain subject to C0 agreement.
