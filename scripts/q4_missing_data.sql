-- Q4. Weight by positions across chromosomes, not an average of ratios.
-- Requires the completed course pipeline. Unknowns come from counts' fourth column.
\set ON_ERROR_STOP on
\echo === Q4: Missing data
-- Give the per-animal calculation a temporary name so we can reuse it below.
CREATE TEMP VIEW popgen_q4_totals AS
-- Group all chromosomes of the same individual together.
SELECT i.id AS ind_id, s.name AS species, i.grp,
       -- Add unknown positions and total positions across those chromosomes.
       sum(c.n_unknown) AS unknown_positions, sum(length(g.gt)) AS total_positions,
       -- Divide the totals, not the average of each chromosome's percentage.
       -- numeric keeps the fractional part; NULLIF avoids division by zero.
       sum(c.n_unknown)::numeric / NULLIF(sum(length(g.gt)), 0) AS unknown_share
-- Attach the animal and species labels so the result is easy to interpret.
FROM individual_genotype g JOIN individual i ON i.id = g.ind_id
JOIN species s ON s.id = i.species
-- For each genotype row, counts() gives four counters; c.n_unknown is the fourth.
CROSS JOIN LATERAL counts(g.gt) c
GROUP BY i.id, s.name, i.grp;
-- Actually run the query and show its plan, timing and buffer activity.
-- Sort largest missing share first, put undefined shares last, and use ID to break ties.
EXPLAIN (ANALYZE, BUFFERS)

-- Return only the five individuals with the highest missing share.
SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;

-- Run the same SELECT normally to display the five result rows.
SELECT * FROM popgen_q4_totals ORDER BY unknown_share DESC NULLS LAST, ind_id LIMIT 5;
-- Group-level context for interpreting what the top five actually share.
SELECT species, grp, count(*) AS individuals,
       -- Here an average is intentional: this is the mean of individual shares within a group.
       round(avg(unknown_share), 6) AS mean_individual_unknown_share
FROM popgen_q4_totals GROUP BY species, grp ORDER BY species, grp;
-- Remove only the temporary view; the stored genotypes are unchanged.
DROP VIEW popgen_q4_totals;
