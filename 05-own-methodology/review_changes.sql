-- Frozen aggregates from https://dune.com/queries/8233932 (Q11B).
-- Run offline or on Dune. The three rules are nested, the cohort is fixed,
-- and only the binary cost flag changes. Output describes counts, not identities.
WITH counts(step, gate, cohort, cost_flags, zero_hits, one_hit, in_review) AS (
    VALUES
        (1, '50%', 399930, 142666, 246237, 147761, 5932),
        (2, '25%', 399930, 167516, 222271, 170850, 6809),
        (3, 'any', 399930, 220652, 172177, 218057, 9696)
),
pairs AS (
    SELECT a.step AS i, b.step AS j, a.gate AS old_gate, b.gate AS new_gate,
           b.cost_flags - a.cost_flags AS more_flags,
           a.zero_hits - b.zero_hits AS zero_to_one,
           b.in_review - a.in_review AS one_to_two,
           b.one_hit - a.one_hit AS net_one_hit,
           a.cohort = b.cohort
             AND a.cohort = a.zero_hits + a.one_hit + a.in_review
             AND b.cohort = b.zero_hits + b.one_hit + b.in_review AS valid_totals
    FROM counts AS a JOIN counts AS b ON a.step < b.step
)
SELECT old_gate, new_gate, more_flags, zero_to_one, one_to_two,
       more_flags - zero_to_one - one_to_two AS already_in_review,
       valid_totals AND net_one_hit = zero_to_one - one_to_two
         AND zero_to_one >= 0 AND one_to_two >= 0
         AND more_flags >= zero_to_one + one_to_two AS consistent
FROM pairs
ORDER BY i, j;
