# Practice questions and change exercises

Attempt these before opening the [answer guide](answer-guide.md). Questions 1–12 can be discussed before implementation. Questions 13–24 become practical exercises as modules are built.

## Understand the purpose

1. PostgreSQL already stores `GATTACA`. Name three useful capabilities our extension adds, without claiming ordinary text cannot be queried.
2. Explain the difference between `make`, `make install`, and `CREATE EXTENSION popgen`.
3. Where does a registered C function execute? How is that different from a Python/Java client?
4. Which parts of the public PostDNA idea are required for the course?

## Predict results

5. How many positions are in `2:100-110`? Do `2:1-10` and `2:10-20` overlap? What if the second region is on chromosome 3?
6. Reference A, copies A/G: what is the genotype? Repeat for G/G and N/G.
7. Encode `0000011000` as runs. Does that guarantee fewer stored bytes for a ten-position value?
8. For `1:1-10 00100001?0`, compute counts in order 0, 1, 2, ?. What should get at position 9 return?
9. Does that value match `1:3-8 1????1`? Does a pattern requiring 0 at position 9 match?
10. For one reference position, inputs are A, C, N, C, A. Which letter wins? What if all inputs are N?
11. Compare genotypes `0000000010` and `00100001?0` over the same ten positions. Calculate numerator, known-position count and distance.
12. Chromosome A has 100 known positions and distance numerator 20. Chromosome B has 10 known positions and numerator 10. What is the combined distance? Why not average their distances equally?

## Read and change code

13. Trace a region input string through parsing, storage and the SQL `start` call. Identify the SQL registration and C entry point.
14. Add a region-length helper. List every file changed and three necessary tests.
15. Accept lowercase DNA and return a documented canonical form. Where should validation live?
16. Slice genotype `1:1-10 0000011000` to `1:4-8`. Derive the output text and runs before coding.
17. A genotype-count function converts the value to text before counting. Explain why a correct numerical result is still insufficient for this assignment.
18. An aggregate stores its state in memory freed after each input row. Explain the failure and the required ownership fix.
19. A serialization function copies a C structure including raw pointers. Why is that not a valid state transfer to another worker?
20. An index stores keys only for genotype 1 and 2. How could a query containing only 0 and ? go wrong? What must the design guarantee?

## Inspect evidence

21. A query plan shows a sequential scan even though the GIN index exists. Does that prove the index is broken? What evidence would you inspect?
22. Q3 is run with a maximum of four workers. Does that prove four workers ran? Where do you look?
23. Two animals have chromosomes of different lengths. How should Q4 combine unknown counts? How could averaging percentages mislead?
24. Stored genotypes use fewer bytes than two DNA copies. Is that alone proof of compression? What comparisons does Q5 require?

## Small mock evaluation

Choose one implemented component. Spend:
- Two minutes explaining its representation and purpose.
- Three minutes tracing a small input.
- Three minutes discussing a boundary or invalid input.
- Five minutes directing or making a small change and identifying the regression tests.

The examiner chooses the function. Do not rehearse only the easiest module. Record questions needing hints in the tracker rather than treating them as failures to hide.

## 🔌 Connections needed

Questions about code and plans require the corresponding implemented stage. The prediction exercises use only the examples on this page.
