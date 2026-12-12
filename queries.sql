-- Fraud Project 4: Fraud Rule Strategy, Evaluated by Dollars
-- Data: Sparkov simulated card transactions (Kaggle)
-- Tool: DuckDB. Put fraudTrain.csv and fraudTest.csv next to this file.
-- Approach: build rules on the training file, then check them on the test file.
-- Assumption: each flagged transaction costs $5 to review (edit review_cost below).
--             Fraud caught is counted as fully prevented.

CREATE OR REPLACE TABLE transactions AS SELECT * FROM read_csv_auto('fraudTrain.csv');
CREATE OR REPLACE TABLE transactions_test AS SELECT * FROM read_csv_auto('fraudTest.csv');

-- 1. Baseline: total fraud and fraud dollars in each file
SELECT 'train' AS dataset, COUNT(*) AS txns, SUM(is_fraud) AS frauds,
       ROUND(SUM(CASE WHEN is_fraud = 1 THEN amt END), 0) AS fraud_dollars
FROM transactions
UNION ALL
SELECT 'test', COUNT(*), SUM(is_fraud),
       ROUND(SUM(CASE WHEN is_fraud = 1 THEN amt END), 0)
FROM transactions_test;

-- 2. Amount threshold sweep (training file): find the best cutoff by net savings
WITH params AS (SELECT 5.0 AS review_cost),
th AS (SELECT * FROM (VALUES (100), (200), (300), (400), (500), (750), (1000)) AS t(threshold))
SELECT th.threshold,
       SUM(CASE WHEN t.amt > th.threshold THEN 1 ELSE 0 END)                          AS flagged,
       SUM(CASE WHEN t.amt > th.threshold AND t.is_fraud = 1 THEN 1 ELSE 0 END)       AS fraud_caught,
       ROUND(100.0 * SUM(CASE WHEN t.amt > th.threshold AND t.is_fraud = 1 THEN t.amt END)
             / SUM(CASE WHEN t.is_fraud = 1 THEN t.amt END), 1)                       AS pct_fraud_dollars_caught,
       ROUND(SUM(CASE WHEN t.amt > th.threshold AND t.is_fraud = 1 THEN t.amt ELSE 0 END)
             - p.review_cost * SUM(CASE WHEN t.amt > th.threshold THEN 1 ELSE 0 END), 0) AS net_savings
FROM transactions t
CROSS JOIN th
CROSS JOIN params p
GROUP BY th.threshold, p.review_cost
ORDER BY th.threshold;

-- 3. Compare four rules on both files by net savings
--    A = over $500 online | B = over $200 any category
--    C = over $200 at night (10pm-3am) | D = over $300 at night (10pm-3am)
WITH params AS (SELECT 5.0 AS review_cost),
all_txns AS (
    SELECT 'train' AS dataset, * FROM transactions
    UNION ALL
    SELECT 'test', * FROM transactions_test
),
flags AS (
    SELECT dataset, amt, is_fraud,
           (amt > 500 AND category IN ('shopping_net', 'misc_net'))            AS rule_a,
           (amt > 200)                                                         AS rule_b,
           (amt > 200 AND (EXTRACT(hour FROM trans_date_trans_time) >= 22
                        OR EXTRACT(hour FROM trans_date_trans_time) <= 3))     AS rule_c,
           (amt > 300 AND (EXTRACT(hour FROM trans_date_trans_time) >= 22
                        OR EXTRACT(hour FROM trans_date_trans_time) <= 3))     AS rule_d
    FROM all_txns
),
long_form AS (
    SELECT dataset, 'A: over $500 online' AS rule, rule_a AS flag, amt, is_fraud FROM flags
    UNION ALL SELECT dataset, 'B: over $200 any category', rule_b, amt, is_fraud FROM flags
    UNION ALL SELECT dataset, 'C: over $200 at night', rule_c, amt, is_fraud FROM flags
    UNION ALL SELECT dataset, 'D: over $300 at night', rule_d, amt, is_fraud FROM flags
)
SELECT l.dataset, l.rule,
       SUM(CASE WHEN l.flag THEN 1 ELSE 0 END)                                    AS flagged,
       SUM(CASE WHEN l.flag AND l.is_fraud = 1 THEN 1 ELSE 0 END)                 AS fraud_caught,
       ROUND(100.0 * SUM(CASE WHEN l.flag AND l.is_fraud = 1 THEN 1 ELSE 0 END)
             / SUM(l.is_fraud), 1)                                                AS pct_fraud_caught,
       ROUND(SUM(CASE WHEN l.flag AND l.is_fraud = 1 THEN l.amt ELSE 0 END)
             - p.review_cost * SUM(CASE WHEN l.flag THEN 1 ELSE 0 END), 0)        AS net_savings
FROM long_form l
CROSS JOIN params p
GROUP BY l.dataset, l.rule, p.review_cost
ORDER BY l.dataset, net_savings DESC;

-- 4. Sensitivity: does the best rule still win if reviews cost $15 instead of $5?
WITH params AS (SELECT 15.0 AS review_cost),
f AS (
    SELECT amt, is_fraud,
           (amt > 500 AND category IN ('shopping_net', 'misc_net'))            AS rule_a,
           (amt > 200)                                                         AS rule_b,
           (amt > 200 AND (EXTRACT(hour FROM trans_date_trans_time) >= 22
                        OR EXTRACT(hour FROM trans_date_trans_time) <= 3))     AS rule_c
    FROM transactions_test
)
SELECT 'A: over $500 online' AS rule,
       ROUND(SUM(CASE WHEN rule_a AND is_fraud = 1 THEN amt ELSE 0 END)
             - p.review_cost * SUM(CASE WHEN rule_a THEN 1 ELSE 0 END), 0) AS net_savings_test
FROM f CROSS JOIN params p GROUP BY p.review_cost
UNION ALL
SELECT 'B: over $200 any category',
       ROUND(SUM(CASE WHEN rule_b AND is_fraud = 1 THEN amt ELSE 0 END)
             - p.review_cost * SUM(CASE WHEN rule_b THEN 1 ELSE 0 END), 0)
FROM f CROSS JOIN params p GROUP BY p.review_cost
UNION ALL
SELECT 'C: over $200 at night',
       ROUND(SUM(CASE WHEN rule_c AND is_fraud = 1 THEN amt ELSE 0 END)
             - p.review_cost * SUM(CASE WHEN rule_c THEN 1 ELSE 0 END), 0)
FROM f CROSS JOIN params p GROUP BY p.review_cost;
