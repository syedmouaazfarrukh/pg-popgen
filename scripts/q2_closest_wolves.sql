-- Q2: Find the three wolves closest to wolf 1.
\set ON_ERROR_STOP on
\echo === Q2: Closest wolves
CREATE OR REPLACE TEMP VIEW popgen_q2_distances AS
SELECT other.id AS other_id, other.grp AS other_group,
       genetic_distance(me_gt.gt, other_gt.gt) AS distance
FROM individual me
JOIN individual_genotype me_gt ON me_gt.ind_id = me.id
JOIN individual_genotype other_gt ON region(other_gt.gt) = region(me_gt.gt)
                                  AND other_gt.ind_id <> me.id
JOIN individual other ON other.id = other_gt.ind_id AND other.species = me.species
WHERE me.id = 1
GROUP BY other.id, other.grp;
SELECT id, species, grp FROM individual WHERE id = 1;
SELECT * FROM popgen_q2_distances ORDER BY distance NULLS LAST, other_id LIMIT 3;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM popgen_q2_distances ORDER BY distance NULLS LAST, other_id LIMIT 3;
