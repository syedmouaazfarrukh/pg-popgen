-- Input and output.
SELECT '1:1-10 00100001?0'::genotype;

-- Both forms describe one position.
SELECT '2:7 ?'::genotype, '2:7-7 0'::genotype;

-- Region and length.
SELECT region('2:101-110 00100001?0'::genotype), length('2:101-110 00100001?0'::genotype);

-- Read a known, unknown and out-of-range position.
SELECT get('2:101-110 00100001?0'::genotype,103),
       get('2:101-110 00100001?0'::genotype,109) IS NULL AS unknown,
       get('2:101-110 00100001?0'::genotype,100) IS NULL AS outside;

-- Expected counts: 7, 2, 0, 1.
SELECT * FROM counts('1:1-10 00100001?0'::genotype);

-- Slice through runs: expect 00110.
SELECT substr('1:1-10 0000011000'::genotype, '1:4-8');

-- Slice at the maximum coordinate.
SELECT substr('1:2147483645-2147483647 012'::genotype, '1:2147483647');

-- Patterns must match the values and region.
SELECT '1:1-10 00100001?0'::genotype @> '1:3-8 1????1'::genotype AS matches,
       '1:1-10 00100001?0'::genotype @> '1:9 0'::genotype AS unknown_not_zero,
       '1:1-10 00100001?0'::genotype @> '1:1-10 ??????????'::genotype AS wildcard,
       '1:1-10 00100001?0'::genotype @> '2:3-8 1????1'::genotype AS wrong_chrom,
       '1:1-10 00100001?0'::genotype @> '1:11 ?'::genotype AS outside;

-- NULL inputs return NULL.
SELECT length(NULL::genotype) IS NULL, get(NULL::genotype,1) IS NULL,
       (NULL::genotype @> '1:1 0'::genotype) IS NULL;

-- Invalid values and slices should raise errors.
SELECT '1:1-3 01'::genotype;
SELECT '1:1-3 013'::genotype;
SELECT '1:1-3012'::genotype;
SELECT '1:1-3 012 junk'::genotype;
SELECT '1:1-0 '::genotype;
SELECT '1:1-2147483648 0'::genotype;
SELECT ''::genotype;
SELECT substr('1:1-3 012'::genotype, '1:2-4');
SELECT substr('1:1-3 012'::genotype, '2:1-3');

-- Compare all 64 three-position genotypes with plain-text calculations.
CREATE TEMP TABLE gt_oracle AS
SELECT n, substr('012?',n/16+1,1) || substr('012?',(n/4)%4+1,1) ||
          substr('012?',n%4+1,1) AS s
FROM generate_series(0,63) n;
DO $$
DECLARE bad bigint;
BEGIN
  -- Count each symbol in the text.
  SELECT count(*) INTO bad FROM gt_oracle t
  CROSS JOIN LATERAL counts(('7:101-103 '||s)::genotype) c
  WHERE c.n0 <> length(s)-length(replace(s,'0',''))
     OR c.n1 <> length(s)-length(replace(s,'1',''))
     OR c.n2 <> length(s)-length(replace(s,'2',''))
     OR c.n_unknown <> length(s)-length(replace(s,'?',''));
  IF bad <> 0 THEN RAISE EXCEPTION 'counts oracle mismatches: %', bad; END IF;
  -- Compare every slice with text substr().
  SELECT count(*) INTO bad FROM gt_oracle t, generate_series(1,3) a,
       generate_series(a,3) b
  WHERE substr(('7:101-103 '||s)::genotype, genomic_region(7,100+a,100+b))::text
     <> format('7:%s %s', CASE WHEN a=b THEN (100+a)::text
                             ELSE (100+a)||'-'||(100+b) END, substr(s,a,b-a+1));
  IF bad <> 0 THEN RAISE EXCEPTION 'slice oracle mismatches: %', bad; END IF;
  -- Check get(), including NULL results.
  SELECT count(*) INTO bad FROM gt_oracle t, generate_series(1,3) k
  WHERE get(('7:101-103 '||s)::genotype,100+k) IS DISTINCT FROM nullif(substr(s,k,1),'?')::smallint;
  IF bad <> 0 THEN RAISE EXCEPTION 'get oracle mismatches: %', bad; END IF;
  -- Compare matching with a letter-by-letter check.
  SELECT count(*) INTO bad FROM gt_oracle g, gt_oracle p,
       generate_series(1,3) a, generate_series(a,3) b
  WHERE ((('7:101-103 '||g.s)::genotype @>
          (format('7:%s-%s %s',100+a,100+b,substr(p.s,a,b-a+1)))::genotype)
         IS DISTINCT FROM (NOT EXISTS (
            SELECT FROM generate_series(a,b) k
            WHERE substr(p.s,k,1)<>'?' AND substr(g.s,k,1)<>substr(p.s,k,1))));
  IF bad <> 0 THEN RAISE EXCEPTION 'pattern oracle mismatches: %', bad; END IF;
END $$;

-- Check short values and large stored values (TOAST).
CREATE TEMP TABLE gt_toast(g genotype);
INSERT INTO gt_toast VALUES ('1:1 0');

-- Five million zeros should use one run.
INSERT INTO gt_toast SELECT ('1:1-5000000 '||repeat('0',5000000))::genotype;

-- Alternating values need many runs.
INSERT INTO gt_toast SELECT ('2:101-100100 '||repeat('01?2',25000))::genotype;
SELECT region(g), length(g), (counts(g)).*,
       substr(g, genomic_region(chrom(region(g)), "end"(region(g)), "end"(region(g))))
FROM gt_toast ORDER BY length(g);

-- One run should stay small.
SELECT pg_column_size(g) < 100 AS single_run_compact FROM gt_toast WHERE length(g)=5000000;
