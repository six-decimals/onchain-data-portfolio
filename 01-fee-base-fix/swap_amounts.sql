-- Check integer quantities in two decoded Swap events before pricing.
-- Purpose:
--   Compare decoded Uniswap V3 Swap integers with dex.trades raw token amounts.
--   No USD price or token-decimal assumption is used in the equality checks.

WITH target_transactions AS (
    SELECT tx_hash
    FROM (
        VALUES
            (0xb1a43313b51512b45fc5d921838a8a6427266f4326e5d82cde7cdbe02daa3349),
            (0x8e9729a99617f32f9a235ed315bc5affd9749547c5d2bda50c8166648211293e)
    ) AS t(tx_hash)
),

raw_swaps AS (
    SELECT
        s.contract_address AS pool,
        s.evt_block_time,
        s.evt_block_number,
        s.evt_tx_index,
        s.evt_tx_hash,
        s.evt_index,
        s.amount0,
        s.amount1,
        s.sqrtpricex96,
        s.tick,
        s.liquidity,
        s.sender,
        s.recipient
    FROM uniswap_v3_ethereum.uniswapv3pool_evt_swap s
    INNER JOIN target_transactions t
        ON s.evt_tx_hash = t.tx_hash
    WHERE s.contract_address =
        0x80f8143fa056a063aaeecec3323aa3426262ddb2
),

dex_rows AS (
    SELECT
        d.block_time,
        d.block_number,
        d.tx_hash,
        d.evt_index,
        d.project_contract_address AS pool,
        d.token_bought_address,
        d.token_sold_address,
        d.token_bought_symbol,
        d.token_sold_symbol,
        d.token_bought_amount,
        d.token_sold_amount,
        d.token_bought_amount_raw,
        d.token_sold_amount_raw,
        d.amount_usd
    FROM dex.trades d
    INNER JOIN target_transactions t
        ON d.tx_hash = t.tx_hash
    WHERE d.blockchain = 'ethereum'
      AND d.project = 'uniswap'
      AND d.version = '3'
      AND d.project_contract_address =
          0x80f8143fa056a063aaeecec3323aa3426262ddb2
),

reconciled AS (
    SELECT
        s.pool,
        s.evt_block_time,
        s.evt_block_number,
        s.evt_tx_index,
        s.evt_tx_hash,
        s.evt_index,
        s.amount0,
        s.amount1,
        s.sqrtpricex96,
        s.tick,
        s.liquidity,
        s.sender,
        s.recipient,

        d.block_number AS dex_block_number,
        d.evt_index AS dex_evt_index,
        d.token_bought_address,
        d.token_sold_address,
        d.token_bought_symbol,
        d.token_sold_symbol,
        d.token_bought_amount,
        d.token_sold_amount,
        d.token_bought_amount_raw,
        d.token_sold_amount_raw,
        d.amount_usd,

        s.amount0 < CAST(0 AS INT256)
            AS raw_token0_is_pool_out,

        s.amount1 > CAST(0 AS INT256)
            AS raw_token1_is_pool_in,

        CAST(d.token_bought_amount_raw AS INT256)
            =
        -s.amount0
            AS token0_raw_matches_bought,

        CAST(d.token_sold_amount_raw AS INT256)
            =
        s.amount1
            AS token1_raw_matches_sold

    FROM raw_swaps s
    INNER JOIN dex_rows d
        ON s.evt_tx_hash = d.tx_hash
        AND s.evt_index = d.evt_index
        AND s.pool = d.pool
)

SELECT
    (SELECT COUNT(*) FROM raw_swaps)
        AS raw_swap_rows,

    (SELECT COUNT(*) FROM dex_rows)
        AS dex_trade_rows,

    COUNT(*) OVER ()
        AS joined_rows,

    evt_block_time,
    evt_block_number,
    evt_tx_index,
    evt_tx_hash,
    evt_index,
    pool,

    amount0 AS raw_amount0,
    amount1 AS raw_amount1,

    token_bought_symbol,
    token_bought_address,
    token_bought_amount_raw,
    CAST(token_bought_amount AS DECIMAL(38, 18))
        AS token_bought_amount,

    token_sold_symbol,
    token_sold_address,
    token_sold_amount_raw,
    CAST(token_sold_amount AS DECIMAL(38, 18))
        AS token_sold_amount,

    raw_token0_is_pool_out,
    raw_token1_is_pool_in,
    token0_raw_matches_bought,
    token1_raw_matches_sold,

    raw_token0_is_pool_out
        AND raw_token1_is_pool_in
        AND token0_raw_matches_bought
        AND token1_raw_matches_sold
        AS fully_reconciled,

    sqrtpricex96,
    tick,
    liquidity,

    CAST(
        ROUND(
            CAST(amount_usd AS DECIMAL(38, 18)),
            6
        )
        AS DECIMAL(38, 6)
    ) AS legacy_amount_usd

FROM reconciled
ORDER BY
    evt_block_number,
    evt_tx_index,
    evt_index;
