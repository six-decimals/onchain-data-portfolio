-- One eligible transfer per row. Amounts in whole units for the examples.
-- Route is a shorthand transcription of Ethereum USDC logs 240, 242, 243.
-- https://etherscan.io/tx/0x4f112cb6a1cb5565f36c30ad7e508c33703f952f6febfa68e8fdda80dfc3fe19#eventlog
-- Other examples are synthetic. For the full filter and raw units see movement.sql.
WITH transfers(tx, token, sender, recipient, amount) AS (
    VALUES
        ('route', 'USDC', 'A', 'B', 17),
        ('route', 'USDC', 'B', 'C', 17),
        ('route', 'USDC', 'C', 'D', 17),
        ('split', 'USDC', 'A', 'B', 100),
        ('split', 'USDC', 'A', 'C', 60),
        ('return', 'USDC', 'A', 'B', 100),
        ('return', 'USDC', 'B', 'A', 100),
        ('swap', 'USDC', 'A', 'B', 100),
        ('swap', 'USDT', 'B', 'A', 100)
),
legs AS (
    SELECT tx, token, sender AS account, -amount AS flow FROM transfers
    UNION ALL
    SELECT tx, token, recipient AS account, amount AS flow FROM transfers
),
balances AS (
    SELECT tx, token, account, SUM(flow) AS delta
    FROM legs GROUP BY tx, token, account
),
movement AS (
    SELECT tx, token, SUM(CASE WHEN delta > 0 THEN delta ELSE 0 END) AS net_credits,
           SUM(delta) AS residual
    FROM balances GROUP BY tx, token
),
gross AS (
    SELECT tx, token, SUM(amount) AS total, MAX(amount) AS largest
    FROM transfers GROUP BY tx, token
)
SELECT g.tx, g.token, g.total, g.largest, m.net_credits, m.residual
FROM gross AS g JOIN movement AS m ON g.tx = m.tx AND g.token = m.token
ORDER BY g.tx, g.token;
