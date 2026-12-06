-- GIN operator class for genotype @> genotype.
-- Fixture: A has a 1 at position 2 and an unknown at position 5, B is all zero.
CREATE TABLE gin_t (id int PRIMARY KEY, g genotype);
INSERT INTO gin_t VALUES
  (1, '1:1-6 0100?0'),
  (2, '1:1-6 000000');

-- Truth without any index: single variant.
SELECT id FROM gin_t WHERE g @> '1:2 1'::genotype ORDER BY id;

-- Required zero against a stored unknown: only B matches.
SELECT id FROM gin_t WHERE g @> '1:5 0'::genotype ORDER BY id;

-- All-zero pattern: no keys, so the index must still return the candidates.
SELECT id FROM gin_t WHERE g @> '1:1-6 000000'::genotype ORDER BY id;

-- Wildcard-only pattern: it requires nothing, so both rows match.
SELECT id FROM gin_t WHERE g @> '1:1-6 ??????'::genotype ORDER BY id;

-- Pattern outside the stored region: nothing matches, even for a required zero.
SELECT id FROM gin_t WHERE g @> '1:7 0'::genotype ORDER BY id;

-- Mixed pattern: a required 0, a required 1 (the only key) and two wildcards.
SELECT id FROM gin_t WHERE g @> '1:1-4 01??'::genotype ORDER BY id;
-- same queries again, forced through the GIN index
CREATE INDEX gin_t_g_idx ON gin_t USING gin (g);
SET enable_seqscan = off;
SET enable_indexscan = off;
-- indexed: required one
SELECT id FROM gin_t WHERE g @> '1:2 1'::genotype ORDER BY id;
-- indexed: required zero against stored unknown
SELECT id FROM gin_t WHERE g @> '1:5 0'::genotype ORDER BY id;
-- indexed: all-zero pattern
SELECT id FROM gin_t WHERE g @> '1:1-6 000000'::genotype ORDER BY id;
-- indexed: wildcard-only pattern
SELECT id FROM gin_t WHERE g @> '1:1-6 ??????'::genotype ORDER BY id;
-- indexed: pattern outside region
SELECT id FROM gin_t WHERE g @> '1:7 0'::genotype ORDER BY id;
-- indexed: mixed pattern
SELECT id FROM gin_t WHERE g @> '1:1-4 01??'::genotype ORDER BY id;
-- the planner must really use the gin index
EXPLAIN (COSTS OFF) SELECT id FROM gin_t WHERE g @> '1:5 0'::genotype ORDER BY id;
