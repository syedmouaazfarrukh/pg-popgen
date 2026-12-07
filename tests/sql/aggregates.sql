-- Reference and distance tests.

-- Ties prefer A, then C, G and T.
SELECT reference(x) FROM (VALUES
                              (dna('1:1-3', 'ACG')),
                              (dna('1:1-3', 'CGT'))
                         ) AS t(x);

-- All copies have N at the third position.
SELECT reference(x) FROM (VALUES
                              (dna('1:1-5', 'ACNTA')),
                              (dna('1:1-5', 'ACNTA')),
                              (dna('1:1-5', 'ACNTA'))
                         ) AS t(x);

-- Different regions should raise an error.
SELECT reference(x) FROM (VALUES
                              (dna('1:1-5', 'ACGTA')),
                              (dna('1:1-6', 'ACGTAC'))
                         ) AS t(x);

-- Handout example: distance is 2/18.
SELECT genetic_distance(
               '1:1-10 0000000010'::genotype,
               '1:1-10 00100001?0'::genotype
       ) AS d;

-- Identical genotypes give zero.
SELECT genetic_distance(
               '1:1-5 00000'::genotype,
               '1:1-5 00000'::genotype
       ) AS d;

-- No known positions gives NULL.
SELECT genetic_distance(
               '1:1-3 ???'::genotype,
               '1:1-3 ???'::genotype
       ) AS d;

-- Different regions should raise an error.
SELECT genetic_distance(
               '1:1-5 00000'::genotype,
               '1:1-6 000000'::genotype
       ) AS d;
