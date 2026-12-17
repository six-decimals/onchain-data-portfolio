# Onchain data models on Ethereum

SQL models for Ethereum transfers, swaps and liquidations. Each project starts from a number someone would use and shows how that number was checked.

## Three findings

- **A $1.9M trade value on a swap whose input priced at $6.23.** My Uniswap V3 fee model used `dex.trades.amount_usd` as the fee base. On this swap the field matched the 1,072 WETH paid out. The 1% pool fee was charged on the 2,154 AVAIL paid in, so the pool took about 21.54 AVAIL. This one row is 98% of the correction in 01. It is also the backrun trade in a [same-block incident reported in July 2026](https://cointelegraph.com/news/trader-loses-2m-in-same-block-backrun-extraction-exploit). The repair was made from the fee formula alone, and the link to the incident was found afterwards. See [01](01-fee-base-fix/).
- **The largest transfer per transaction came to 2.23 times net movement.** Within each transaction I net what every address sent and received. Over 30 days of USDC, adding the largest transfer in each transaction instead gave 2.23 times that net total. For USDT the ratio was 1.56. Both totals use one eligible transfer set, and only the counting rule changes. See [05](05-own-methodology/).
- **Four liquidations can turn into sixteen joined rows.** [One transaction](https://etherscan.io/tx/0xfcdbe42aab031f78bbd55ab554d994139b34196a26eda941bfebb086153cf34b#eventlog) holds four Aave V3 liquidations by one liquidator. Pairing the debt and collateral records on transaction and liquidator alone would give 16 rows and four times the debt repaid. The event index keeps four. See [02](02-aave-liquidations/).

## Projects

| ID | Question | Result | Inspect |
| --- | --- | --- | --- |
| 05 | [How much stablecoin value moved, and which addresses warrant review](05-own-methodology/) | 399,930 active USDC and USDT addresses screened on four signal families. 5,932 show two or more and go to review. Loosening the cost rule from half of the qualifying groups to any one group adds 3,764. | [Examples](05-own-methodology/transfer_examples.sql) · [30-day SQL](05-own-methodology/movement.sql) · [Visa method comparison](05-own-methodology/comparison_analysis.md) |
| 02 | [How much debt was liquidated](02-aave-liquidations/) | 308 Aave V3 liquidation events matched against both Spellbook lending legs. The 305 priced debt legs total $14.31M. | [Event model](02-aave-liquidations/liquidations_model.sql) · [Daily query](02-aave-liquidations/daily_debt.sql) |
| 01 | [Which side of a swap sets the fee](01-fee-base-fix/) | 142 WETH/AVAIL rows repaired. Estimated fees fall by $19,396.77 and protocol revenue by $3,232.80. The other 3,105,739 fee bases are unchanged at six decimals. | [Two swaps](01-fee-base-fix/swap_amounts.sql) · [Impact](01-fee-base-fix/impact.csv) · [Pricing diagnostics](01-fee-base-fix/pricing_checks.md) |
| 03 | [Can a partial rebuild stand in for a full one](03-incremental-dbt/) | A three-date run matched a full rebuild row by row on one snapshot. It selected 90.8% fewer trade rows, yet its median runtime was 25% longer, so the 50% speed target was missed. A local dbt test on synthetic data shows the stale row left behind when a whole date disappears. | [Parity SQL](03-incremental-dbt/parity_check.sql) · [dbt test](03-incremental-dbt/test/) |

## Scope and corrections

Figures use Ethereum data for June 14 through July 13, 2026 UTC. Source tables are revised over time, so a rerun can differ from the saved results.

The [original Uniswap article](https://medium.com/@six-decimals/i-rebuilt-uniswap-v3s-revenue-from-raw-on-chain-data-token-terminal-and-i-disagree-by-1-80-10688525ed0a) said the whole window was repriced from the input side. The accepted query used `dex.trades.amount_usd` for every row. [The correction](01-fee-base-fix/) lists the 142 rows that changed. After it, fees sit 1.62% above the Token Terminal figure for the same scope and protocol revenue 1.57% above. That gap is reported as open.

Run `python3 checks.py` from the repository root for the small offline examples. They use fixtures and saved totals and need Python 3.10 or later with the standard library.

## How this work is produced

SQL, test scripts and documentation in this repository were generated with AI. My work was defining the metrics, running the queries on real data, checking the results against onchain evidence and deciding which corrections to accept. Each project page separates historical Dune results, figures derived from them and local examples.
