# Testing alternative prices for fees and withdrawals

[Back to the fee correction](README.md) · [Portfolio](../README.md)

These four DuneSQL diagnostics cover Uniswap V3 on Ethereum for `[2026-06-14, 2026-07-14)` UTC. The SQL blocks are the saved texts of four historical diagnostics, with comments edited. SQL 1 was assembled at the time by keeping the CTEs of an earlier input-only diagnostic and replacing its final SELECT. The tables below report the saved results. Current source tables and the `prices.latest` columns may change on a rerun. Run each block separately.

## Would a wider correction explain the benchmark gap?

| Fee calculation | Total fees, USD | Change from original | Gap versus Token Terminal |
| --- | ---: | ---: | ---: |
| [Original model](https://dune.com/queries/7992111/) | 7,457,019.23 | — | +1.88% |
| Diagnostic using the input price when available | 7,456,937.92 | −81.32 | +1.88% |
| [Accepted repair of 142 rows](https://dune.com/queries/8075341/) | 7,437,622.46 | −19,396.77 | +1.62% |

The diagnostic used input-side minute prices for 2,741,666 of 3,105,881 rows. It fell back to the original `amount_usd` for 351,901 and left 12,314 unpriced. The historical column name `output_fallback_rows` counts those fallbacks. It makes no assumption about which side determined that field on other trades.

The fee difference is calculated before rounding. 7,456,937.915089477 minus 7,457,019.231172 gives −81.316082523 USD. The benchmark total for fees is 7,319,103.966442 USD.

| Pool | Original fees on input-priced rows, USD | Using input prices, USD | Change, USD |
| --- | ---: | ---: | ---: |
| WETH/AVAIL | 39,575.76 | 20,178.98 | −19,396.77 |
| WETH/USDT, 0.30% | 2,169,539.64 | 2,177,527.70 | +7,988.06 |
| WIN/WETH | 135.44 | 2,678.27 | +2,542.83 |

The ten largest pool changes alone sum to **$36,051.67 in absolute terms**. The small net effect hides large shifts between pools. The published repair covers only the reviewed WETH/AVAIL trades. The regression reconstructed the repair policy and compared the remaining fee bases at six decimals.

<details>
<summary>SQL 1 · Estimate fees and protocol revenue with a fallback</summary>

```sql
WITH params AS (
  SELECT
    TIMESTAMP '2026-06-14 00:00:00' AS start_time,
    TIMESTAMP '2026-07-14 00:00:00' AS end_time
),

fee_settings AS (
  SELECT
    contract_address AS pool,
    evt_block_number AS setting_block_number,
    evt_index AS setting_evt_index,

    LEAD(evt_block_number) OVER (
      PARTITION BY contract_address
      ORDER BY evt_block_number, evt_index
    ) AS next_setting_block_number,

    LEAD(evt_index) OVER (
      PARTITION BY contract_address
      ORDER BY evt_block_number, evt_index
    ) AS next_setting_evt_index,

    feeprotocol0new AS feeprotocol0,
    feeprotocol1new AS feeprotocol1

  FROM uniswap_v3_ethereum.uniswapv3pool_evt_setfeeprotocol
),

base_trades AS (
  SELECT
    d.block_time,
    d.block_number,
    d.tx_hash,
    d.evt_index,
    d.project_contract_address AS pool,
    d.token_sold_address,
    d.token_sold_amount,
    d.amount_usd,

    p.token0,
    p.token1,
    p.fee AS fee_tier,

    CASE
      WHEN d.token_sold_address = p.token0
        THEN COALESCE(f.feeprotocol0, 0)
      WHEN d.token_sold_address = p.token1
        THEN COALESCE(f.feeprotocol1, 0)
      ELSE NULL
    END AS fee_divisor

  FROM dex.trades d

  CROSS JOIN params x

  JOIN uniswap_v3_ethereum.uniswapv3factory_evt_poolcreated p
    ON d.project_contract_address = p.pool

  LEFT JOIN fee_settings f
    ON d.project_contract_address = f.pool

    AND (
      d.block_number > f.setting_block_number
      OR (
        d.block_number = f.setting_block_number
        AND d.evt_index > f.setting_evt_index
      )
    )

    AND (
      f.next_setting_block_number IS NULL
      OR d.block_number < f.next_setting_block_number
      OR (
        d.block_number = f.next_setting_block_number
        AND d.evt_index < f.next_setting_evt_index
      )
    )

  WHERE d.blockchain = 'ethereum'
    AND d.project = 'uniswap'
    AND d.version = '3'
    AND d.block_time >= x.start_time
    AND d.block_time < x.end_time
),

priced_trades AS (
  SELECT
    b.*,
    px.price AS input_token_price,
    b.token_sold_amount * px.price AS input_value_usd

  FROM base_trades b

  LEFT JOIN prices.usd px
    ON px.blockchain = 'ethereum'
    AND px.contract_address = b.token_sold_address
    AND px.minute = DATE_TRUNC('minute', b.block_time)
)

SELECT
  x.*,

  x.hybrid_fees_usd
    - 7319103.966442
    AS fees_gap_vs_tt_usd,

  100.0 * (
    x.hybrid_fees_usd
    - 7319103.966442
  ) / 7319103.966442
    AS fees_gap_vs_tt_pct,

  x.hybrid_revenue_usd
    - 1395412.346785
    AS revenue_gap_vs_tt_usd,

  100.0 * (
    x.hybrid_revenue_usd
    - 1395412.346785
  ) / 1395412.346785
    AS revenue_gap_vs_tt_pct

FROM (
  SELECT
    COUNT(*) AS trade_rows,

    COUNT_IF(input_value_usd IS NOT NULL)
      AS input_price_rows,

    COUNT_IF(
      input_value_usd IS NULL
      AND amount_usd IS NOT NULL
    ) AS output_fallback_rows,

    COUNT_IF(
      input_value_usd IS NULL
      AND amount_usd IS NULL
    ) AS fully_unpriced_rows,

    SUM(
      COALESCE(input_value_usd, amount_usd)
      * fee_tier / 1000000.0
    ) AS hybrid_fees_usd,

    SUM(
      CASE
        WHEN fee_divisor = 0 THEN 0

        WHEN fee_divisor BETWEEN 4 AND 10
          THEN
            COALESCE(input_value_usd, amount_usd)
            * fee_tier / 1000000.0
            / fee_divisor

        ELSE NULL
      END
    ) AS hybrid_revenue_usd

  FROM priced_trades
) x;
```

</details>

<details>
<summary>SQL 2 · Rank the ten largest pool changes by absolute value</summary>

```sql
WITH
params AS (
    SELECT
        TIMESTAMP '2026-06-14 00:00:00' AS start_time,
        TIMESTAMP '2026-07-14 00:00:00' AS end_time
),

-- Pool addresses, token order and fee tiers.
pools AS (
    SELECT
        pool,
        token0,
        token1,
        fee AS fee_tier,
        evt_block_number AS created_block_number,
        evt_index AS created_evt_index
    FROM uniswap_v3_ethereum.uniswapv3factory_evt_poolcreated
),

-- Start each pool with both protocol-fee divisors set to zero.
initial_settings AS (
    SELECT
        pool,
        token0,
        token1,
        fee_tier,
        created_block_number AS setting_block_number,
        created_evt_index AS setting_evt_index,
        CAST(0 AS INTEGER) AS feeprotocol0,
        CAST(0 AS INTEGER) AS feeprotocol1
    FROM pools
),

-- Apply subsequent fee settings in event order.
setting_events AS (
    SELECT
        p.pool,
        p.token0,
        p.token1,
        p.fee_tier,
        s.evt_block_number AS setting_block_number,
        s.evt_index AS setting_evt_index,
        CAST(s.feeprotocol0new AS INTEGER) AS feeprotocol0,
        CAST(s.feeprotocol1new AS INTEGER) AS feeprotocol1
    FROM uniswap_v3_ethereum.uniswapv3pool_evt_setfeeprotocol s
    INNER JOIN pools p
        ON s.contract_address = p.pool
),

-- Combine initial settings and subsequent events.
all_setting_points AS (
    SELECT * FROM initial_settings

    UNION ALL

    SELECT * FROM setting_events
),

-- End each interval at the following event.
fee_intervals AS (
    SELECT
        pool,
        token0,
        token1,
        fee_tier,
        setting_block_number,
        setting_evt_index,
        feeprotocol0,
        feeprotocol1,

        LEAD(setting_block_number) OVER (
            PARTITION BY pool
            ORDER BY setting_block_number, setting_evt_index
        ) AS next_setting_block_number,

        LEAD(setting_evt_index) OVER (
            PARTITION BY pool
            ORDER BY setting_block_number, setting_evt_index
        ) AS next_setting_evt_index
    FROM all_setting_points
),

-- Ethereum Uniswap V3 trades in the fixed window.
trades AS (
    SELECT
        d.block_time,
        d.block_number,
        d.tx_hash,
        d.evt_index,
        d.project_contract_address AS pool,
        d.token_sold_address,
        d.token_sold_amount,
        d.token_bought_address,
        d.token_bought_amount,
        d.amount_usd
    FROM dex.trades d
    CROSS JOIN params p
    WHERE d.blockchain = 'ethereum'
      AND d.project = 'uniswap'
      AND d.version = '3'
      AND d.block_time >= p.start_time
      AND d.block_time <  p.end_time
),

-- Identify the fee setting in force at each swap.
trades_with_settings AS (
    SELECT
        t.*,
        f.token0,
        f.token1,
        f.fee_tier,
        f.feeprotocol0,
        f.feeprotocol1,

        CASE
            WHEN t.token_sold_address = f.token0
                THEN f.feeprotocol0
            WHEN t.token_sold_address = f.token1
                THEN f.feeprotocol1
            ELSE NULL
        END AS fee_divisor

    FROM trades t
    INNER JOIN fee_intervals f
        ON t.pool = f.pool

        -- The swap follows the start event.
        AND (
            t.block_number > f.setting_block_number
            OR (
                t.block_number = f.setting_block_number
                AND t.evt_index > f.setting_evt_index
            )
        )

        -- The swap precedes the next event.
        AND (
            f.next_setting_block_number IS NULL
            OR t.block_number < f.next_setting_block_number
            OR (
                t.block_number = f.next_setting_block_number
                AND t.evt_index < f.next_setting_evt_index
            )
        )
),

-- Value the sold token at its minute price.
priced_trades AS (
    SELECT
        t.*,
        p.price AS input_token_price_usd,

        CASE
            WHEN p.price IS NOT NULL
                THEN t.token_sold_amount * p.price
            ELSE NULL
        END AS input_value_usd

    FROM trades_with_settings t
    LEFT JOIN prices.usd p
        ON p.blockchain = 'ethereum'
        AND p.contract_address = t.token_sold_address
        AND p.minute = DATE_TRUNC('minute', t.block_time)
)

-- Rank pools by absolute fee change.
SELECT
    pt.pool,
    pt.fee_tier,
    t0.symbol AS token0_symbol,
    t1.symbol AS token1_symbol,

    COUNT(*) AS trade_rows,

    COUNT_IF(pt.input_value_usd IS NOT NULL)
        AS input_priced_rows,

    SUM(
        CASE
            WHEN pt.input_value_usd IS NOT NULL
                THEN COALESCE(pt.amount_usd, 0)
                     * pt.fee_tier / 1000000.0
            ELSE 0
        END
    ) AS old_fees_on_input_priced_rows,

    SUM(
        CASE
            WHEN pt.input_value_usd IS NOT NULL
                THEN pt.input_value_usd
                     * pt.fee_tier / 1000000.0
            ELSE 0
        END
    ) AS input_side_fees_usd,

    -- Positive values indicate a higher input-side estimate.
    SUM(
        CASE
            WHEN pt.input_value_usd IS NOT NULL
                THEN (
                    pt.input_value_usd
                    - COALESCE(pt.amount_usd, 0)
                ) * pt.fee_tier / 1000000.0
            ELSE 0
        END
    ) AS input_minus_old_fees_usd,

    SUM(
        CASE
            WHEN pt.input_value_usd IS NOT NULL
             AND pt.fee_divisor BETWEEN 4 AND 10
                THEN (
                    pt.input_value_usd
                    - COALESCE(pt.amount_usd, 0)
                ) * pt.fee_tier / 1000000.0
                  / pt.fee_divisor
            ELSE 0
        END
    ) AS input_minus_old_revenue_usd,

    MAX(
        CASE
            WHEN pt.input_value_usd > 0
             AND pt.amount_usd IS NOT NULL
                THEN pt.amount_usd / pt.input_value_usd
            ELSE NULL
        END
    ) AS max_old_to_input_multiplier

FROM priced_trades pt

LEFT JOIN tokens.erc20 t0
    ON t0.blockchain = 'ethereum'
    AND pt.token0 = t0.contract_address

LEFT JOIN tokens.erc20 t1
    ON t1.blockchain = 'ethereum'
    AND pt.token1 = t1.contract_address

GROUP BY
    pt.pool,
    pt.fee_tier,
    t0.symbol,
    t1.symbol

ORDER BY ABS(input_minus_old_fees_usd) DESC

LIMIT 10;
```

</details>

## Would an hourly fallback improve withdrawal coverage?

[The original comparison](https://dune.com/queries/7992194/) priced 66,088 of the 66,648 nonzero legs of `CollectProtocol` events. Using hourly prices for the 560 remaining legs would raise coverage from 99.1598% to 100%.

| Valuation | USD |
| --- | ---: |
| Same-minute prices only | 1,358,488.57 |
| Extra value from hourly fallback | 2,722,399.92 |
| Combined estimate | 4,080,888.49 |
| Two RIO legs in the extra value | 1,415,778.50 |
| One LUNA leg in the extra value | 1,252,431.02 |

Using unrounded numbers, those three legs account for **98.01% of the increase**. The two RIO hourly prices for token `0x94a8b4ee5cd64c79d0ee816f467ea73009f51aa0` range from $0.0373265023 to $349.0986556341. Dividing the higher quote by the lower one gives **9,352.57×**. Those are observations at different hours.

This concentration identifies which quotes need independent verification. It does not establish that either quote is wrong. The accepted comparison retains missing values for the 560 legs. The diagnostic's current-price fields are for context only.

| Accrual compared with unchanged minute-priced withdrawals | Calculation, USD | Difference, USD |
| --- | --- | ---: |
| Original result | 1,420,576.066498 − 1,358,488.569553 | 62,087.50 |
| Derived after the 01 correction | 1,417,343.270700 − 1,358,488.569553 | 58,854.70 |

The second line uses the published revenue from the repaired model and the original withdrawal figure. It is an arithmetic comparison across saved outputs. Withdrawals can relate to other accrual periods and 560 legs lack a minute price. Neither difference establishes a balance owed.

<details>
<summary>SQL 3 · Measure the coverage and value added by hourly prices</summary>

```sql
WITH params AS (
    SELECT
        TIMESTAMP '2026-06-14 00:00:00' AS start_time,
        TIMESTAMP '2026-07-14 00:00:00' AS end_time
),

collect_events AS (
    SELECT
        e.contract_address AS pool,
        e.evt_tx_hash,
        e.evt_index,
        e.evt_block_time,
        e.amount0,
        e.amount1
    FROM uniswap_v3_ethereum.uniswapv3pool_evt_collectprotocol e
    CROSS JOIN params p
    WHERE e.evt_block_time >= p.start_time
      AND e.evt_block_time < p.end_time
),

pools AS (
    SELECT
        pool,
        token0,
        token1
    FROM uniswap_v3_ethereum.uniswapv3factory_evt_poolcreated
),

token_legs AS (
    SELECT
        e.pool,
        e.evt_tx_hash,
        e.evt_index,
        e.evt_block_time,
        p.token0 AS token_address,
        e.amount0 AS amount_raw
    FROM collect_events e
    INNER JOIN pools p
        ON e.pool = p.pool

    UNION ALL

    SELECT
        e.pool,
        e.evt_tx_hash,
        e.evt_index,
        e.evt_block_time,
        p.token1 AS token_address,
        e.amount1 AS amount_raw
    FROM collect_events e
    INNER JOIN pools p
        ON e.pool = p.pool
),

normalized_legs AS (
    SELECT
        l.pool,
        l.evt_tx_hash,
        l.evt_index,
        l.evt_block_time,
        l.token_address,
        l.amount_raw,
        t.symbol,
        t.decimals,
        CAST(l.amount_raw AS DOUBLE)
            / POWER(10.0, t.decimals) AS token_amount
    FROM token_legs l
    INNER JOIN tokens.erc20 t
        ON t.blockchain = 'ethereum'
        AND t.contract_address = l.token_address
    WHERE l.amount_raw > 0
),

prices_at_withdrawal AS (
    SELECT
        l.*,
        minute_price.price AS minute_price_usd,
        hour_price.price AS hour_price_usd,
        hour_price.source AS hour_price_source
    FROM normalized_legs l

    LEFT JOIN prices.usd minute_price
        ON minute_price.blockchain = 'ethereum'
        AND minute_price.contract_address = l.token_address
        AND minute_price.minute =
            DATE_TRUNC('minute', l.evt_block_time)

    LEFT JOIN prices.hour hour_price
        ON hour_price.blockchain = 'ethereum'
        AND hour_price.contract_address = l.token_address
        AND hour_price.timestamp =
            DATE_TRUNC('hour', l.evt_block_time)
)

SELECT
    COUNT(*) AS nonzero_token_legs,

    COUNT_IF(minute_price_usd IS NOT NULL)
        AS minute_priced_legs,

    COUNT_IF(
        minute_price_usd IS NULL
        AND hour_price_usd IS NOT NULL
    ) AS hour_fallback_legs,

    COUNT_IF(
        minute_price_usd IS NULL
        AND hour_price_usd IS NULL
    ) AS still_unpriced_legs,

    100.0
        * COUNT_IF(
            minute_price_usd IS NOT NULL
            OR hour_price_usd IS NOT NULL
        )
        / NULLIF(COUNT(*), 0)
        AS hybrid_priced_leg_pct,

    SUM(
        CASE
            WHEN minute_price_usd IS NOT NULL
                THEN token_amount * minute_price_usd
            ELSE 0
        END
    ) AS minute_priced_value_usd,

    SUM(
        CASE
            WHEN minute_price_usd IS NULL
             AND hour_price_usd IS NOT NULL
                THEN token_amount * hour_price_usd
            ELSE 0
        END
    ) AS hour_fallback_value_usd,

    SUM(
        token_amount
        * COALESCE(minute_price_usd, hour_price_usd)
    ) AS hybrid_collected_usd,

    COUNT_IF(
        minute_price_usd IS NULL
        AND hour_price_usd IS NOT NULL
        AND hour_price_source = 'dex.trades'
    ) AS fallback_legs_from_dex_trades,

    COUNT_IF(
        minute_price_usd IS NULL
        AND hour_price_usd IS NOT NULL
        AND hour_price_source = 'coinpaprika'
    ) AS fallback_legs_from_coinpaprika,

    COUNT(
        DISTINCT CASE
            WHEN minute_price_usd IS NULL
             AND hour_price_usd IS NOT NULL
                THEN token_address
        END
    ) AS fallback_distinct_tokens

FROM prices_at_withdrawal;
```

</details>

<details>
<summary>SQL 4 · Break the added value down by token and inspect price ranges</summary>

```sql
WITH params AS (
    SELECT
        TIMESTAMP '2026-06-14 00:00:00' AS start_time,
        TIMESTAMP '2026-07-14 00:00:00' AS end_time
),

collect_events AS (
    SELECT
        e.contract_address AS pool,
        e.evt_tx_hash,
        e.evt_index,
        e.evt_block_time,
        e.amount0,
        e.amount1
    FROM uniswap_v3_ethereum.uniswapv3pool_evt_collectprotocol e
    CROSS JOIN params p
    WHERE e.evt_block_time >= p.start_time
      AND e.evt_block_time < p.end_time
),

pools AS (
    SELECT
        pool,
        token0,
        token1
    FROM uniswap_v3_ethereum.uniswapv3factory_evt_poolcreated
),

token_legs AS (
    SELECT
        e.pool,
        e.evt_tx_hash,
        e.evt_index,
        e.evt_block_time,
        p.token0 AS token_address,
        e.amount0 AS amount_raw
    FROM collect_events e
    INNER JOIN pools p
        ON e.pool = p.pool

    UNION ALL

    SELECT
        e.pool,
        e.evt_tx_hash,
        e.evt_index,
        e.evt_block_time,
        p.token1 AS token_address,
        e.amount1 AS amount_raw
    FROM collect_events e
    INNER JOIN pools p
        ON e.pool = p.pool
),

normalized_legs AS (
    SELECT
        l.*,
        t.symbol,
        t.decimals,
        CAST(l.amount_raw AS DOUBLE)
            / POWER(10.0, t.decimals) AS token_amount
    FROM token_legs l
    INNER JOIN tokens.erc20 t
        ON t.blockchain = 'ethereum'
        AND t.contract_address = l.token_address
    WHERE l.amount_raw > 0
),

prices_at_withdrawal AS (
    SELECT
        l.*,
        minute_price.price AS minute_price_usd,
        hour_price.price AS hour_price_usd,
        hour_price.source AS hour_price_source
    FROM normalized_legs l

    LEFT JOIN prices.usd minute_price
        ON minute_price.blockchain = 'ethereum'
        AND minute_price.contract_address = l.token_address
        AND minute_price.minute =
            DATE_TRUNC('minute', l.evt_block_time)

    LEFT JOIN prices.hour hour_price
        ON hour_price.blockchain = 'ethereum'
        AND hour_price.contract_address = l.token_address
        AND hour_price.timestamp =
            DATE_TRUNC('hour', l.evt_block_time)
),

fallback_by_token AS (
    SELECT
        token_address,
        symbol,
        decimals,

        COUNT(*) AS fallback_leg_rows,
        COUNT(DISTINCT pool) AS affected_pools,

        MIN(evt_block_time) AS first_withdrawal_time,
        MAX(evt_block_time) AS last_withdrawal_time,

        SUM(token_amount) AS withdrawn_token_amount,

        MIN(hour_price_usd) AS min_withdrawal_hour_price_usd,

        SUM(token_amount * hour_price_usd)
            / NULLIF(SUM(token_amount), 0)
            AS weighted_withdrawal_hour_price_usd,

        MAX(hour_price_usd) AS max_withdrawal_hour_price_usd,

        COUNT(DISTINCT hour_price_source)
            AS price_source_count,

        MIN(hour_price_source)
            AS price_source,

        SUM(token_amount * hour_price_usd)
            AS fallback_value_usd

    FROM prices_at_withdrawal

    WHERE minute_price_usd IS NULL
      AND hour_price_usd IS NOT NULL

    GROUP BY
        token_address,
        symbol,
        decimals
),

ranked AS (
    SELECT
        f.*,

        100.0 * f.fallback_value_usd
            / NULLIF(
                SUM(f.fallback_value_usd) OVER (),
                0
            ) AS share_of_total_fallback_pct

    FROM fallback_by_token f
)

SELECT
    r.token_address,
    r.symbol,
    r.decimals,

    r.fallback_leg_rows,
    r.affected_pools,

    r.first_withdrawal_time,
    r.last_withdrawal_time,

    r.withdrawn_token_amount,

    r.min_withdrawal_hour_price_usd,
    r.weighted_withdrawal_hour_price_usd,
    r.max_withdrawal_hour_price_usd,

    r.price_source_count,
    r.price_source,

    r.fallback_value_usd,
    r.share_of_total_fallback_pct,

    latest.price AS latest_price_usd,
    latest.timestamp AS latest_price_time,
    latest.source AS latest_price_source,

    r.weighted_withdrawal_hour_price_usd
        / NULLIF(latest.price, 0)
        AS withdrawal_price_vs_latest_multiplier

FROM ranked r

LEFT JOIN prices.latest latest
    ON latest.blockchain = 'ethereum'
    AND latest.contract_address = r.token_address

ORDER BY r.fallback_value_usd DESC

LIMIT 10;
```

</details>
