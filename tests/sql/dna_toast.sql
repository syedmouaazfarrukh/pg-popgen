-- Review follow-up: large out-of-line DNA with N runs, including worst-case
-- isolated Ns. Compare slices at every packing alignment with a text oracle.
CREATE TEMP TABLE dna_toast_oracle(s text, d dna);
INSERT INTO dna_toast_oracle
SELECT s, dna('6:101-100100',s)
FROM (VALUES (repeat('AN',50000)),
             (repeat('ACGT',10000)||repeat('N',20000)||repeat('TGCA',10000))) v(s);
DO $$
DECLARE bad bigint;
BEGIN
 SELECT count(*) INTO bad FROM dna_toast_oracle t,
   (VALUES (1,1),(1,10),(2,11),(3,12),(4,13),(39999,40005),
           (59999,60005),(99990,100000)) q(a,b)
 WHERE substr(d,genomic_region(6,a+100,b+100))::text <>
       format('6:%s %s',CASE WHEN a=b THEN (a+100)::text ELSE (a+100)||'-'||(b+100) END,
              substr(s,a,b-a+1));
 IF bad <> 0 THEN RAISE EXCEPTION 'toasted DNA/N-run slice mismatches: %',bad; END IF;
END $$;
SELECT count(*) AS tested_values, bool_and(length(d)=100000) AS lengths_correct
FROM dna_toast_oracle;
