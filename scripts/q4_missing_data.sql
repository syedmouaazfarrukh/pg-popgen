-- Mouaaz / Q4. Weight by positions across chromosomes, not an average of ratios.
-- Requires the completed course pipeline. Unknowns come from counts' fourth column.
\set ON_ERROR_STOP on
CREATE TEMP VIEW popgen_q4_totals AS
SELECT i.id AS ind_id, s.name AS species, i.grp,
       sum(c.n_unknown) AS unknown_positions, sum(length(g.gt)) AS total_positions,
       sum(c.n_unknown)::numeric / NULLIF(sum(length(g.gt)), 0) AS unknown_share
FROM individual_genotype g JOIN individual i ON i.id = g.ind_id
JOIN species s ON s.id = i.species
CROSS JOIN LATERAL counts(g.gt) c
GROUP BY i.id, s.name, i.grp;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;
SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;
-- Group-level context for interpreting what the top five actually share.
SELECT species, grp, count(*) AS individuals,
       round(avg(unknown_share), 6) AS mean_individual_unknown_share
FROM popgen_q4_totals GROUP BY species, grp ORDER BY species, grp;
DROP VIEW popgen_q4_totals;
