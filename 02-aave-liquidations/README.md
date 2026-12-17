# Aave V3 · Daily liquidated debt on Ethereum

**308 events matched both lending legs.** Debt prices were available for 305, totaling **$14,310,881.46**. Filtering to events with both legs priced would keep 296 events and discard nine usable debt prices.

[Use the daily query](daily_debt.sql) · [Inspect the event model](liquidations_model.sql) · [Reconciliation](reconciliation.sql) · [Detailed figures](SUMMARY.md)

## Which number belongs on the dashboard?

The metric is debt repaid in liquidations in Aave V3's Ethereum main market. The study covers `[2026-06-14, 2026-07-14)` UTC. Show the event count, priced count and priced subtotal together. A collateral chart needs its own coverage measure.

| Dashboard measure | Events | Priced subtotal |
| --- | ---: | ---: |
| Liquidations, including missing prices | 308 | — |
| Priced debt | 305 | $14,310,881.46 |
| Priced collateral | 299 | $15,105,498.88 |
| Both prices present | 296 | — |

The [daily DuneSQL example](daily_debt.sql) reads `query_8092290`, uses minute prices and reports **one row per UTC day with events**. Reject days with `rejected_key_rows > 0`. Multiple quotes or inconsistent decimal metadata leave the USD value null. The price check is stricter than the historical reconciliation. Its small [local tests](../checks.py) cover duplicate keys, duplicate quotes, a cross-chain quote, missing prices and an all-unpriced day. The table above comes from the historical checks.

## Why the event index matters

[One transaction](https://etherscan.io/tx/0xfcdbe42aab031f78bbd55ab554d994139b34196a26eda941bfebb086153cf34b#eventlog) has four `LiquidationCall` events for four borrowers. The liquidator and the debt asset are the same throughout.

| Event index | USDT repaid |
| ---: | ---: |
| 958 | 0.704720 |
| 971 | 0.810977 |
| 980 | 0.563996 |
| 989 | 0.942706 |
| **Total** | **3.022399** |

Given one row per event on each side, joining on transaction and liquidator alone would produce 16 combinations and 12.089596 USDT. The two lending legs share the liquidation event index. Using `(tx_hash, evt_index)` preserves four pairs. The [local reproduction](../checks.py) uses the four receipt amounts. A separate token transfer has its own log index.

## Data contract

- [Q06](https://dune.com/queries/8092290/) emits 17 columns per decoded `LiquidationCall` including both raw and normalized token quantities, borrower, liquidator and `receive_atoken`. It has no USD columns.
- [Q08](https://dune.com/queries/8092306/) rebuilds those events, adds minute prices and checks `lending.borrow` and `lending.supply`. It returns a reconciliation summary. The two sides share a pricing method, so errors in a shared input can survive this check.
- [Q10](https://dune.com/queries/8092350/) closes the event ledger. All 12 missing-price cases are inside the 308 events. Three lack debt prices and nine lack collateral prices.

## Evidence

| Step | Dune query | Purpose |
| --- | --- | --- |
| Discovery | [Q01](https://dune.com/queries/8091621/) · [Q02](https://dune.com/queries/8092115/) · [Q03](https://dune.com/queries/8092234/) · [Q04](https://dune.com/queries/8092242/) | Decoded source and actual lending schemas |
| Scope | [Q05](https://dune.com/queries/8092277/) | Exclude two Lido and one EtherFi records per leg |
| Events | [Q06](https://dune.com/queries/8092290/) · [Q07](https://dune.com/queries/8092298/) | Event and amount checks, 29 assets, eight aToken events |
| Valuation | [Q08](https://dune.com/queries/8092306/) · [Q09](https://dune.com/queries/8092322/) | `PASS_EXACT_RECONCILIATION` and reconciliation of floating-point residuals |
| Ledger | [Q10](https://dune.com/queries/8092350/) | `PASS_CLOSED_LEDGER` |

Spellbook logic at the comparison commit · [Borrow](https://github.com/duneanalytics/spellbook/blob/f8e655c11eec6d11d2c1a1d3081e8511b9aa0395/dbt_subprojects/hourly_spellbook/macros/sector/lending/lending_enrich_borrow.sql) · [Supply](https://github.com/duneanalytics/spellbook/blob/f8e655c11eec6d11d2c1a1d3081e8511b9aa0395/dbt_subprojects/hourly_spellbook/macros/sector/lending/lending_enrich_supply.sql)

[Mapping, limitations and corrections](findings.md) · [Portfolio](../README.md)
