-- Instructor check.sql, transcribed from the supplied two-page PDF.
-- Printed line wraps have been joined; tests and expected answers are unchanged.
-- Run: psql -d postgres -v ext=popgen -f tests/check.sql
-- This drops and recreates the scratch database dna_check.
\set QUIET on
\set VERBOSITY terse
\if :{?ext}
\else
  \echo 'Usage: psql -d postgres -v ext=<your_extension_name> -f check.sql'
  \quit
\endif
\pset tuples_only on
\pset format unaligned
SET client_min_messages = warning;
DROP DATABASE IF EXISTS dna_check;
CREATE DATABASE dna_check TEMPLATE template0;
\c dna_check
SET client_min_messages = warning;
\set ON_ERROR_STOP on
CREATE EXTENSION :"ext";
\set ON_ERROR_STOP off

CREATE FUNCTION pg_temp.t(name text, query text, expected text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
  got text;
BEGIN
  EXECUTE query INTO got;
  IF got IS NOT DISTINCT FROM expected THEN
    RETURN format('PASS     %s', name);
  END IF;
  RETURN format('FAIL     %s: got %s, expected %s', name, coalesce(got, 'NULL'), expected);
EXCEPTION
  WHEN undefined_function OR undefined_object THEN
    RETURN format('MISSING  %s: %s', name, SQLERRM);
  WHEN OTHERS THEN
    RETURN format('ERROR    %s: %s', name, SQLERRM);
END $$;

\echo '--- genomic_region'
SELECT pg_temp.t('type genomic_region', $$SELECT '2:1000-2000'::genomic_region::text$$, '2:1000-2000');
SELECT pg_temp.t('chrom', $$SELECT chrom('2:1000-2000'::genomic_region)$$, '2');
SELECT pg_temp.t('start', $$SELECT start('2:1000-2000'::genomic_region)$$, '1000');
SELECT pg_temp.t('end', $$SELECT "end"('2:1000-2000'::genomic_region)$$, '2000');
SELECT pg_temp.t('&& (overlaps)', $$SELECT '2:1-10'::genomic_region && '2:10-20'::genomic_region$$, 'true');
SELECT pg_temp.t('@> (contains)', $$SELECT '2:1-100'::genomic_region @> '2:7'::genomic_region$$, 'true');
SELECT pg_temp.t('<@ (contained in)', $$SELECT '2:7'::genomic_region <@ '2:1-100'::genomic_region$$, 'true');

\echo '--- dna'
SELECT pg_temp.t('type dna', $$SELECT '2:1001-1007 GATTACA'::dna::text$$, '2:1001-1007 GATTACA');
SELECT pg_temp.t('dna(region, text)', $$SELECT dna('2:1-7', 'GATTACA')::text$$, '2:1-7 GATTACA');
SELECT pg_temp.t('region(dna)', $$SELECT region('2:1001-1007 GATTACA'::dna)::text$$, '2:1001-1007');
SELECT pg_temp.t('length(dna)', $$SELECT length('2:1001-1007 GATTACA'::dna)$$, '7');
SELECT pg_temp.t('substr(dna, region)', $$SELECT substr('2:1001-1007 GATTACA'::dna, '2:1002-1004')::text$$, '2:1002-1004 ATT');

\echo '--- genotype'
SELECT pg_temp.t('type genotype', $$SELECT '1:1-10 00100001?0'::genotype::text$$, '1:1-10 00100001?0');
SELECT pg_temp.t('genotype(c1, c2, ref)', $$SELECT genotype('1:1-4 ACGT', '1:1-4 ACTA', '1:1-4 ACGT')::text$$, '1:1-4 0011');
SELECT pg_temp.t('region(genotype)', $$SELECT region('1:1-10 00100001?0'::genotype)::text$$, '1:1-10');
SELECT pg_temp.t('length(genotype)', $$SELECT length('1:1-10 00100001?0'::genotype)$$, '10');
SELECT pg_temp.t('get(genotype, pos)', $$SELECT get('1:1-10 00100001?0'::genotype, 3)$$, '1');
SELECT pg_temp.t('substr(genotype, region)', $$SELECT substr('1:1-10 00100001?0'::genotype, '1:2-4')::text$$, '1:2-4 010');
SELECT pg_temp.t('counts(genotype)', $$SELECT regexp_replace(counts('1:1-10 00100001?0'::genotype)::text, '[^0-9,]', '', 'g')$$, '7,2,0,1');
SELECT pg_temp.t('@> (genotype contains pattern)', $$SELECT '1:1-10 00100001?0'::genotype @> '1:3-8 1????1'::genotype$$, 'true');

\echo '--- aggregates'
SELECT pg_temp.t('reference(dna)', $$SELECT reference(s)::text FROM (VALUES ('1:1-4 ACGT'::dna), ('1:1-4 ACGA'), ('1:1-4 TCGA')) v(s)$$, '1:1-4 ACGA');
SELECT pg_temp.t('genetic_distance(genotype, genotype)', $$SELECT round(genetic_distance(a, b)::numeric, 4) FROM (VALUES ('1:1-4 0000'::genotype, '1:1-4 0002'::genotype), ('2:1-4 1?00', '2:1-4 0000')) v(a, b)$$, '0.2143');
