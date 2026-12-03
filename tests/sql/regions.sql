-- Regression tests for genomic_region (owner: YANIS).
-- Run with: make installcheck   (the extension is loaded by pg_regress)

-- input / output, singleton form
SELECT '2:1000-2000'::genomic_region, '2:7'::genomic_region, '2:7-7'::genomic_region;
SELECT ' 2:100-110 '::genomic_region;                  -- surrounding spaces are accepted
SELECT '2:7'::genomic_region = '2:7-7'::genomic_region AS singleton_equal;

-- accessors and length (inclusive: 2:100-110 has 11 positions)
SELECT chrom(r), start(r), "end"(r), length(r)
FROM (VALUES ('2:100-110'::genomic_region), ('2:7')) v(r);
SELECT genomic_region(3, 5, 9), genomic_region(3, 5, 5);

-- overlaps: a shared endpoint counts; other chromosome never overlaps
SELECT '2:1-10'::genomic_region && '2:10-20'::genomic_region AS shared_end,
       '2:1-10'::genomic_region && '2:11-20'::genomic_region AS adjacent,
       '2:1-10'::genomic_region && '3:1-10'::genomic_region  AS other_chrom,
       '2:5'::genomic_region    && '2:1-10'::genomic_region  AS point_inside;

-- containment
SELECT '2:1-100'::genomic_region @> '2:7'::genomic_region      AS contains_point,
       '2:7'::genomic_region <@ '2:1-100'::genomic_region      AS contained_point,
       '2:1-100'::genomic_region @> '2:1-100'::genomic_region  AS contains_itself,
       '2:1-100'::genomic_region @> '2:90-101'::genomic_region AS sticks_out,
       '2:1-100'::genomic_region @> '3:7'::genomic_region      AS other_chrom;

-- equality and ordering (chrom, start, end)
SELECT '2:1-10'::genomic_region = '2:1-10'::genomic_region  AS eq,
       '2:1-10'::genomic_region <> '2:1-11'::genomic_region AS ne,
       '2:1-10'::genomic_region = '3:1-10'::genomic_region  AS eq_other_chrom;
SELECT r FROM (VALUES ('3:1-5'::genomic_region), ('2:7'), ('2:1-100'), ('2:1-10'), ('10:1')) v(r)
ORDER BY r;
SELECT r, count(*) FROM (VALUES ('2:1-10'::genomic_region), ('2:1-10'), ('2:7')) v(r)
GROUP BY r ORDER BY r;

-- invalid input: each must raise an error
SELECT '2:2000-1000'::genomic_region;     -- start > end
SELECT '2:0-10'::genomic_region;          -- positions start at 1
SELECT '0:1-10'::genomic_region;          -- chromosomes start at 1
SELECT '2:-5'::genomic_region;            -- negative
SELECT '2:1-99999999999'::genomic_region; -- overflow
SELECT '2-1-10'::genomic_region;          -- missing colon
SELECT '2:1-10x'::genomic_region;         -- trailing garbage
SELECT 'chr2:1-10'::genomic_region;       -- not a number
SELECT ''::genomic_region;
SELECT genomic_region(2, 10, 1);
-- species chromosome text from the dataset casts directly
SELECT (ARRAY['1:1-40000','2:1-30000','3:1-20000'])[2]::genomic_region;
