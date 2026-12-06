-- A known-answer fixture using the real region/DNA/genotype code and scripts.
-- Reference values below are hand-calculated; no aggregate/GIN is simulated.
\set ON_ERROR_STOP on
DO $$ BEGIN
 IF popgen_version() <> 'popgen 1.0' THEN RAISE EXCEPTION 'module smoke function'; END IF;
END $$;
CREATE TEMP TABLE species(id smallint PRIMARY KEY, name text, chromosomes text[]);
CREATE TEMP TABLE individual(id int PRIMARY KEY, species smallint, grp smallint);
CREATE TEMP TABLE raw_seq(ind_id int, copy smallint, chrom smallint, letters text);
CREATE TEMP TABLE individual_seq(ind_id int, copy smallint, seq dna NOT NULL);
CREATE TEMP TABLE reference_seq(species smallint, seq dna NOT NULL);
CREATE TEMP TABLE individual_genotype(ind_id int, gt genotype NOT NULL);
INSERT INTO species VALUES (1,'fixture',ARRAY['1:1-6','2:1-4']);
INSERT INTO individual VALUES (1,1,1),(2,1,2);
INSERT INTO raw_seq VALUES
(1,1,1,'ACGTAC'),(1,2,1,'ATGTNC'),(2,1,1,'ACGTAC'),(2,2,1,'ACGTAC'),
(1,1,2,'NNNN'),(1,2,2,'AAAA'),(2,1,2,'AAAA'),(2,2,2,'AAAA');
\ir ../../scripts/10_build_sequences.sql
INSERT INTO reference_seq VALUES (1,'1:1-6 ACGTAC'),(1,'2:1-4 AAAA');
\ir ../../scripts/30_build_genotypes.sql
-- Repeat to test reproducible replacement rather than accumulating rows.
\ir ../../scripts/30_build_genotypes.sql
DO $$
DECLARE n bigint; missing_share numeric;
BEGIN
 IF (SELECT count(*) FROM individual_genotype) <> 4 THEN RAISE EXCEPTION 'row count'; END IF;
 IF (SELECT gt::text FROM individual_genotype WHERE ind_id=1 AND chrom(region(gt))=1)
    <> '1:1-6 0100?0' THEN RAISE EXCEPTION 'genotype mismatch'; END IF;
 SELECT count(*) INTO n FROM individual_genotype WHERE gt @> '1:2 1'::genotype;
 IF n <> 1 THEN RAISE EXCEPTION 'exact pattern mismatch'; END IF;
 SELECT sum(c.n_unknown)::numeric/sum(length(g.gt)) INTO missing_share
 FROM individual_genotype g CROSS JOIN LATERAL counts(g.gt) c WHERE ind_id=1;
 IF missing_share <> 0.5 THEN RAISE EXCEPTION 'weighted unknown share mismatch: %',missing_share; END IF;
END $$;
\ir ../../scripts/q4_missing_data.sql

-- Q5 must see temporary fixture tables on this same connection.
\ir ../../scripts/q5_compression.sql
