-- Regression tests for dna (owner: YANIS).

-- input / output: case-insensitive input, upper-case output, N accepted
SELECT '2:1001-1007 GATTACA'::dna;
SELECT '2:1001-1007 gattaca'::dna;
SELECT '1:1-12 NNACGTNNNTNN'::dna;
SELECT '2:7 a'::dna;                                       -- singleton region

-- constructor, region, length
SELECT dna('2:1-7', 'GATTACA');
SELECT region('2:1001-1007 GATTACA'::dna), length('2:1001-1007 GATTACA'::dna);

-- substr keeps absolute coordinates
SELECT substr('2:1001-1007 GATTACA'::dna, '2:1002-1004');
SELECT substr('2:1001-1007 GATTACA'::dna, '2:1001-1007');  -- whole value
SELECT substr('2:1001-1007 GATTACA'::dna, '2:1007');       -- last letter
SELECT substr('1:1-12 NNACGTNNNTNN'::dna, '1:2-8');         -- cuts through N runs
SELECT substr('1:1-12 NNACGTNNNTNN'::dna, '1:3-6');         -- no N left

-- get: the letter at a position, NULL outside the region
SELECT get('1:1-12 NNACGTNNNTNN'::dna, 1), get('1:1-12 NNACGTNNNTNN'::dna, 4),
       get('1:1-12 NNACGTNNNTNN'::dna, 13) IS NULL AS outside;

-- equality: same region and same letters
SELECT '1:1-4 ACGT'::dna = '1:1-4 acgt'::dna  AS same,
       '1:1-4 ACGT'::dna = '1:1-4 ACGA'::dna  AS other_letter,
       '1:1-4 ACGT'::dna = '2:1-4 ACGT'::dna  AS other_region,
       substr('1:1-12 NNACGTNNNTNN'::dna, '1:3-6') = '1:3-6 ACGT'::dna AS slice_canonical;

-- invalid input: each must raise an error
SELECT dna('2:1-7', 'GAT');                                 -- wrong length
SELECT dna('2:1-3', 'GAX');                                 -- bad letter
SELECT '2:1-3 GA'::dna;                                     -- wrong length
SELECT '2:1-3GAT'::dna;                                     -- no space
SELECT '2:1-3 GA T'::dna;                                   -- text after the letters
SELECT substr('2:1001-1007 GATTACA'::dna, '2:1000-1002');   -- not inside
SELECT substr('2:1001-1007 GATTACA'::dna, '3:1002-1004');   -- other chromosome

-- substr agrees with a plain-text oracle on random sequences with N runs,
-- for every alignment of the 2-bit packing (offsets mod 4).
SELECT setseed(0.417);
CREATE TEMP TABLE rnd AS
SELECT i, string_agg(substr('ACGTNNACGT', 1 + floor(random() * 10)::int, 1), '' ORDER BY k) AS s
FROM generate_series(1, 20) i, generate_series(1, 300) k
GROUP BY i;
SELECT count(*) AS checked,
       count(*) FILTER (WHERE substr(dna('5:101-400', s), genomic_region(5, 100 + a, 100 + b))::text
                        <> format('5:%s %s',
                                  CASE WHEN a = b THEN (100 + a)::text ELSE (100 + a) || '-' || (100 + b) END,
                                  substr(s, a, b - a + 1))) AS wrong
FROM rnd, generate_series(1, 300, 7) a, LATERAL (VALUES (a), (a + 1), (a + 2), (a + 3), (a + 37), (300)) e(b)
WHERE b <= 300;
SELECT count(*) FILTER (WHERE dna('5:101-400', s)::text <> '5:101-400 ' || s) AS roundtrip_wrong
FROM rnd;

-- Long values: length and substr read only the bytes they need.
-- (timings are in tests/bench_dna.sql; here we only check the results)
CREATE TEMP TABLE long_dna (s dna);
INSERT INTO long_dna SELECT dna('1:1-5000000', repeat('ACGT', 1250000));
SELECT length(s), region(s), substr(s, '1:2500001-2500010'), substr(s, '1:4999999-5000000')
FROM long_dna;
SELECT pg_column_size(s) AS stored_bytes FROM long_dna;     -- 16-byte header + 1,250,000 bytes of 2-bit letters (TOAST, uncompressed)
