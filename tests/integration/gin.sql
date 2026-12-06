-- Independent text oracle: all short words, shifted regions and chromosomes.
-- Expansion belongs only in this test oracle, not the C matching operation.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL jit = off;
CREATE TABLE gin_oracle_rows(id serial PRIMARY KEY, ch int, lo int, letters text, g genotype);
CREATE INDEX gin_oracle_idx ON gin_oracle_rows USING gin(g);
INSERT INTO gin_oracle_rows(ch,lo,letters)
SELECT ch,lo,a||b||c FROM unnest(ARRAY['0','1','2','?']) a
CROSS JOIN unnest(ARRAY['0','1','2','?']) b
CROSS JOIN unnest(ARRAY['0','1','2','?']) c
CROSS JOIN unnest(ARRAY[1,2]) ch CROSS JOIN unnest(ARRAY[1,3]) lo;
-- Cross the signed-bigint key boundary and maximum chromosome/position values.
INSERT INTO gin_oracle_rows(ch,lo,letters)
SELECT ch,2147483645,s FROM unnest(ARRAY[1073741823,1073741824,2147483647]) ch
CROSS JOIN unnest(ARRAY['12?','121','122']) s;
INSERT INTO gin_oracle_rows(ch,lo,letters) VALUES
 (1,1,repeat('12',5000)), (1,1,repeat('0',10000)),
 (1,1,repeat('?',10000)), (1,1,NULL);
UPDATE gin_oracle_rows SET g=(ch||':'||lo||'-'||(lo+(length(letters)-1))||' '||letters)::genotype;
ANALYZE gin_oracle_rows;
CREATE TEMP TABLE gin_oracle_patterns(ch int,lo int,letters text,p genotype);
WITH RECURSIVE words(s) AS (
 SELECT unnest(ARRAY['0','1','2','?'])
 UNION ALL SELECT s||v FROM words CROSS JOIN unnest(ARRAY['0','1','2','?']) v WHERE length(s)<3
)
INSERT INTO gin_oracle_patterns(ch,lo,letters)
SELECT ch,lo,s FROM words CROSS JOIN generate_series(1,3) ch CROSS JOIN generate_series(1,5) lo;
INSERT INTO gin_oracle_patterns(ch,lo,letters)
SELECT ch,2147483645,s FROM unnest(ARRAY[1073741823,1073741824,2147483647]) ch
CROSS JOIN unnest(ARRAY['12?','120','???','1','?','2??','121','122','??1','??2']) s;
INSERT INTO gin_oracle_patterns(ch,lo,letters) VALUES
 (1,9999,'12'),(1,9999,'00'),(1,9999,'??'),(1,10000,'1?');
UPDATE gin_oracle_patterns SET p=(ch||':'||lo||'-'||(lo+(length(letters)-1))||' '||letters)::genotype;
DO $$
DECLARE pat record; expected int[]; actual int[]; plan json; phase int; checked int:=0;
BEGIN
 FOR phase IN 1..3 LOOP
  IF phase=2 THEN
   UPDATE gin_oracle_rows SET letters='???',g='1:1-3 ???' WHERE ch=1 AND lo=1 AND letters='012';
   DELETE FROM gin_oracle_rows WHERE ch=2 AND letters='222';
   INSERT INTO gin_oracle_rows(ch,lo,letters,g) VALUES (2,1,'000','2:1-3 000'),(1,1,NULL,NULL);
  END IF;
  IF phase=3 THEN PERFORM gin_clean_pending_list('gin_oracle_idx'::regclass); END IF;
  FOR pat IN SELECT * FROM gin_oracle_patterns LOOP
   -- Ordinary text/coordinate oracle: no custom @>, get or substr calls.
   SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) INTO expected
   FROM gin_oracle_rows r WHERE r.ch=pat.ch AND r.lo<=pat.lo
    AND r.lo::bigint+length(r.letters)>=pat.lo::bigint+length(pat.letters)
    AND substring(r.letters FROM pat.lo-r.lo+1 FOR length(pat.letters))
        ~ ('^'||replace(pat.letters,'?','.')||'$');
   PERFORM set_config('enable_seqscan','on',true);
   PERFORM set_config('enable_bitmapscan','off',true);
   PERFORM set_config('enable_indexscan','off',true);
   EXECUTE 'SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) FROM gin_oracle_rows WHERE g @> $1'
     INTO actual USING pat.p;
   IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'Sequential/oracle mismatch: %',pat.p; END IF;
   PERFORM set_config('enable_seqscan','off',true);
   PERFORM set_config('enable_bitmapscan','on',true);
   EXECUTE 'EXPLAIN (FORMAT JSON) SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) FROM gin_oracle_rows WHERE g @> $1' INTO plan USING pat.p;
   IF position('gin_oracle_idx' in plan::text)=0 OR position('Bitmap Index Scan' in plan::text)=0 THEN
    RAISE EXCEPTION 'GIN not exercised for %: %',pat.p,plan;
   END IF;
   EXECUTE 'SELECT coalesce(array_agg(id ORDER BY id),ARRAY[]::int[]) FROM gin_oracle_rows WHERE g @> $1'
     INTO actual USING pat.p;
   IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'GIN/oracle mismatch: %',pat.p; END IF;
   checked:=checked+1;
  END LOOP;
 END LOOP;
 RAISE NOTICE 'PASS: % pattern checks, each comparing text oracle, sequential scan and verified GIN plan; before/after writes and pending-list cleanup',checked;
END $$;
ROLLBACK;
