-- This gate MUST fail while aggregates/GIN are absent. A component pass is not
-- full-project readiness. Run before the full dataset Q1-Q5 and presentation gate.
\set ON_ERROR_STOP on
DO $$
DECLARE missing text;
BEGIN
 SELECT string_agg(signature, ', ') INTO missing
 FROM (VALUES ('reference(dna)'),('genetic_distance(genotype,genotype)')) v(signature)
 WHERE NOT EXISTS (SELECT FROM pg_aggregate WHERE aggfnoid=to_regprocedure(signature));
 IF missing IS NOT NULL THEN RAISE EXCEPTION 'Full integration blocked: missing aggregates %',missing; END IF;
 IF NOT EXISTS (
   SELECT FROM pg_opclass c JOIN pg_am a ON a.oid=c.opcmethod
   JOIN pg_amop m ON m.amopfamily=c.opcfamily
   WHERE a.amname='gin' AND c.opcintype='genotype'::regtype
     AND m.amopopr='@>(genotype,genotype)'::regoperator
 ) THEN RAISE EXCEPTION 'Full integration blocked: genotype GIN @> operator class missing'; END IF;
END $$;
