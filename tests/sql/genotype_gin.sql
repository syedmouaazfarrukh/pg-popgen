-- Compare matching before and after creating a GIN index.
CREATE TABLE gin_t (id int PRIMARY KEY, g genotype);
INSERT INTO gin_t VALUES
  (1, '1:1-6 0100?0'),
  (2, '1:1-6 000000');

-- A required 1.
SELECT id FROM gin_t WHERE g @> '1:2 1'::genotype ORDER BY id;

-- A stored ? cannot match a required 0.
SELECT id FROM gin_t WHERE g @> '1:5 0'::genotype ORDER BY id;

-- All-zero pattern.
SELECT id FROM gin_t WHERE g @> '1:1-6 000000'::genotype ORDER BY id;

-- All-wildcard pattern.
SELECT id FROM gin_t WHERE g @> '1:1-6 ??????'::genotype ORDER BY id;

-- Out-of-range pattern.
SELECT id FROM gin_t WHERE g @> '1:7 0'::genotype ORDER BY id;

-- Mixed values and wildcards.
SELECT id FROM gin_t WHERE g @> '1:1-4 01??'::genotype ORDER BY id;

-- Repeat the same queries using GIN.
CREATE INDEX gin_t_g_idx ON gin_t USING gin (g);
SET enable_seqscan = off;
SET enable_indexscan = off;
SELECT id FROM gin_t WHERE g @> '1:2 1'::genotype ORDER BY id;
SELECT id FROM gin_t WHERE g @> '1:5 0'::genotype ORDER BY id;
SELECT id FROM gin_t WHERE g @> '1:1-6 000000'::genotype ORDER BY id;
SELECT id FROM gin_t WHERE g @> '1:1-6 ??????'::genotype ORDER BY id;
SELECT id FROM gin_t WHERE g @> '1:7 0'::genotype ORDER BY id;
SELECT id FROM gin_t WHERE g @> '1:1-4 01??'::genotype ORDER BY id;

-- the planner must really use the gin index
EXPLAIN (COSTS OFF) SELECT id FROM gin_t WHERE g @> '1:5 0'::genotype ORDER BY id;

-- Compare scans on several rows.
CREATE TABLE gin_c (id int PRIMARY KEY, g genotype);
INSERT INTO gin_c VALUES
  (1, '1:1-6 0100?0'),
  (2, '1:1-6 000000'),
  (3, '2:1-6 011220'),
  (4, '1:3-8 ??????'),
  (5, '1:3-8 110200'),
  (6, '1:1-6 222222');
CREATE INDEX gin_c_g_idx ON gin_c USING gin (g);

-- Try different patterns.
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

-- Confirm the comparison included matches.
SELECT (SELECT count(*) FROM r_seq) AS seq_rows, (SELECT count(*) FROM r_idx) AS idx_rows;

-- Check the index after updates, deletes and NULL inserts.
UPDATE gin_c SET g = '1:1-6 010000' WHERE id = 2;
DELETE FROM gin_c WHERE id = 6;
INSERT INTO gin_c VALUES (7, NULL);

-- after changes: one at position 2
SELECT id FROM gin_c WHERE g @> '1:2 1'::genotype ORDER BY id;

-- after changes: required zero at position 5
SELECT id FROM gin_c WHERE g @> '1:5 0'::genotype ORDER BY id;

-- after changes: two at position 6
SELECT id FROM gin_c WHERE g @> '1:6 2'::genotype ORDER BY id;
