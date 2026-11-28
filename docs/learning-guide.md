# Learn while building

Our objective is to understand, defend and modify the code. Typing every character is not the objective, and merely recognising a generated explanation is not enough.

## Three roles

- **Implementer:** creates a small working change and its tests.
- **Explainer:** traces the input, internal representation, algorithm and output.
- **Reviewer:** asks questions, supplies edge cases and requests a modification.

Rotate the human roles. AI can assist with all three, but during an exercise the learner attempts the answer before requesting a solution.

## Minimum concepts at each step

| Topic | You should be able to explain |
|---|---|
| C basics | Struct, pointer, field access, loop, integer size, ownership, lifetime |
| PostgreSQL bridge | Datum, function arguments/returns, input/output functions, SQL registration, module declaration |
| Storage | Logical length versus allocated bytes; packed letters; runs; metadata |
| Memory | Why a per-row allocation may not survive an aggregate; why raw pointers cannot be sent to another process |
| Aggregates | Transition, combine, final and serialization; why merging preserves results |
| Indexes | Keys, candidate rows, recheck, scan baseline and selectivity |
| Performance | What EXPLAIN ANALYZE executes; buffers; variability; actual worker use |
| Scientific meaning | The reference and distance definitions; unknowns; why a close match is not proof of kinship |

Learn each concept when the corresponding component needs it. Do not proceed while a basic pointer or state-lifetime misunderstanding remains unresolved.

## Explain any function in six sentences

1. It receives…
2. The input is stored as…
3. It rejects…
4. It computes the answer by…
5. Its cost depends on…
6. We know it is correct because…

Then point to the relevant lines. For boilerplate, explain its role and where the documentation is; for algorithms, trace a concrete example.

## Modification practice

Before changing code, name:
- The behaviour that changes and the behaviour that must stay the same.
- The representation or algorithm affected.
- The C and SQL files affected.
- An example that currently fails and the expected new answer.
- The checks needed to catch a regression.

Use a scratch branch for exercises that deliberately depart from the assignment. Do not accidentally submit a changed reference tie-break rule.

## Understanding checkpoint

Score each item as **independent**, **with hints**, or **not yet**:
- Trace a valid input.
- Explain the important symbols.
- Handle an invalid input or boundary.
- Explain the design trade-off.
- Direct a small change.
- Interpret the test and benchmark evidence.

A passing test suite does not change “with hints” into “independent.” Revisit the explanation separately.

## 🔌 Connections needed

No services are needed for discussion questions. Executable exercises become available as their corresponding modules are implemented.
