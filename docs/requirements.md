# Requirements and evidence map

Source of truth: **Population Genomics Database Extension, INFOH417 2026–2027**, supplied through the course. This page is a reading aid, not a replacement. Rechecked against all four handout pages on 2026-12-06. All implemented requirements and Q1–Q5 pass locally; Harry supplied raw final-main PostgreSQL 16.15 course-image evidence. See [final readiness](../results/final-readiness-2026-12-06.md) for the requirement checklist and remaining presentation/submission work.

## Custom types

| Component | Required behaviour | Evidence to collect |
|---|---|---|
| `genomic_region` | 1-based inclusive coordinates; singleton syntax; reject start > end; chrom/start/"end"; &&, @>, <@, = | Round trips, singleton equality, shared endpoint overlap, different chromosome rejection, invalid input |
| `dna` | A/C/G/T/N case-insensitive; exactly one letter per region position; constructor, region, length, substr | Input errors, case handling, region bounds and preserved coordinates |
| DNA access | Neither length nor substr unpacks the entire sequence | Five-million-letter example; length and 10-letter slice clearly faster than length(s::text); prevent constant-folding/measurement artefacts |
| `genotype` | Region plus 0/1/2/? stored as runs | Round trips, canonical runs, correct lengths, compression trade-offs |
| Genotype operations | region, length, get (NULL for ?), substr, counts, anchored @> | Compare against small expanded test oracle without expanding in production operations |

For region overlap, shared endpoints count: `2:1-10 && 2:10-20` is true. Region numbers match as well as interval coordinates.

For genotype containment, the pattern region must lie inside the stored region. At each non-? pattern position, values must be equal. Unknown in the stored value does not satisfy a required 0, 1 or 2.

## Construction and aggregates

- Populate `individual_seq` from `raw_seq`, obtaining each chromosome's region through the animal's species metadata. Wrong lengths must be rejected.
- `reference(dna)`: same region across inputs; count readable letters; ties A/C/G/T order; N only when every copy is unreadable. Group by species and chromosome.
- `genotype(c1,c2,ref)`: all three inputs cover the same region; count differing copies; ? when either copy has N; read stored representations and produce runs directly.
- `genetic_distance(g1,g2)`: same region within each chromosome pair and same species through query joins. Sum absolute differences where both are known; divide by twice the total jointly known positions. Return NULL if that count is zero. Work on runs.
- Both aggregates need transition, combine, final, serialization and deserialization for internal C states, with appropriate parallel-safe declarations.

## GIN

The operator class must support genotype `@>`. It may produce extra candidates but must not miss true matches, including patterns containing only 0 and ?. Show measurable speed benefit in Q1, while preserving identical result sets. A full scan remains the correctness baseline.

## Queries

| ID | Requirement |
|---|---|
| Q1 | Wolves with 1 at 2:16002, 2:16008, 2:16016, 2:16028; compare with/without GIN |
| Q2 | Rank other wolves against wolf 1; return three closest; check closest animal's group |
| Q3 | Reference construction with max_parallel_workers_per_gather 0 and 4; if necessary use parallel_setup_cost = 0 and min_parallel_table_scan_size = 0; inspect actual plans and compare equal results |
| Q4 | Top five individuals by total unknown count divided by total genotype length over all chromosomes; interpret their common feature from actual results |
| Q5 | By species, stored individual_seq and individual_genotype sizes using pg_column_size versus text-form sizes; explain when runs help/hurt |

Do not average per-chromosome missing fractions without weighting by length. Do not average per-chromosome distances without weighting by jointly known positions. For Q5, describe that DNA has two copies per chromosome and genotype has one; compression comparisons should primarily compare each representation with its own text form.

Every query requires SQL, a short result extract, plain-language explanation, and commented `EXPLAIN (ANALYZE, BUFFERS)` output.

## Submission and evaluation

One ZIP per group: extension source, SQL file, control file, Makefile supporting `make install` in the course image, SQL tests and Q1–Q5 evidence, and a technical presentation including important code samples.

The stated evaluation is based on the presentation, with code/tests available for checking. The grid gives equal listed weight to types, functions/operators, grouping functions, and indexing.

## Clarifications to record

1. **counts typo:** the handout says three outputs/columns but enumerates four categories and gives `{7,2,0,1}`. Implementing four counts is the consistent interpretation; confirm the final signature with the teaching team.
2. **Environment:** `course material/complex.pdf` p.1 names `info-h417-course-image:latest`; the supplied `build-extension.sh` restarts PostgreSQL 16. Harry supplied the final-main PG16.15 course-image run, image ID and raw logs in [course evidence](../results/course-image-check.md). The image artifact is still not installed locally; deadline must be checked on UV.
3. **Input edge behaviour:** define malformed/empty values, numeric overflow, null arguments and out-of-region get; consult the teaching team where expectations are ambiguous.
4. **Externally supplied reference N:** the normal pipeline implies both copies are N where the species reference is N. Unknown copies always produce ? per the project, even with a manually supplied N reference. The remaining case (two readable copies and N reference) is rejected as a documented team policy requiring clarification.

The [course alignment map](team/course-alignment.md) distinguishes explicit
project requirements, lab examples and our implementation decisions.

## 🔌 Connections needed

Teaching-team guidance resolves the environment and specification questions. These are tracked in [PROGRESS](../PROGRESS.md); no answers are assumed.
