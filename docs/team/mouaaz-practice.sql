-- Learning lab: predict each answer before executing its SELECT.
-- Uses only expressions and a connection-local temporary table.
\set ON_ERROR_STOP on
\pset null '[NULL]'
CREATE TEMP TABLE mo_practice(g genotype);
INSERT INTO mo_practice VALUES ('2:101-110 00100001?0');

\echo 'A. Stored value, region, length and counts'
SELECT g, region(g), length(g) FROM mo_practice;
SELECT c.* FROM mo_practice CROSS JOIN LATERAL counts(g) c;

\echo 'B. Absolute coordinates, unknown and outside'
SELECT get(g,101) AS first, get(g,103) AS third,
       get(g,109) AS unknown, get(g,100) AS outside FROM mo_practice;
SELECT substr(g,'2:103-108'::genomic_region) AS slice FROM mo_practice;

\echo 'C. Anchored patterns: predict each boolean'
SELECT g @> '2:103-108 1????1'::genotype AS matches,
       g @> '2:109 0'::genotype AS unknown_vs_zero,
       g @> '2:109 ?'::genotype AS wildcard,
       g @> '1:103-108 1????1'::genotype AS wrong_chromosome,
       g @> '2:111 ?'::genotype AS outside FROM mo_practice;

\echo 'D. Two copies plus reference'
SELECT genotype('1:1-6 ACGTAC'::dna, '1:1-6 ATGTNC'::dna,
                '1:1-6 ACGTAC'::dna) AS constructed;
SELECT genotype('1:1 A'::dna, '1:1 G'::dna, '1:1 C'::dna) AS both_differ;

\echo 'E. Q4: compare the weighted answer with an average of percentages'
WITH chromosomes(gt) AS (
  VALUES ('1:1-6 0100?0'::genotype), ('2:1-4 ????'::genotype)
)
SELECT sum(c.n_unknown)::numeric / sum(length(gt)) AS weighted_share,
       avg(c.n_unknown::numeric / length(gt)) AS average_of_shares
FROM chromosomes CROSS JOIN LATERAL counts(gt) c;

\echo 'F. Compression is data-dependent: compare two stored values'
CREATE TEMP TABLE mo_sizes(label text, g genotype);
INSERT INTO mo_sizes VALUES
 ('uniform', ('1:1-1000 ' || repeat('0',1000))::genotype),
 ('alternating', ('1:1-1000 ' || repeat('01',500))::genotype);
SELECT label, pg_column_size(g) AS stored_bytes,
       octet_length(g::text) AS text_bytes FROM mo_sizes ORDER BY label;

\echo 'G. SQL NULL is different from an unknown position inside a value'
SELECT length(NULL::genotype) IS NULL AS null_input,
       length('1:1 ?'::genotype) AS unknown_value_length;

-- Run the following separately in interactive psql. Each SHOULD raise an error:
-- SELECT '1:1-3 01'::genotype;
-- SELECT '1:1-3 013'::genotype;
-- SELECT substr('1:1-3 012'::genotype, '1:2-4'::genomic_region);
-- SELECT genotype('1:1 A'::dna, '1:1 A'::dna, '1:1 N'::dna);
