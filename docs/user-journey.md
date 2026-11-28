# The teacher's journey

This describes the intended finished submission. The repository currently contains documentation only.

![Teacher workflow through the future extension.](images/teacher-journey.png)

## Who does what?

| Step | Teacher / user action | System action | Evidence visible to the user |
|---|---|---|---|
| 1 | Receive submission and open README | Explain requirements and environment | Clear build instructions and source layout |
| 2 | Build and install in course image | Compile C and copy extension files | Successful build/install logs |
| 3 | Load supplied plain-text files | Fill species, individual and raw_seq | Row counts and valid metadata |
| 4 | Enable `popgen` in the target database | Register types/functions/operators | `CREATE EXTENSION` succeeds |
| 5 | Create typed tables and build DNA | Validate species chromosome regions and sequence lengths | individual_seq populated |
| 6 | Build references | Group all copies by species and chromosome | reference_seq populated |
| 7 | Build genotypes | Pair copies with the correct reference | individual_genotype populated |
| 8 | Build GIN index and update statistics | Prepare pattern-search candidates | Index exists; planner has statistics |
| 9 | Run tests and Q1–Q5 | Return results and execution evidence | SQL, result extracts, plans, timings and sizes |
| 10 | Ask explanations or request a change | Team traces and modifies relevant code | Re-run evidence and reasoned explanation |

Steps 3 and 4 can occur in either order. Raw data uses ordinary types. Typed tables require the extension. Do not load the raw data again merely because the extension was enabled.

## State diagram

```mermaid
stateDiagram-v2
    [*] --> EnvironmentReady: Obtain course image
    EnvironmentReady --> FilesInstalled: Build and install extension
    FilesInstalled --> ExtensionEnabled: CREATE EXTENSION popgen
    ExtensionEnabled --> RawDataLoaded: Load supplied plain-text data
    RawDataLoaded --> DNAReady: Create typed tables and validate sequences
    RawDataLoaded --> InputRejected: Invalid letters or region length
    InputRejected --> RawDataLoaded: Correct input and retry transaction
    DNAReady --> ReferenceReady: Aggregate by species and chromosome
    ReferenceReady --> GenotypesReady: Pair copies and compare to reference
    GenotypesReady --> IndexReady: Create GIN index and ANALYZE
    IndexReady --> EvidenceReady: Tests and Q1–Q5
    EvidenceReady --> [*]: Explain results at evaluation
    note right of RawDataLoaded
        Raw data can also be loaded before
        enabling the extension.
    end note
```

An input failure must not be reported as a successful complete import. Use explicit transactions where appropriate and report errors. A row-count mismatch is a reason to investigate before analysis.

## Dataset expectations

From the supplied dataset metadata, not from a completed import:

| Species | Animals | Chromosomes per animal | DNA rows (two copies) | Genotype rows |
|---|---:|---:|---:|---:|
| Wolf | 300 | 3 | 1,800 | 900 |
| Fox | 120 | 2 | 480 | 240 |
| Jackal | 120 | 4 | 960 | 480 |
| **Total** | **540** | — | **3,240** | **1,620** |

Expect nine reference rows (3 + 2 + 4). Each species has two equally sized groups. Row counts are sanity checks, not proof that content is correct.

## A user's query is not the extension itself

The teacher writes SQL using the functions we registered. PostgreSQL executes those functions inside the server and combines them with joins, filtering and aggregation. Our extension supplies meaning and algorithms; the user supplies the question.

For Q1, compare the same four-position pattern and wolf filter with and without GIN. For Q3, create equivalent serial and parallel reference results in separate test destinations so equality can be checked rather than assumed. Treat planner settings as experiment settings, not permanent defaults.

## Evidence handoff

Each query's result should answer a biological question and a database question:
- Biological: what did the computed result tell us under this simplified model?
- Database: which operations ran, which index/workers were actually used, and what was measured?

No expected animal IDs or timings are provided here because the extension has not been run.

## 🔌 Connections needed

The course image and locally supplied dataset enable this journey. Until implementation exists, the states above are a specification, not a deployment report.
