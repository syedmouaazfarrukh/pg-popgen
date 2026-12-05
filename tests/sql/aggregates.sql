-- Regression tests for reference(dna) and genetic_distance(genotype,genotype)
-- aggregates (owner: Luqman).
-- Run with: make installcheck

-- reference(dna): tie-break order is A > C > G > T
SELECT reference(x) FROM (VALUES
                              (dna('1:1-3', 'ACG')),
                              (dna('1:1-3', 'CGT'))
                         ) AS t(x);

-- reference(dna): a position is N only if every copy is unreadable there
SELECT reference(x) FROM (VALUES
                              (dna('1:1-5', 'ACNTA')),
                              (dna('1:1-5', 'ACNTA')),
                              (dna('1:1-5', 'ACNTA'))
                         ) AS t(x);

-- reference(dna): input copies must cover the same region
SELECT reference(x) FROM (VALUES
                              (dna('1:1-5', 'ACGTA')),
                              (dna('1:1-6', 'ACGTAC'))
                         ) AS t(x);

-- genetic_distance: handout example, 9 known positions, 2 differ -> 2/18
SELECT genetic_distance(
               '1:1-10 0000000010'::genotype,
               '1:1-10 00100001?0'::genotype
       ) AS d;

-- genetic_distance: identical genotypes -> 0
SELECT genetic_distance(
               '1:1-5 00000'::genotype,
               '1:1-5 00000'::genotype
       ) AS d;

-- genetic_distance: both unknown everywhere -> NULL (count = 0)
SELECT genetic_distance(
               '1:1-3 ???'::genotype,
               '1:1-3 ???'::genotype
       ) AS d;

-- genetic_distance: inputs must cover the same region
SELECT genetic_distance(
               '1:1-5 00000'::genotype,
               '1:1-6 000000'::genotype
       ) AS d;