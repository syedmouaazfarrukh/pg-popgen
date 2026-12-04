# Mouaaz's presentation notes

Use the [course alignment map](../docs/team/course-alignment.md) for precise
slide/lab references and a short defence grounded in the teacher's material.

## 1. What my component does

SQL `genotype` stores a genomic region and runs of 0,1,2,unknown. It supplies
access/slicing/counting/pattern matching and builds runs from two DNA copies plus
a reference. YANIS supplies regions/DNA; Luqman supplies real references/distance;
Harry supplies index candidate search.

## 2. Trace the representation

Input `1:1-10 00100001?0` -> six runs. Explain varlena, region, run count,
value/length, unknown code 3. Walk `get(...,3)`, counts `(7,2,0,1)` and one slice.
Show the builder's checks, merging and memory ownership in `src/genotype.c`.

## 3. Explain @>

Coordinates are anchored. Compare run overlaps, not individual positions. A `?`
in the pattern imposes no value restriction; a stored unknown cannot satisfy a
required zero. Show `genotype_matches`, including containment and both cursors.

## 4. Explain construction

Three DNA iterators yield one code each. Unknown copy gives unknown genotype;
otherwise add the two comparisons against reference. Append directly to runs.
Unknown-copy propagation takes precedence. Explain why mismatched regions are
rejected and why reference N with two readable copies is an explicitly rejected
out-of-pipeline case, not a quoted course rule.

## 5. Show measured evidence

Run genotype regressions and the small integration fixture. Show Q4's query,
weighted formula, plan and observed top five from the dated results file.
Until Luqman's aggregate arrives, label course-data references as an independent
test oracle; do not claim a complete production pipeline or parallel validation.

## 6. Answer a change request

Explain the exact lines and tests affected by changing the out-of-range policy,
adding a genotype category, or changing the coordinate convention. Do not change
shared contracts without coordinating with the other owners.
