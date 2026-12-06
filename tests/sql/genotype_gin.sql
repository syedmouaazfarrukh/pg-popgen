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
-- oracle: more rows, to compare index and sequential scan
CREATE TABLE gin_c (id int PRIMARY KEY, g genotype);
INSERT INTO gin_c VALUES
  (1, '1:1-6 0100?0'),
  (2, '1:1-6 000000'),
  (3, '2:1-6 011220'),
  (4, '1:3-8 ??????'),
  (5, '1:3-8 110200'),
  (6, '1:1-6 222222');
CREATE INDEX gin_c_g_idx ON gin_c USING gin (g);
-- oracle: patterns, run once with seq scans only and once through the index
CREATE TABLE gin_p (pid int PRIMARY KEY, p genotype);
INSERT INTO gin_p VALUES
  (1, '1:2 1'),
  (2, '1:3-4 11'),
  (3, '1:6 2'),
  (4, '2:3 1'),
  (5, '1:5 0'),
  (6, '1:3-6 ????'),
  (7, '1:9 0');
SET enable_seqscan = on;
SET enable_indexscan = off;
SET enable_bitmapscan = off;
CREATE TEMP TABLE r_seq AS
  SELECT p.pid, c.id FROM gin_p p JOIN gin_c c ON c.g @> p.p;
SET enable_seqscan = off;
SET enable_bitmapscan = on;
CREATE TEMP TABLE r_idx AS
  SELECT p.pid, c.id FROM gin_p p JOIN gin_c c ON c.g @> p.p;
-- the join must use the gin index on gin_c
EXPLAIN (COSTS OFF) SELECT p.pid, c.id FROM gin_p p JOIN gin_c c ON c.g @> p.p;
-- both directions must be empty
SELECT * FROM r_seq EXCEPT ALL SELECT * FROM r_idx;
SELECT * FROM r_idx EXCEPT ALL SELECT * FROM r_seq;
-- and the result must not be empty by accident
SELECT (SELECT count(*) FROM r_seq) AS seq_rows, (SELECT count(*) FROM r_idx) AS idx_rows;
-- maintenance: the index must follow UPDATE, DELETE and NULL
UPDATE gin_c SET g = '1:1-6 010000' WHERE id = 2;
DELETE FROM gin_c WHERE id = 6;
INSERT INTO gin_c VALUES (7, NULL);
-- after changes: one at position 2
SELECT id FROM gin_c WHERE g @> '1:2 1'::genotype ORDER BY id;
-- after changes: required zero at position 5
SELECT id FROM gin_c WHERE g @> '1:5 0'::genotype ORDER BY id;
-- after changes: two at position 6
SELECT id FROM gin_c WHERE g @> '1:6 2'::genotype ORDER BY id;
