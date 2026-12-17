-- DuneSQL example for a daily liquidation dashboard. UTC dates with events.
-- Source: https://dune.com/queries/8092290/ (one row per LiquidationCall).
-- Gate publication on rejected_key_rows = 0. Never turn a missing price into $0.
-- This intentionally prices more conservatively than the historical Q08 check.
WITH events AS (
    SELECT
        DATE_TRUNC('day', block_time) AS utc_day,
        DATE_TRUNC('minute', block_time) AS price_minute,
        tx_hash, evt_index, debt_asset, debt_amount, debt_decimals,
        COUNT(*) OVER (PARTITION BY tx_hash, evt_index) AS copies
    FROM query_8092290
),
price_keys AS (
    SELECT DISTINCT price_minute, debt_asset FROM events
),
quotes AS (
    SELECT
        p.minute AS price_minute, p.contract_address AS asset,
        COUNT(*) AS n_quotes,
        MAX(p.decimals) AS quote_decimals, MAX(p.price) AS usd_price
    FROM prices.usd AS p
    JOIN price_keys AS k
      ON p.minute = k.price_minute AND p.contract_address = k.debt_asset
    WHERE p.blockchain = 'ethereum'
      AND p.minute >= TIMESTAMP '2026-06-14 00:00:00'
      AND p.minute <  TIMESTAMP '2026-07-14 00:00:00'
    GROUP BY p.minute, p.contract_address
),
valued AS (
    SELECT
        e.utc_day, e.tx_hash,
        CASE WHEN e.copies = 1 AND e.tx_hash IS NOT NULL
                    AND e.evt_index IS NOT NULL THEN 1 ELSE 0 END AS valid_key,
        CASE WHEN q.n_quotes > 1 THEN 1 ELSE 0 END AS multiple_quotes,
        CASE WHEN q.n_quotes = 1 AND q.usd_price > 0
                  AND q.quote_decimals = e.debt_decimals
             THEN e.debt_amount * q.usd_price END AS debt_usd
    FROM events AS e
    LEFT JOIN quotes AS q
      ON e.price_minute = q.price_minute AND e.debt_asset = q.asset
)
SELECT
    utc_day,
    COUNT(*) AS source_rows,
    SUM(1 - valid_key) AS rejected_key_rows,
    SUM(valid_key) AS accepted_events,
    COUNT(DISTINCT CASE WHEN valid_key = 1 THEN tx_hash END) AS transactions,
    COUNT(CASE WHEN valid_key = 1 THEN debt_usd END) AS priced_events,
    SUM(CASE WHEN valid_key = 1 AND debt_usd IS NULL THEN 1 ELSE 0 END) AS unpriced_events,
    SUM(valid_key * multiple_quotes) AS events_with_multiple_quotes,
    SUM(CASE WHEN valid_key = 1 THEN debt_usd END) AS priced_debt_usd
FROM valued
GROUP BY utc_day
ORDER BY utc_day;
