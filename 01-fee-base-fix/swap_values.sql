-- Compare minute prices on both swap legs for the two largest divergences.
-- Purpose:
--   Inspect the two rows where dex.trades.amount_usd exceeds
--   the input-side valuation by more than 2x.
--   Compare the legacy value with both the sold-token and bought-token legs.

WITH params AS (
    SELECT
        TIMESTAMP '2026-06-14 00:00:00' AS start_time,
        TIMESTAMP '2026-07-14 00:00:00' AS end_time
),

base_trades AS (
    SELECT
        d.block_time,
        d.block_number,
        d.tx_hash,
        d.evt_index,
        d.project_contract_address AS pool,
        d.token_sold_address,
        d.token_bought_address,
        d.token_sold_symbol,
        d.token_bought_symbol,
        d.token_sold_amount,
        d.token_bought_amount,
        d.amount_usd
    FROM dex.trades d
    CROSS JOIN params p
    WHERE d.blockchain = 'ethereum'
      AND d.project = 'uniswap'
      AND d.version = '3'
      AND d.project_contract_address =
          0x80f8143fa056a063aaeecec3323aa3426262ddb2
      AND d.block_time >= p.start_time
      AND d.block_time < p.end_time
),

priced_legs AS (
    SELECT
        t.*,
        sold_price.price AS sold_token_price_usd,
        bought_price.price AS bought_token_price_usd
    FROM base_trades t
    LEFT JOIN prices.usd sold_price
        ON sold_price.blockchain = 'ethereum'
        AND sold_price.contract_address = t.token_sold_address
        AND sold_price.minute = DATE_TRUNC('minute', t.block_time)
    LEFT JOIN prices.usd bought_price
        ON bought_price.blockchain = 'ethereum'
        AND bought_price.contract_address = t.token_bought_address
        AND bought_price.minute = DATE_TRUNC('minute', t.block_time)
),

valued AS (
    SELECT
        *,
        CAST(amount_usd AS DECIMAL(38, 18))
            AS legacy_amount_usd,

        CASE
            WHEN token_sold_amount IS NOT NULL
             AND sold_token_price_usd IS NOT NULL
                THEN CAST(
                    CAST(token_sold_amount AS DECIMAL(30, 18))
                    *
                    CAST(sold_token_price_usd AS DECIMAL(18, 8))
                    AS DECIMAL(38, 18)
                )
            ELSE NULL
        END AS sold_side_usd,

        CASE
            WHEN token_bought_amount IS NOT NULL
             AND bought_token_price_usd IS NOT NULL
                THEN CAST(
                    CAST(token_bought_amount AS DECIMAL(30, 18))
                    *
                    CAST(bought_token_price_usd AS DECIMAL(18, 8))
                    AS DECIMAL(38, 18)
                )
            ELSE NULL
        END AS bought_side_usd
    FROM priced_legs
),

compared AS (
    SELECT
        *,
        CAST(
            ROUND(legacy_amount_usd, 6)
            AS DECIMAL(38, 6)
        ) AS legacy_amount_usd_6,

        CAST(
            ROUND(sold_side_usd, 6)
            AS DECIMAL(38, 6)
        ) AS sold_side_usd_6,

        CAST(
            ROUND(bought_side_usd, 6)
            AS DECIMAL(38, 6)
        ) AS bought_side_usd_6,

        CASE
            WHEN sold_side_usd > CAST(0 AS DECIMAL(38, 18))
                THEN CAST(legacy_amount_usd AS DOUBLE)
                     / CAST(sold_side_usd AS DOUBLE)
            ELSE NULL
        END AS legacy_to_sold_multiplier,

        CASE
            WHEN sold_side_usd > CAST(0 AS DECIMAL(38, 18))
             AND bought_side_usd IS NOT NULL
                THEN CAST(bought_side_usd AS DOUBLE)
                     / CAST(sold_side_usd AS DOUBLE)
            ELSE NULL
        END AS bought_to_sold_multiplier
    FROM valued
)

SELECT
    block_time,
    block_number,
    tx_hash,
    evt_index,
    pool,

    token_sold_symbol,
    token_sold_address,
    CAST(token_sold_amount AS DECIMAL(38, 18))
        AS token_sold_amount,
    CAST(sold_token_price_usd AS DECIMAL(38, 8))
        AS sold_token_price_usd,
    sold_side_usd_6,

    token_bought_symbol,
    token_bought_address,
    CAST(token_bought_amount AS DECIMAL(38, 18))
        AS token_bought_amount,
    CAST(bought_token_price_usd AS DECIMAL(38, 8))
        AS bought_token_price_usd,
    bought_side_usd_6,

    legacy_amount_usd_6,

    legacy_amount_usd_6 = sold_side_usd_6
        AS legacy_matches_sold_side_6dp,

    legacy_amount_usd_6 = bought_side_usd_6
        AS legacy_matches_bought_side_6dp,

    CAST(
        ROUND(legacy_to_sold_multiplier, 4)
        AS DECIMAL(38, 4)
    ) AS legacy_to_sold_multiplier,

    CAST(
        ROUND(bought_to_sold_multiplier, 4)
        AS DECIMAL(38, 4)
    ) AS bought_to_sold_multiplier,

    'MATERIAL_DIVERGENCE_NEEDS_LEG_SOURCE_CHECK'
        AS candidate_reason_code

FROM compared
WHERE legacy_to_sold_multiplier > 2.0
ORDER BY
    block_number,
    evt_index,
    tx_hash;
