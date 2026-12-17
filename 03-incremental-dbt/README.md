# Uniswap V3 incremental fees and revenue

This model reports fee and revenue estimates for each Ethereum Uniswap V3 trade. The event key is `(tx_hash, evt_index)`. Model amounts use `DECIMAL(38,18)`.

**The three-day simulation matched a full rebuild. A separate local dbt test found a case where the incremental table kept a stale trade.** The Dune results below use SQL equivalents for `[2026-06-14, 2026-07-14)` UTC.

[Run the dbt test](test/) · [See the template](incremental_model.sql) · [Compare snapshots](optimization_notes.md)

## How the refresh window works

[The incremental template](incremental_model.sql) takes the maximum stored `block_date` and subtracts two calendar days. With the session in UTC, the default run recalculates from that date up to but excluding the current day. An empty target falls back to the model start date. An explicit model end date can override the upper bound.

The [local dbt-duckdb test](test/) uses the template with two dialect adaptations. If the last trade on July 11 disappears upstream, no July 11 row is available to trigger a deletion. The stale trade persists. A complete source and a separate list of dates to replace are needed to handle confirmed empty dates safely.

If the last stored date is July 10 and the run is on July 14 UTC, the model processes July 8 through July 13. This includes three dates of overlap plus three new complete dates. Earlier corrections need a bounded backfill. A change to the [shared fee logic](fee_logic_macro.sql) calls for a full refresh.

## What matched

- [8127229](https://dune.com/queries/8127229/) simulated replacing July 11–13. It kept 2,821,005 rows and recomputed 284,882. The combined 3,105,887 rows matched a full rebuild on the same snapshot. No keys, fields or dollar amounts differed.
- [8127558](https://dune.com/queries/8127558/) compared the [baseline](baseline_model.sql) and the optimized full-window path in [one statement](parity_check.sql). Both produced 3,105,887 rows, including the same 142 repairs, with zero differences.
- [The earlier 01 calculation](../01-fee-base-fix/) observed 3,105,881 rows for the same calendar window. The later snapshot had six more rows overall but 96 more priced rows. [These totals](optimization_notes.md) cannot identify which events changed.

| Later baseline snapshot | USD |
| --- | ---: |
| Total fees | 7,437,623.041819 |
| Protocol revenue | 1,417,343.393348 |
| Supply-side fees | 6,020,279.648471 |
| Accounting residual | 0.000000 |

Unpriced trades stay in the row count. The fee macro returns zero for a null base. Use `fee_base_usd IS NULL` to count missing valuations before aggregating.

## A separate check on protocol-fee settings

[8122281](https://dune.com/queries/8122281/) uses a common block cutoff of 25,622,409. Of 71,570 pools, 71,381 had exactly one `SetFeeProtocol` event and 189 had none. No pool had two. That cutoff differs from the input scope of the full-window test.

Governance records describe an [initial rollout](https://gov.uniswap.org/t/executed-unification-proposal/25881) and a [later expansion to remaining mainnet V3 pools](https://gov.uniswap.org/t/executed-temp-check-protocol-fee-expansion-eight-more-chains-and-remaining-mainnet-v3-pools/26035). The pool counts alone cannot date the rollout or assign a specific event to a proposal.

## What the benchmark established

| Workload | Selected trade rows | Five Dune Medium runs in seconds | Median |
| --- | ---: | --- | ---: |
| [Full 30 days](https://dune.com/queries/8145809/) | 3,105,887 | 7, 8, 21, 5, 10 | 8 s |
| [Three days](https://dune.com/queries/8145953/) | 284,882 | 11, 13, 6, 7, 10 | 10 s |

The three-day query selected **90.8277% fewer trades** but its median runtime was **25% longer**. The 50% speedup target was missed. The shorter query also switched from timestamp filters to date partitions and restricted pool lookups to candidate pools. The timing comparison cannot isolate which change affected runtime. The benchmark used fixed dates and did not measure scanned bytes.

[Portfolio](../README.md) · [Run records](benchmark.csv) · [Optimization notes](optimization_notes.md) · [Fee-state findings](findings.md) · [Summary](SUMMARY.md)
