# Exercise answer guide

Use after attempting [the questions](exercises.md). These are conceptual answers, not a substitute for tracing the implementation we eventually write.

1. Domain validation, coordinate-aware operations, compact storage, genotype analysis, and specialised index support. Text can already be queried and constrained.
2. Compile; copy compiled/registration files into PostgreSQL locations; register installed objects in a particular database.
3. The PostgreSQL backend process. An ordinary client sends SQL from a separate application process.
4. None. The course scope ends at required types/functions, aggregates, GIN, tests, Q1–Q5 and presentation.
5. 11 positions. Shared endpoint 10 means overlap on chromosome 2. Different chromosomes do not overlap.
6. 1; 2; ?. Unknown is not equivalent to zero.
7. (0,5), (1,2), (0,3). A short value may cost more due to metadata and run lengths.
8. (7,2,0,1). get at position 9 returns SQL NULL.
9. Yes: positions 3 and 8 both contain 1. No: unknown at 9 does not satisfy a required 0.
10. A wins the readable-letter tie by the required order. All N gives N.
11. Nine jointly known positions. Differences of 1 at positions 3 and 8 give numerator 2; distance = 2 / (2 × 9) = 1/9.
12. (20 + 10) / (2 × (100 + 10)) = 30/220 ≈ 0.13636. Equal averaging would give (0.1 + 0.5)/2 = 0.3 and over-weight the shorter chromosome.
13. Text input function parses/validates, returns an internal region; SQL function mapping directs PostgreSQL to the C getter; getter returns a PostgreSQL integer. Identify actual file names once implemented.
14. Header if sharing a declaration, C implementation, SQL registration, test and expected evidence. Include a singleton, ordinary interval and extreme valid bounds/overflow reasoning.
15. Validate at every external construction path using a shared routine or equivalent consistent logic. Document whether output is uppercase; test invalid letters and length mismatch as well.
16. Positions 4–8 give 00110, region 1:4-8, runs (0,2),(1,2),(0,1).
17. It violates the rule to operate on runs without expansion. Count by adding run lengths to category totals.
18. Later calls access invalid memory. Aggregate state belongs in the aggregate memory context, with clearly owned allocations.
19. A pointer addresses memory in one process, not the other. Serialize contents and lengths; reconstruct owned state and validate the byte representation when deserializing.
20. No nonzero query keys does not mean no matches. The design must preserve all possible matches, use appropriate fallback/search behaviour, and enforce exact region/matching semantics, with recheck as needed.
21. The planner may estimate a scan is cheaper for a small table or broad pattern. Check operator-class support, statistics, query shape, actual row counts, plan and measured comparison. Q1 still requires demonstrated benefit.
22. Inspect the actual plan, including workers planned/launched and partial/final aggregation. A maximum is a limit, not a promise.
23. Sum unknowns across chromosomes and divide by total positions. Equal averaging over-weights shorter chromosomes.
24. No. There are two DNA copy rows but only one genotype row per individual/chromosome, and genotypes contain different information. Compare each stored representation against its own text form, by species, with pg_column_size and an explicit measurement method.

## Discussion prompts without a single prescribed answer

- Which DNA representation best fits the assignment's N handling and slicing benchmark?
- Which GIN keys are selective enough without excessive index size?
- How will we handle empty aggregate input and malformed constructors consistently?
- What evidence would justify an open-source release beyond the course?

Record the decision and its evidence rather than memorising a proposed design as fact.

## 🔌 Connections needed

Actual code and measurements are required to turn these conceptual answers into an implementation defence.
