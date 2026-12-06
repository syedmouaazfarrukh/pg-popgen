-- Direct examples, coordinate edges and malformed input.
-- Read a valid value and display it again: the region and letters should be preserved.
SELECT '1:1-10 00100001?0'::genotype;
-- A single position can be written as 2:7 or 2:7-7; output uses the shorter form.
SELECT '2:7 ?'::genotype, '2:7-7 0'::genotype;
-- Coordinates should stay 2:101-110 and the length should be 10.
SELECT region('2:101-110 00100001?0'::genotype), length('2:101-110 00100001?0'::genotype);
-- Position 103 is 1; position 109 is unknown; position 100 is outside the region.
SELECT get('2:101-110 00100001?0'::genotype,103),
       get('2:101-110 00100001?0'::genotype,109) IS NULL AS unknown,
       get('2:101-110 00100001?0'::genotype,100) IS NULL AS outside;
-- Expect seven zeros, two ones, no twos and one unknown.
SELECT * FROM counts('1:1-10 00100001?0'::genotype);
-- Clip through run boundaries: positions 4-8 should contain 00110.
SELECT substr('1:1-10 0000011000'::genotype, '1:4-8');
-- Check slicing at the largest supported coordinate without integer overflow.
SELECT substr('1:2147483645-2147483647 012'::genotype, '1:2147483647');
-- Check matching, stored unknowns, wildcard-only patterns, chromosome mismatch and bounds.
SELECT '1:1-10 00100001?0'::genotype @> '1:3-8 1????1'::genotype AS matches,
       '1:1-10 00100001?0'::genotype @> '1:9 0'::genotype AS unknown_not_zero,
       '1:1-10 00100001?0'::genotype @> '1:1-10 ??????????'::genotype AS wildcard,
       '1:1-10 00100001?0'::genotype @> '2:3-8 1????1'::genotype AS wrong_chrom,
       '1:1-10 00100001?0'::genotype @> '1:11 ?'::genotype AS outside;
-- STRICT functions/operators return NULL for NULL inputs without entering the C code.
SELECT length(NULL::genotype) IS NULL, get(NULL::genotype,1) IS NULL,
       (NULL::genotype @> '1:1 0'::genotype) IS NULL;
-- The following statements deliberately cause errors. Those errors are expected results.
-- Try wrong lengths/characters, missing separators, trailing junk and invalid regions.
SELECT '1:1-3 01'::genotype;
SELECT '1:1-3 013'::genotype;
SELECT '1:1-3012'::genotype;
SELECT '1:1-3 012 junk'::genotype;
SELECT '1:1-0 '::genotype;
SELECT '1:1-2147483648 0'::genotype;
SELECT ''::genotype;
SELECT substr('1:1-3 012'::genotype, '1:2-4');
SELECT substr('1:1-3 012'::genotype, '2:1-3');

-- Exhaustive 3-position oracle (64 strings, all values including unknown).
-- Generate every three-character sequence over 0/1/2/?: 4 x 4 x 4 = 64.
-- These plain-text answers are independent of our C run-processing code.
CREATE TEMP TABLE gt_oracle AS
SELECT n, substr('012?',n/16+1,1) || substr('012?',(n/4)%4+1,1) ||
          substr('012?',n%4+1,1) AS s
FROM generate_series(0,63) n;
DO $$
DECLARE bad bigint;
BEGIN
  -- Check counts by removing each character from the text and measuring the length difference.
  SELECT count(*) INTO bad FROM gt_oracle t
  CROSS JOIN LATERAL counts(('7:101-103 '||s)::genotype) c
  WHERE c.n0 <> length(s)-length(replace(s,'0',''))
     OR c.n1 <> length(s)-length(replace(s,'1',''))
     OR c.n2 <> length(s)-length(replace(s,'2',''))
     OR c.n_unknown <> length(s)-length(replace(s,'?',''));
  IF bad <> 0 THEN RAISE EXCEPTION 'counts oracle mismatches: %', bad; END IF;
  -- Try every valid start/end pair and compare our slice with normal text substr().
  SELECT count(*) INTO bad FROM gt_oracle t, generate_series(1,3) a,
       generate_series(a,3) b
  WHERE substr(('7:101-103 '||s)::genotype, genomic_region(7,100+a,100+b))::text
     <> format('7:%s %s', CASE WHEN a=b THEN (100+a)::text
                             ELSE (100+a)||'-'||(100+b) END, substr(s,a,b-a+1));
  IF bad <> 0 THEN RAISE EXCEPTION 'slice oracle mismatches: %', bad; END IF;
  -- Check each position; IS DISTINCT FROM also compares NULLs correctly.
  SELECT count(*) INTO bad FROM gt_oracle t, generate_series(1,3) k
  WHERE get(('7:101-103 '||s)::genotype,100+k) IS DISTINCT FROM nullif(substr(s,k,1),'?')::smallint;
  IF bad <> 0 THEN RAISE EXCEPTION 'get oracle mismatches: %', bad; END IF;
  -- Try stored/pattern pairs and each slice; compare @> with a character-by-character rule.
  SELECT count(*) INTO bad FROM gt_oracle g, gt_oracle p,
       generate_series(1,3) a, generate_series(a,3) b
  WHERE ((('7:101-103 '||g.s)::genotype @>
          (format('7:%s-%s %s',100+a,100+b,substr(p.s,a,b-a+1)))::genotype)
         IS DISTINCT FROM (NOT EXISTS (
            SELECT FROM generate_series(a,b) k
            WHERE substr(p.s,k,1)<>'?' AND substr(g.s,k,1)<>substr(p.s,k,1))));
  IF bad <> 0 THEN RAISE EXCEPTION 'pattern oracle mismatches: %', bad; END IF;
END $$;

-- Varlena short-header and out-of-line TOAST paths. Long runs and many short runs.
-- Store real rows to exercise PostgreSQL storage, including values too large for the main row.
CREATE TEMP TABLE gt_toast(g genotype);
INSERT INTO gt_toast VALUES ('1:1 0');
-- Five million zeros should collapse into one run.
INSERT INTO gt_toast SELECT ('1:1-5000000 '||repeat('0',5000000))::genotype;
-- Alternating values produce many short runs and exercise out-of-line storage.
INSERT INTO gt_toast SELECT ('2:101-100100 '||repeat('01?2',25000))::genotype;
SELECT region(g), length(g), (counts(g)).*,
       substr(g, genomic_region(chrom(region(g)), "end"(region(g)), "end"(region(g))))
FROM gt_toast ORDER BY length(g);
-- Check stored bytes, not text length: the single-run value should stay small.
SELECT pg_column_size(g) < 100 AS single_run_compact FROM gt_toast WHERE length(g)=5000000;
