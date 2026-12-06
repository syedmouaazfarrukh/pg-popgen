# pg-popgen
### Population genetics inside PostgreSQL — built to be understood

**Visual project and code guide:** open [README.html](README.html) locally in your
browser (`open README.html` on macOS). It includes the repository structure,
expandable source files, function-line links, your learning path and test commands.
GitHub displays HTML as source; the local file renders the guide without a server.
After code edits, refresh it with `python3 scripts/build_html_readme.py`.

**We are building a PostgreSQL extension that stores DNA and genotypes compactly and makes a small set of genetic analyses available through SQL.** This is the INFO-H417 Database Systems Architecture course project, 2026–2027.

> **Status (2026-12-06): all components integrated and tested for main.** Includes Harry's GIN, all three types and both parallel aggregates. Seven regression suites, 3,882 GIN/text/scan checks, independent course oracles and Q1–Q5 pass in provisional PostgreSQL 16.16. Learning comments are preserved. Harry’s final-main PostgreSQL 16.15 course-image logs are included. A source-package candidate is reproducible; the technical presentation and submission review remain. [Current evidence](results/final-readiness-2026-12-06.md) · [Short team test guide](docs/team/final-test-guide.md).

![Why teach PostgreSQL about DNA? Ordinary text, existing approaches, and the scope of our course contribution.](docs/images/problem-and-scope.png)

**Start here:** read this page → [follow the implementation plan](docs/implementation-plan.md) → [work through the exercises](docs/exercises.md). For the exact rules, use the course handout and our [requirements map](docs/requirements.md).

**Four-person team guide:** [download the 16-page PDF](output/pdf/pg-popgen-team-guide.pdf) or [read it online](docs/team/README.md). It proposes assignments for YANIS, Mouaaz, Luqman and Harry, with inputs/outputs, file ownership, acceptance tests, teach-back questions and shared integration checkpoints. Agree on interfaces and integrate throughout; everyone prepares to explain the complete codebase.

**Mouaaz's implementation practice:** [learn the genotype code, run the SQL lab, and prepare for questions](docs/team/mouaaz-practice.md).

**Study `genotype.c`:** [compact HTML function guide with expandable line-by-line explanations](docs/team/genotype-code-guide.html). Open locally in a browser; includes examples and a print/save-as-PDF button.

**Course alignment:** [match our code to the teacher's slides and labs](docs/team/course-alignment.md), including exact pages, justified differences and the remaining project requirements.

## What is wrong with storing `GATTACA` as text?

Nothing, if we only want to save and retrieve it. PostgreSQL already supports text, substring operations, constraints, and indexes. The harder question is:

> Which animals in this population share particular genetic differences at particular chromosome positions?

Answering that requires rules about regions, two chromosome copies, references, unknown values, and matching. We could implement those rules with SQL and application code. Our extension puts reusable operations and specialised storage inside PostgreSQL.

| Ordinary text | Our proposed DNA / genotype types |
|---|---|
| Stores characters such as `GATTACA` | Stores sequence data together with its genomic region |
| Allows arbitrary text unless we add constraints | Rejects unsupported letters and region/length mismatches |
| Provides general string operations | Adds region extraction, genotype counts, and genetic comparison |
| Has general storage and compression mechanisms | Adds a compact DNA representation and run-length-encoded genotypes |
| Supports general-purpose indexing strategies | Adds a GIN operator class for our anchored genotype-pattern search |

**A new type is not automatically faster or smaller.** Our tests must demonstrate correctness, and our measurements must show where the representation and index help. Plain PostgreSQL text is a valid baseline.

## What exists already?

We are implementing a focused version of an established idea: teach a database operations for a specialised kind of data.

- **Ordinary SQL and application code:** a valid approach when existing representations and functions are sufficient.
- **Specialised genomic tools:** BCFtools works with compressed and indexed VCF/BCF variant files. Researchers can analyse those files and combine the results with database records.
- **Biology extensions:** PostBIS is an existing sequence-oriented PostgreSQL project. Its existence does not establish compatibility or suitability for our course environment.
- **Related examples:** PostGIS adds geographic types and spatial operations; pgvector adds vector similarity search; RDKit's PostgreSQL extension supports chemical structures.

These are alternatives and precedents, not dependencies we must install. Links and the limits of these comparisons are in [sources](docs/sources.md).

## Why build our extension?

**For the course:** learn custom types, memory representation, compression, functions, parallel aggregates, index integration, and execution plans by building them.

**For a user:** keep genetic operations close to sample records, so one SQL query can combine an animal's species or group with a mutation-pattern condition.

**For us as developers:** be able to explain, test, and modify every part, including AI-assisted code. Passing tests is necessary; understanding why they pass is also part of the work.

This project does not perform diagnosis, discover the cause of a disease, or replace a complete genomics pipeline. Our distance is a specific comparison of simplified genotypes. A small distance alone does not prove a family relationship.

## The biology we need

The course model gives each animal two copies of each chromosome. DNA letters are `A C G T`; `N` means unreadable. A region such as `2:100-110` means chromosome 2, positions 100 through 110, **both ends included**.

A species reference contains the most common readable letter at each position. A genotype records how many of an animal's two copies differ from that reference.

| Reference | Copy 1 | Copy 2 | Genotype | Meaning |
|---|---|---|---|---|
| A | A | A | 0 | Neither copy differs |
| A | A | G | 1 | One copy differs |
| A | G | G | 2 | Both copies differ |
| A | N | G | ? | A copy is unreadable |

In a **stored genotype**, `?` means unknown. In a **query pattern**, `?` means “do not constrain this position.” Those roles are different.

Most genotype values are 0, so runs such as `0000011000` can be represented as `(0,5), (1,2), (0,3)`. Whether that saves bytes depends on run lengths and representation overhead.

## Exactly what we build

| Component | Purpose | Main evidence |
|---|---|---|
| `genomic_region` | Coordinates, equality, overlap, containment | Boundary and invalid-input tests |
| `dna` | Compact letters plus region; length and slicing | Correct results and small-access performance |
| `genotype` | Runs of 0, 1, 2, ?; counts, access, slicing, matching | Compare run operations with simple test oracles |
| `reference(dna)` aggregate | Reference per species and chromosome | Tie/unknown handling; serial/parallel agreement |
| `genotype(c1,c2,ref)` function | Convert two copies into genotype runs | Position-by-position examples |
| `genetic_distance(g1,g2)` aggregate | Compare two animals across chromosomes | Known-position arithmetic and merge correctness |
| GIN operator class for genotype `@>` | Accelerate anchored pattern searches | Same matches as a scan; Q1 timing and plans |

**Boundary:** three types, their required functions/operators, two parallel-capable aggregates, one GIN operator class, and Q1–Q5. The optional future project is described separately in [future/](future/README.md); it is not a team deliverable.

## How the extension's files work together

![Build and runtime flow: C, SQL, control metadata, and a Makefile become an installed extension that PostgreSQL calls from SQL.](docs/images/extension-lifecycle.png)

- **C files** implement representations and algorithms.
- **A shared header** describes structures used by multiple C files.
- **A versioned SQL file** registers types, functions, operators, aggregates, and the operator class.
- **A control file** identifies the extension and its version.
- **A PGXS Makefile** compiles the C files and installs the library and registration files.

Repository name: `pg-popgen`. SQL extension name: `popgen` (an SQL-friendly identifier). These are working names, not claims that package names are globally available.

Build/install with PostgreSQL 16 and its matching development tools ([without Docker](docs/native-install.md), or [Docker team guide](docs/team/final-test-guide.md)):

```sh
# Requires the matching PostgreSQL development tools.
make
make install
```

Then the user will enable the installed extension in their database:

```sql
-- Enables the currently installed components.
CREATE EXTENSION popgen;
```

`make` compiles code; `make install` copies files; `CREATE EXTENSION` registers the installed objects in one database. It does not compile C. [Architecture and file responsibilities →](docs/architecture.md)

## The teacher's journey through the finished project

The teacher is our first user: they receive the submission, build it in the course image, load the supplied data, and inspect reproducible answers.

![Teacher journey from receiving the project to loading data, deriving genotypes, building an index, and inspecting query evidence.](docs/images/teacher-journey.png)

The plain-text data can be loaded **before** the extension exists. Typed tables require the extension.

```mermaid
flowchart TD
    raw["raw_seq: letters as text"]
    metadata["species + individual: regions, species, groups"]
    dna["individual_seq: two DNA copies per animal/chromosome"]
    ref["reference_seq: one reference per species/chromosome"]
    gt["individual_genotype: one genotype per animal/chromosome"]
    results["Q1–Q5: results, plans, timings, sizes"]
    raw -->|"dna(region, letters)"| dna
    metadata -->|"validate species chromosome length"| dna
    dna -->|"reference aggregate"| ref
    dna -->|"pair copies 1 and 2"| gt
    ref -->|"compare against reference"| gt
    gt --> results
    dna --> results
    ref --> results
```

An example of the eventual SQL interface:

```sql
-- Requires the installed extension and populated course tables.
SELECT i.id
FROM individual AS i
JOIN individual_genotype AS g ON g.ind_id = i.id
WHERE i.species = 1
  AND i.grp = 2
  AND g.gt @> '2:16002-16008 1?????1'::genotype;
```

This asks for wolves in group 2 with genotype 1 at both specified positions. It is a two-position teaching example; **Q1 requires four positions**.

[Detailed journey, state transitions, and expected evidence →](docs/user-journey.md)

## The five investigations

| Query | Question | Evidence required |
|---|---|---|
| Q1 — Carriers | Which wolves match wolf 12 at 2:16002, 16008, 16016, 16028, all genotype 1? | Same results with/without GIN; plans and a measurable index benefit |
| Q2 — Closest matches | Which three other wolves are closest to wolf 1? Is the closest in its group? | Distance ranking, group comparison, plan |
| Q3 — Parallel reference | Do serial and parallel reference builds agree? | Settings 0 vs 4 workers, actual plan/workers, times, equal outputs |
| Q4 — Missing data | Which five animals have the greatest share of ? across their chromosomes? | Weighted counts, findings about what those animals share, plan |
| Q5 — Compression | How do stored DNA and genotype sizes compare with their text forms by species? | `pg_column_size` measurements, methodology, when runs win or lose |

For every query: save SQL, a short result extract, a plain-language explanation, and `EXPLAIN (ANALYZE, BUFFERS)` with commentary. Do not invent results or infer speed from an index's mere existence.

The submission contains the extension source/build files, SQL tests and query evidence, and a technical presentation. The handout says the jury evaluation is based on the presentation; source and tests are supporting material they can inspect.

## How we implement and learn

We use the same cycle for each small piece:

**Explain the behaviour → agree on a design → implement → test → explain it back → direct a small change.**

| Stage | Build | Learn |
|---|---|---|
| 0 | Verify course environment and build/test setup | Terminal, PostgreSQL server/client, PGXS, installation |
| 1 | Regions | C structures, pointers, parsing, validation, SQL registration |
| 2 | DNA | Variable-length storage, encoding, selective access |
| 3 | Genotype runs | Compression, iterators, slicing, wildcard semantics |
| 4 | Reference + genotype construction | Aggregate states, memory lifetime, parallel merging |
| 5 | Genetic distance | Two-run traversal and weighted aggregation |
| 6 | GIN integration | Candidate extraction, recheck, avoiding missed matches |
| 7 | Dataset, Q1–Q5, presentation | Measurement, execution plans, defensible explanations |

Each stage ends with working evidence and a team explanation. Building a component does not automatically mean everyone understands or has approved it.

Read the [implementation plan](docs/implementation-plan.md), [learning guide](docs/learning-guide.md), and [practice exercises](docs/exercises.md). Track work and unresolved decisions in [PROGRESS.md](PROGRESS.md).

## Repository guide

```text
pg-popgen/
├── README.md                     Team introduction
├── PROGRESS.md                   Honest status, decisions, next work
├── CONTRIBUTING.md               Small changes and review expectations
├── docs/
│   ├── requirements.md           Assignment rules and acceptance evidence
│   ├── architecture.md           Components and future code-file map
│   ├── implementation-plan.md    Build order and checkpoints
│   ├── user-journey.md           Teacher workflow and state diagram
│   ├── learning-guide.md         Concepts and explain-back routine
│   ├── exercises.md              Questions and modification tasks
│   ├── answer-guide.md           Separate self-check explanations
│   ├── sources.md                Course and external references
│   ├── team/                     Four-person guide and editable PDF source
│   └── images/                   Generated images and exact prompts
├── output/pdf/                   Printable team assignment guide
├── src/                          Region, DNA and genotype C implementations
├── include/                      Shared region, DNA and genotype APIs
├── sql/                          Ordered extension registration fragments
├── scripts/                      Dataset/workflow script plan
├── tests/                        Correctness and performance test plan
├── data/                         Dataset instructions; local files ignored
├── results/                      Evidence conventions; no invented results
├── presentation/                 Evaluation outline
└── future/
    └── README.md                 Optional PostDNA and reusable-skill scope
```

## First team discussion

Before implementation, each person should be able to answer:

1. What does a DNA type add beyond a text column?
2. Where is our C code executed?
3. Why does `2:100-110` contain 11 positions?
4. Why is unknown different from zero?
5. What must we prove before saying the index is faster?

Use the [team test guide](docs/team/final-test-guide.md), [native installation guide](docs/native-install.md), and [submission instructions](submission/README.md).

## 🔌 Connections needed

| Item | Why it is pending | What to provide | What becomes verifiable |
|---|---|---|---|
| Course environment | Final-main PG16.15 validated by Harry; raw logs included | Obtain the same image from the course for a local reproduction | Independently repeat the recorded checks |
| Dataset | Course files remain outside the repository | Obtain archive through the course and follow `data/README.md` | Q1–Q5 and expected table counts |
| GitHub remote | Connected to [syedmouaazfarrukh/pg-popgen](https://github.com/syedmouaazfarrukh/pg-popgen) | No further connection needed | Clone the complete source and evidence from main |
| Team presentation and final review | A source-package candidate is available; presentation is still an outline | Everyone prepares defence; Harry reviews packaging | Final deliverable review |
