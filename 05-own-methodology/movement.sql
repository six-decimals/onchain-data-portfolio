-- Saved DuneSQL for https://dune.com/queries/8197270
-- 05-Q03B: Full-window transaction-token movement baseline
-- Main window: UTC [2026-06-14, 2026-07-14)
--
-- Preflight validation:
-- https://dune.com/queries/8197151
--
-- Transaction-token movement:
-- Within each transaction and token, calculate every address's
-- exact received-minus-sent amount, then sum all positive net changes.
--
-- This query:
-- 1. Runs the movement method over the full 30-day main window.
-- 2. Checks exact per-transaction conservation.
-- 3. Reconciles eligible events to 05-Q02.
-- 4. Reproduces the frozen 2026-07-01 results from 05-Q03A.
-- 5. Compares net movement with gross event amount and largest event leg.
--
-- Passing these checks validates implementation consistency only.
-- It does not establish organic-activity ground truth.

WITH token_scope AS (
    SELECT *
    FROM (
        VALUES
            (
                0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48,
                'USDC'
            ),
            (
                0xdac17f958d2ee523a2206206994597c13d831ec7,
                'USDT'
            )
    ) AS t (
        contract_address,
        token_symbol
    )
),

eligible_events AS (
    SELECT
        e.evt_block_date AS event_date,
        s.token_symbol,
        e.contract_address,
        e.evt_tx_hash,
        e."from" AS from_address,
        e."to" AS to_address,
        CAST(e.value AS DECIMAL(38, 0)) AS amount_raw

    FROM erc20_ethereum.evt_transfer AS e
    INNER JOIN token_scope AS s
        ON e.contract_address = s.contract_address

    WHERE e.evt_block_date >= DATE '2026-06-14'
      AND e.evt_block_date < DATE '2026-07-14'
      AND e.evt_block_time >= TIMESTAMP '2026-06-14 00:00:00'
      AND e.evt_block_time < TIMESTAMP '2026-07-14 00:00:00'
      AND e.contract_address IN (
          0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48,
          0xdac17f958d2ee523a2206206994597c13d831ec7
      )
      AND e."from" IS NOT NULL
      AND e."to" IS NOT NULL
      AND e."from" <> 0x0000000000000000000000000000000000000000
      AND e."to" <> 0x0000000000000000000000000000000000000000
      AND e."from" <> e."to"
      AND e.value > UINT256 '0'
),

signed_address_legs AS (
    SELECT
        e.event_date,
        e.token_symbol,
        e.contract_address,
        e.evt_tx_hash,
        u.address AS address,
        u.signed_amount_raw AS signed_amount_raw,
        u.leg_side AS leg_side

    FROM eligible_events AS e

    CROSS JOIN UNNEST(
        ARRAY[
            CAST(
                ROW(
                    e.from_address,
                    -e.amount_raw,
                    'outgoing'
                )
                AS ROW(
                    address VARBINARY,
                    signed_amount_raw DECIMAL(38, 0),
                    leg_side VARCHAR
                )
            ),
            CAST(
                ROW(
                    e.to_address,
                    e.amount_raw,
                    'incoming'
                )
                AS ROW(
                    address VARBINARY,
                    signed_amount_raw DECIMAL(38, 0),
                    leg_side VARCHAR
                )
            )
        ]
    ) AS u (
        address,
        signed_amount_raw,
        leg_side
    )
),

address_nets AS (
    SELECT
        event_date,
        token_symbol,
        contract_address,
        evt_tx_hash,
        address,

        SUM(signed_amount_raw) AS net_amount_raw,

        COUNT_IF(
            leg_side = 'outgoing'
        ) AS outgoing_event_rows,

        SUM(
            CASE
                WHEN leg_side = 'outgoing'
                    THEN -signed_amount_raw
                ELSE CAST(0 AS DECIMAL(38, 0))
            END
        ) AS outgoing_gross_event_amount_raw,

        MAX(
            CASE
                WHEN leg_side = 'outgoing'
                    THEN -signed_amount_raw
                ELSE CAST(0 AS DECIMAL(38, 0))
            END
        ) AS outgoing_largest_event_leg_raw

    FROM signed_address_legs

    GROUP BY
        event_date,
        token_symbol,
        contract_address,
        evt_tx_hash,
        address
),

transaction_stats AS (
    SELECT
        event_date,
        token_symbol,
        contract_address,
        evt_tx_hash,

        SUM(outgoing_event_rows)
            AS eligible_event_rows,

        SUM(outgoing_gross_event_amount_raw)
            AS gross_event_amount_raw,

        MAX(outgoing_largest_event_leg_raw)
            AS largest_event_leg_raw,

        COUNT(*) AS address_net_rows,

        COUNT_IF(
            net_amount_raw > CAST(0 AS DECIMAL(38, 0))
        ) AS positive_net_address_rows,

        COUNT_IF(
            net_amount_raw < CAST(0 AS DECIMAL(38, 0))
        ) AS negative_net_address_rows,

        COUNT_IF(
            net_amount_raw = CAST(0 AS DECIMAL(38, 0))
        ) AS zero_net_address_rows,

        SUM(net_amount_raw)
            AS net_residual_raw,

        SUM(
            CASE
                WHEN net_amount_raw > CAST(0 AS DECIMAL(38, 0))
                    THEN net_amount_raw
                ELSE CAST(0 AS DECIMAL(38, 0))
            END
        ) AS movement_inflow_raw,

        -SUM(
            CASE
                WHEN net_amount_raw < CAST(0 AS DECIMAL(38, 0))
                    THEN net_amount_raw
                ELSE CAST(0 AS DECIMAL(38, 0))
            END
        ) AS movement_outflow_raw

    FROM address_nets

    GROUP BY
        event_date,
        token_symbol,
        contract_address,
        evt_tx_hash
),

daily_summary AS (
    SELECT
        event_date,
        token_symbol,
        contract_address,

        SUM(eligible_event_rows)
            AS eligible_event_rows,

        COUNT(*)
            AS transaction_token_groups,

        SUM(address_net_rows)
            AS address_net_rows,

        SUM(positive_net_address_rows)
            AS positive_net_address_rows,

        SUM(negative_net_address_rows)
            AS negative_net_address_rows,

        SUM(zero_net_address_rows)
            AS zero_net_address_rows,

        COUNT_IF(
            eligible_event_rows > 1
        ) AS multi_event_transaction_groups,

        COUNT_IF(
            movement_inflow_raw = CAST(0 AS DECIMAL(38, 0))
        ) AS zero_movement_transaction_groups,

        COUNT_IF(
            net_residual_raw <> CAST(0 AS DECIMAL(38, 0))
        ) AS nonzero_net_residual_groups,

        COUNT_IF(
            movement_inflow_raw <> movement_outflow_raw
        ) AS inflow_outflow_mismatch_groups,

        COUNT_IF(
            movement_inflow_raw > gross_event_amount_raw
        ) AS movement_above_gross_groups,

        MAX(
            ABS(net_residual_raw)
        ) AS max_absolute_net_residual_raw,

        SUM(gross_event_amount_raw)
            AS exact_gross_event_amount_raw,

        SUM(movement_inflow_raw)
            AS exact_movement_amount_raw,

        SUM(largest_event_leg_raw)
            AS exact_largest_event_leg_amount_raw

    FROM transaction_stats

    GROUP BY
        event_date,
        token_symbol,
        contract_address
),

main_window_summary AS (
    SELECT
        token_symbol,
        contract_address,

        COUNT(*) AS observed_day_count,

        SUM(eligible_event_rows)
            AS eligible_event_rows,

        SUM(transaction_token_groups)
            AS transaction_token_groups,

        SUM(address_net_rows)
            AS address_net_rows,

        SUM(positive_net_address_rows)
            AS positive_net_address_rows,

        SUM(negative_net_address_rows)
            AS negative_net_address_rows,

        SUM(zero_net_address_rows)
            AS zero_net_address_rows,

        SUM(multi_event_transaction_groups)
            AS multi_event_transaction_groups,

        SUM(zero_movement_transaction_groups)
            AS zero_movement_transaction_groups,

        SUM(nonzero_net_residual_groups)
            AS nonzero_net_residual_groups,

        SUM(inflow_outflow_mismatch_groups)
            AS inflow_outflow_mismatch_groups,

        SUM(movement_above_gross_groups)
            AS movement_above_gross_groups,

        MAX(max_absolute_net_residual_raw)
            AS max_absolute_net_residual_raw,

        SUM(exact_gross_event_amount_raw)
            AS exact_gross_event_amount_raw,

        SUM(exact_movement_amount_raw)
            AS exact_movement_amount_raw,

        SUM(exact_largest_event_leg_amount_raw)
            AS exact_largest_event_leg_amount_raw,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN eligible_event_rows
            END
        ) AS q03a_eligible_event_rows,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN transaction_token_groups
            END
        ) AS q03a_transaction_token_groups,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN address_net_rows
            END
        ) AS q03a_address_net_rows,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN positive_net_address_rows
            END
        ) AS q03a_positive_net_address_rows,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN negative_net_address_rows
            END
        ) AS q03a_negative_net_address_rows,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN zero_net_address_rows
            END
        ) AS q03a_zero_net_address_rows,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN multi_event_transaction_groups
            END
        ) AS q03a_multi_event_transaction_groups,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN zero_movement_transaction_groups
            END
        ) AS q03a_zero_movement_transaction_groups,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN exact_gross_event_amount_raw
            END
        ) AS q03a_exact_gross_event_amount_raw,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN exact_movement_amount_raw
            END
        ) AS q03a_exact_movement_amount_raw,

        MAX(
            CASE
                WHEN event_date = DATE '2026-07-01'
                    THEN exact_largest_event_leg_amount_raw
            END
        ) AS q03a_exact_largest_event_leg_amount_raw

    FROM daily_summary

    GROUP BY
        token_symbol,
        contract_address
),

expected_anchors AS (
    SELECT *
    FROM (
        VALUES
            (
                'USDC',
                BIGINT '19190433',
                DECIMAL '1360675786198513954',
                BIGINT '529514',
                BIGINT '278546',
                BIGINT '786560',
                BIGINT '380756',
                BIGINT '298128',
                BIGINT '107676',
                BIGINT '73970',
                BIGINT '1263',
                DECIMAL '47052788331811817',
                DECIMAL '12355567695931875',
                DECIMAL '27345922428890130'
            ),
            (
                'USDT',
                BIGINT '26448839',
                DECIMAL '558620595283376739',
                BIGINT '650001',
                BIGINT '413383',
                BIGINT '1059840',
                BIGINT '539816',
                BIGINT '435049',
                BIGINT '84975',
                BIGINT '55816',
                BIGINT '918',
                DECIMAL '22026726668082483',
                DECIMAL '8249389575036217',
                DECIMAL '14646110187162591'
            )
    ) AS t (
        token_symbol,
        expected_q02_eligible_event_rows,
        expected_q02_gross_event_amount_raw,
        expected_q03a_eligible_event_rows,
        expected_q03a_transaction_token_groups,
        expected_q03a_address_net_rows,
        expected_q03a_positive_net_address_rows,
        expected_q03a_negative_net_address_rows,
        expected_q03a_zero_net_address_rows,
        expected_q03a_multi_event_transaction_groups,
        expected_q03a_zero_movement_transaction_groups,
        expected_q03a_gross_event_amount_raw,
        expected_q03a_movement_amount_raw,
        expected_q03a_largest_event_leg_amount_raw
    )
),

validated_summary AS (
    SELECT
        m.*,

        (
            m.eligible_event_rows
                = e.expected_q02_eligible_event_rows
            AND m.exact_gross_event_amount_raw
                = e.expected_q02_gross_event_amount_raw
        ) AS q02_base_anchor_match,

        (
            m.q03a_eligible_event_rows
                = e.expected_q03a_eligible_event_rows
            AND m.q03a_transaction_token_groups
                = e.expected_q03a_transaction_token_groups
            AND m.q03a_address_net_rows
                = e.expected_q03a_address_net_rows
            AND m.q03a_positive_net_address_rows
                = e.expected_q03a_positive_net_address_rows
            AND m.q03a_negative_net_address_rows
                = e.expected_q03a_negative_net_address_rows
            AND m.q03a_zero_net_address_rows
                = e.expected_q03a_zero_net_address_rows
            AND m.q03a_multi_event_transaction_groups
                = e.expected_q03a_multi_event_transaction_groups
            AND m.q03a_zero_movement_transaction_groups
                = e.expected_q03a_zero_movement_transaction_groups
            AND m.q03a_exact_gross_event_amount_raw
                = e.expected_q03a_gross_event_amount_raw
            AND m.q03a_exact_movement_amount_raw
                = e.expected_q03a_movement_amount_raw
            AND m.q03a_exact_largest_event_leg_amount_raw
                = e.expected_q03a_largest_event_leg_amount_raw
        ) AS q03a_anchor_match

    FROM main_window_summary AS m
    INNER JOIN expected_anchors AS e
        ON m.token_symbol = e.token_symbol
)

SELECT
    token_symbol,
    contract_address,
    DATE '2026-06-14' AS main_window_start_date,
    DATE '2026-07-14' AS main_window_end_date,
    observed_day_count,

    eligible_event_rows,
    transaction_token_groups,
    address_net_rows,
    positive_net_address_rows,
    negative_net_address_rows,
    zero_net_address_rows,

    multi_event_transaction_groups,
    zero_movement_transaction_groups,

    nonzero_net_residual_groups,
    inflow_outflow_mismatch_groups,
    movement_above_gross_groups,
    max_absolute_net_residual_raw,

    exact_gross_event_amount_raw,
    exact_movement_amount_raw,
    exact_largest_event_leg_amount_raw,

    CAST(
        CAST(
            exact_gross_event_amount_raw
            AS DECIMAL(38, 18)
        ) / DECIMAL '1000000'
        AS DECIMAL(38, 18)
    ) AS exact_gross_token_amount,

    CAST(
        CAST(
            exact_movement_amount_raw
            AS DECIMAL(38, 18)
        ) / DECIMAL '1000000'
        AS DECIMAL(38, 18)
    ) AS exact_movement_token_amount,

    CAST(
        CAST(
            exact_largest_event_leg_amount_raw
            AS DECIMAL(38, 18)
        ) / DECIMAL '1000000'
        AS DECIMAL(38, 18)
    ) AS exact_largest_event_leg_token_amount,

    CAST(
        CAST(
            exact_movement_amount_raw
            AS DECIMAL(38, 18)
        ) / DECIMAL '1000000'
        AS DECIMAL(38, 6)
    ) AS nominal_movement_usd,

    CAST(
        (
            CAST(
                exact_movement_amount_raw
                AS DECIMAL(38, 18)
            )
            / NULLIF(
                CAST(
                    exact_gross_event_amount_raw
                    AS DECIMAL(38, 18)
                ),
                CAST(0 AS DECIMAL(38, 18))
            )
        ) * DECIMAL '100'
        AS DECIMAL(20, 6)
    ) AS movement_to_gross_pct,

    CAST(
        (
            CAST(
                exact_largest_event_leg_amount_raw
                AS DECIMAL(38, 18)
            )
            / NULLIF(
                CAST(
                    exact_movement_amount_raw
                    AS DECIMAL(38, 18)
                ),
                CAST(0 AS DECIMAL(38, 18))
            )
        ) * DECIMAL '100'
        AS DECIMAL(20, 6)
    ) AS largest_leg_to_movement_pct,

    q02_base_anchor_match,
    q03a_anchor_match,

    (
        observed_day_count = 30
        AND q02_base_anchor_match
        AND q03a_anchor_match
        AND nonzero_net_residual_groups = 0
        AND inflow_outflow_mismatch_groups = 0
        AND movement_above_gross_groups = 0
        AND max_absolute_net_residual_raw
            = CAST(0 AS DECIMAL(38, 0))
    ) AS implementation_checks_pass

FROM validated_summary

ORDER BY token_symbol;
