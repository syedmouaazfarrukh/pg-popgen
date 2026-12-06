-- Five-minute team check. Requires an installed popgen extension.
\set ON_ERROR_STOP on
BEGIN;
SELECT current_database(), version();
DO $$
BEGIN
 IF substr('2:101-106 ACGTNA'::dna,'2:102-104'::genomic_region)::text IS DISTINCT FROM '2:102-104 CGT'
 THEN RAISE EXCEPTION 'YANIS: DNA slice failed'; END IF;
 IF genotype('1:1-3 AGN'::dna,'1:1-3 GGG'::dna,'1:1-3 AAA'::dna)::text IS DISTINCT FROM '1:1-3 12?'
 THEN RAISE EXCEPTION 'Mouaaz: constructor failed'; END IF;
 IF (SELECT ARRAY[n0,n1,n2,n_unknown] FROM counts('2:101-110 00100001?0'::genotype))
    IS DISTINCT FROM ARRAY[7,2,0,1]::bigint[] THEN RAISE EXCEPTION 'Mouaaz: counts failed'; END IF;
 IF (SELECT reference(d)::text FROM (VALUES ('1:1 A'::dna),('1:1 G'::dna),('1:1 A'::dna)) v(d)) IS DISTINCT FROM '1:1 A'
 THEN RAISE EXCEPTION 'Luqman: reference failed'; END IF;
 IF coalesce(abs((SELECT genetic_distance('1:1-3 001'::genotype,'1:1-3 011'::genotype))-1.0/6) > 1e-12, true)
 THEN RAISE EXCEPTION 'Luqman: distance failed'; END IF;
END $$;
CREATE TEMP TABLE team_gin(id int,gt genotype);
INSERT INTO team_gin VALUES (1,'1:1-3 01?'),(2,'1:1-3 000');
CREATE INDEX team_gin_idx ON team_gin USING gin(gt);
SET LOCAL enable_seqscan=off;
EXPLAIN (COSTS OFF) SELECT id FROM team_gin WHERE gt @> '1:2 1'::genotype;
SELECT id FROM team_gin WHERE gt @> '1:2 1'::genotype; -- 1
SELECT id FROM team_gin WHERE gt @> '1:3 0'::genotype; -- 2; stored ? is not zero
DO $$
BEGIN
 IF (SELECT array_agg(id ORDER BY id) FROM team_gin WHERE gt @> '1:2 1'::genotype)
    IS DISTINCT FROM ARRAY[1] THEN RAISE EXCEPTION 'Harry: indexed variant match failed'; END IF;
 IF (SELECT array_agg(id ORDER BY id) FROM team_gin WHERE gt @> '1:3 0'::genotype)
    IS DISTINCT FROM ARRAY[2] THEN RAISE EXCEPTION 'Harry/Mouaaz: zero recheck failed'; END IF;
 IF EXISTS(SELECT FROM team_gin WHERE gt @> '1:4 ?'::genotype)
 THEN RAISE EXCEPTION 'Harry/Mouaaz: outside region matched'; END IF;
END $$;
SELECT 'PASS: all four team components work together' AS result;
ROLLBACK;
