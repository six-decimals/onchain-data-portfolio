# Uniswap V3 · Which side of a swap sets the fee?

I used `dex.trades.amount_usd` to estimate fees across Ethereum Uniswap V3. In two WETH/AVAIL swaps it matched the output valuation at six decimals. The pool charged its fee on the input. Changing the metric lowered estimated fees by **$19,396.77** and estimated protocol revenue by **$3,232.80**.

[Integer amounts](swap_amounts.sql) · [Both valuations](swap_values.sql) · [Impact CSV](impact.csv) · [Detailed investigation](root_cause.md)

## Start with one swap

In [event 18](https://etherscan.io/tx/0xb1a43313b51512b45fc5d921838a8a6427266f4326e5d82cde7cdbe02daa3349#eventlog), pool [0x80f8…ddb2](https://etherscan.io/address/0x80f8143fa056a063aaeecec3323aa3426262ddb2) took in 2,154.172 AVAIL and sent 1,072.464 WETH. The 10,000 ppm fee tier implies roughly 21.54 AVAIL of fees. At the [minute reference price](https://dune.com/queries/7992273/) of $0.002894 this is about **$0.06**. The previous estimate was $19,003.85.

The preceding hop spent 697.268911 USDT acquiring the AVAIL. That execution cost, the input's reference value and the output's value answer different questions. This analysis estimates USD fees from the input at a specified price. It does not establish executable fair value or transaction profit.

This swap is the backrun trade in a [same-block incident reported in July 2026](https://cointelegraph.com/news/trader-loses-2m-in-same-block-backrun-extraction-exploit). An earlier swap in the same block routed about 1,117 WETH into this small pool, and this trade sold AVAIL back at the displaced price. The repair was made from the fee formula alone. The link to the incident was found afterwards by reading the transaction logs.

## How much of the change came from two rows?

The [decoded event check](swap_amounts.sql) matched the signed integer quantities to both curated trades before applying decimals or USD prices. The [two-leg diagnostic](swap_values.sql) then gave these estimates.

| Swap | Previous base, USD | Input at minute price, USD | Estimated fee change at 1% |
| --- | ---: | ---: | ---: |
| [First](https://etherscan.io/tx/0xb1a43313b51512b45fc5d921838a8a6427266f4326e5d82cde7cdbe02daa3349#eventlog) | 1,900,384.829449 | 6.234174 | −$19,003.79 |
| [Second](https://etherscan.io/tx/0x8e9729a99617f32f9a235ed315bc5affd9749547c5d2bda50c8166648211293e#eventlog) | 58,569.801249 | 19,202.152021 | −$393.68 |

Together the two imply about −$19,397.46 before rounding individual display values. The first alone explains roughly 98% of the net change. The $0.69 difference from the aggregate is a residual estimate. The two-leg diagnostic and final model use different intermediate precision.

<details>
<summary>Check net and absolute changes by reason code in DuneSQL</summary>

```sql
SELECT reason_code,
       COUNT(*) AS changed_rows,
       COUNT(fee_base_delta_usd) AS comparable_rows,
       SUM(fee_base_delta_usd * fee_tier / 1000000.0) AS net_fee_change_usd,
       SUM(ABS(fee_base_delta_usd) * fee_tier / 1000000.0) AS gross_fee_change_usd
FROM query_8072957
GROUP BY reason_code
```

This follow-up uses the six-decimal affected-row output. The published financial totals use the full calculation. Inspect the comparable-row count before interpreting the sums.

</details>

## Scope and correction to the article

Ethereum, `[2026-06-14, 2026-07-14)` UTC. The [original article](https://medium.com/@six-decimals/i-rebuilt-uniswap-v3s-revenue-from-raw-on-chain-data-token-terminal-and-i-disagree-by-1-80-10688525ed0a) overstated the extent of input-side repricing. The [original model](https://dune.com/queries/7992111/) used the curated trade value. The repair examined all 256 rows in this pool, changed 142 bases and left 114 unchanged at six decimals. Across the 3,105,881 trade rows, 12,314 remained unpriced.

| USD | Original | Corrected | Corrected vs Token Terminal |
| --- | ---: | ---: | ---: |
| Fees | 7,457,019.23 | 7,437,622.46 | +1.62% |
| Supply-side fees | 6,036,443.16 | 6,020,279.19 | +1.63% |
| Protocol revenue | 1,420,576.07 | 1,417,343.27 | +1.57% |

The remaining gap is unresolved. A separate [window-wide pricing experiment](pricing_checks.md) moved total fees by only −$81.32 despite large individual pool changes in both directions. I kept the repair within the reviewed pool.

[Priced withdrawals](https://dune.com/queries/7992194/) were $1,358,488.57 across 66,088 of 66,648 nonzero withdrawal legs. The original accrual exceeded that sum by $62,087.50. Substituting the corrected accrual with withdrawals held fixed gives $58,854.70 by subtraction. The time boundaries, valuation times and 560 missing prices prevent treating the gap as a receivable. [Event vs call reconciliation](https://dune.com/queries/7992455/) used 62,067 pool-transaction groups.

## Reproduce the historical check

1. [List the changed rows](affected_rows.sql) · [8072957](https://dune.com/queries/8072957/). Keep the detailed result when forking.
2. [Calculate the financial impact](model_fixed.sql) · [8075341](https://dune.com/queries/8075341/). This query reconstructs the correction itself.
3. [Compare the keys and values](regression_diff.sql) · [8080408](https://dune.com/queries/8080408/). This query reads `query_8072957` and reconstructs the policy. Point it at your fork if testing a changed version.

The historical check found 3,105,739 other fee bases unchanged at six decimals. Its pass condition includes frozen counts. It does not run the financial query or independently test which directional fee divisor was correct. The [incremental comparison](../03-incremental-dbt/) uses a later source snapshot.

### Before reusing the rule

Two synthetic cases expose differences between the model and the historical regression. A missing old value with a known input can enter the model's affected set while the regression excludes it. With an old base of 2.0000004 and an input value of 1, the model's unrounded comparison crosses 100% while the six-place comparison lands on 100%.

The [proposed policy examples](policy_cases.sql) route missing values to review and use the same six-place comparison for both decisions. The historical files are preserved. A relative threshold can miss a large increase from a very small old base. Inspect absolute dollar effects as well.

[Numeric summary](SUMMARY.md) · [Pricing diagnostics](pricing_checks.md) · [Previous project notes](https://github.com/six-decimals/onchain-data-portfolio/blob/b35dc742d87091d3eeaee74fa7141dd8502d596a/01-fee-base-fix/README.md) · [Portfolio](../README.md)
