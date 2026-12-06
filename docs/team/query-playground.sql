-- Browser practice: select ONE query and click Run Query.
-- These examples need no tables. Change inputs and predict the result.

-- Read a genotype. Expected: 2:101-110 00100001?0
SELECT '2:101-110 00100001?0'::genotype;

-- Count positions. Expected: n0=7, n1=2, n2=0, n_unknown=1
SELECT * FROM counts('2:101-110 00100001?0'::genotype);

-- Fetch an absolute position. Expected: 1
SELECT get('2:101-110 00100001?0'::genotype, 103);

-- Unknown positions return SQL NULL.
SELECT get('2:101-110 00100001?0'::genotype, 109);

-- Clip a smaller region. Expected: 2:102-104 011
SELECT substr('2:101-106 00111?'::genotype, '2:102-104'::genomic_region);

-- Build a genotype from two copies and a reference. Expected: 1:1-6 0100?0
SELECT genotype('1:1-6 ACGTAC'::dna,
                '1:1-6 ATGTNC'::dna,
                '1:1-6 ACGTAC'::dna);

-- A question mark in the pattern accepts any value. Expected: true
SELECT '2:101-110 00100001?0'::genotype
       @> '2:103-108 1????1'::genotype AS matches;

-- Intentional error to try separately: three positions need three values.
-- SELECT '1:1-3 01'::genotype;
