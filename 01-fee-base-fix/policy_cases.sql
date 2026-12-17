-- Proposed guard for future runs. Historical queries 8072957, 8075341 and
-- 8080408 remain unchanged. Use DECIMAL inputs. Compare at six places only
-- for selection and classification. Retain full precision for fee arithmetic.
WITH examples(case_id, old_base, input_base, expected) AS (
    VALUES
        ('missing_old', NULL, 10.0000000, 'REVIEW_MISSING_BASE'),
        ('missing_input', 10.0000000, NULL, 'REVIEW_MISSING_BASE'),
        ('rounding', 2.0000004, 1.0000000, 'REVALUE'),
        ('above', 2.0000010, 1.0000000, 'REVALUE_GT_100PCT'),
        ('increase', 1.0000000, 1000.0000000, 'REVALUE'),
        ('no_change', 1.0000004, 1.0000000, 'KEEP'),
        ('zero_input', 1.0000000, 0.0000000, 'REVIEW_NONPOSITIVE_INPUT')
),
compared AS (
    SELECT case_id, expected, ROUND(old_base, 6) AS old_6,
           ROUND(input_base, 6) AS input_6
    FROM examples
),
classified AS (
    SELECT case_id, expected,
        CASE WHEN old_6 IS NULL OR input_6 IS NULL THEN 'REVIEW_MISSING_BASE'
             WHEN input_6 <= 0 THEN 'REVIEW_NONPOSITIVE_INPUT'
             WHEN old_6 = input_6 THEN 'KEEP'
             WHEN ABS(old_6 - input_6) > input_6 THEN 'REVALUE_GT_100PCT'
             ELSE 'REVALUE' END AS decision
    FROM compared
)
SELECT case_id, expected, decision, decision = expected AS ok
FROM classified ORDER BY case_id;
