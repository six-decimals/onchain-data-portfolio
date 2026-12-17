-- Shared fee formulas and the Uniswap V3 input-token selector.
-- The historical macro test (8126792) no longer has the original SQL in
-- its editor. The full-window baseline comparison is a separate check.
-- https://dune.com/queries/8127558/  See parity_check.sql.
-- Local, synthetic checks of these macros live in test/replay.py.
-- A missing fee base contributes zero to sums. Check fee_base_usd for coverage.

{% macro fee_usd_from_ppm(fee_base_usd, fee_tier_ppm) -%}
    CASE
        WHEN {{ fee_base_usd }} IS NOT NULL
            THEN CAST(
                (
                    CAST(
                        {{ fee_base_usd }}
                        AS DECIMAL(38, 18)
                    )
                    /
                    CAST(1000000 AS DECIMAL(7, 0))
                )
                *
                CAST(
                    {{ fee_tier_ppm }}
                    AS DECIMAL(6, 0)
                )
                AS DECIMAL(38, 18)
            )
        ELSE CAST(0 AS DECIMAL(38, 18))
    END
{%- endmacro %}

{% macro protocol_revenue_usd_from_divisor(
    fees_usd,
    fee_divisor
) -%}
    CASE
        WHEN {{ fee_divisor }} BETWEEN 4 AND 10
            THEN CAST(
                CAST(
                    {{ fees_usd }}
                    AS DECIMAL(38, 18)
                )
                /
                CAST(
                    {{ fee_divisor }}
                    AS DECIMAL(2, 0)
                )
                AS DECIMAL(38, 18)
            )
        ELSE CAST(0 AS DECIMAL(38, 18))
    END
{%- endmacro %}

{% macro uniswap_v3_fee_divisor(
    token_sold_address,
    token0_address,
    token1_address,
    feeprotocol0,
    feeprotocol1
) -%}
    CASE
        WHEN {{ token_sold_address }} = {{ token0_address }}
            THEN CAST({{ feeprotocol0 }} AS INTEGER)
        WHEN {{ token_sold_address }} = {{ token1_address }}
            THEN CAST({{ feeprotocol1 }} AS INTEGER)
        ELSE NULL
    END
{%- endmacro %}
