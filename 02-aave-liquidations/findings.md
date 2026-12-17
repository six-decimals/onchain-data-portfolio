# Aave V3 · What reconciliation establishes

[Model](liquidations_model.sql) · [Comparison](reconciliation.sql) · [Frozen ledger](SUMMARY.md) · [Ten Dune queries](README.md#evidence)

## Choosing the source

The [decoded event table](https://dune.com/queries/8091621/) exposes 16 fields. A catalog search initially missed live tables. [Inventory](https://dune.com/queries/8092115/) and direct schema checks located two lending records per liquidation, a [borrow record](https://dune.com/queries/8092234/) with 20 fields and a [supply record](https://dune.com/queries/8092242/) with 19.

The event model reads `aave_v3_ethereum.Pool_evt_LiquidationCall` within the time window. The explicit `project = 'aave'` and `version = '3'` conditions are on the **lending tables**. Q06 does not pin the emitting contract. The two-way key comparison supports the main-market scope for this snapshot. Before extending the model, check the distribution of pool contract addresses and maintain an approved deployment list with block ranges.

## Event and leg mapping

Each row describes one liquidation event. Pair the two lending records using `(tx_hash, evt_index)` on Ethereum. Include chain in a multi-chain key. A token transfer or a protocol-fee transfer can have its own index.

| Decoded field | Debt record | Collateral record |
| --- | --- | --- |
| `user` | Borrower | Depositor |
| `liquidator` | Liquidator and repayer | Liquidator and withdrawal destination |
| `debtAsset` / `collateralAsset` | Debt asset | Collateral asset |
| `debtToCover` / `liquidatedCollateralAmount` | Raw debt quantity | Raw collateral quantity |

The model retains positive quantities. The two normalized lending amounts are negative. Validate their signs before comparing magnitudes. Preserve `receiveAToken` because collateral can be delivered as aTokens. Neither the difference between the two USD sums nor the difference between two token amounts measures liquidator profit.

## Four checks and a coverage decision

1. [Q05](https://dune.com/queries/8092277/) reported 308 distinct main-market events per side. The separate markets contributed two Lido and one EtherFi rows per leg outside this scope.
2. [Q07](https://dune.com/queries/8092298/) checked the event mapping, normalized token amounts and 29 assets' decimal metadata. Eight liquidations used aTokens.
3. [Q08](https://dune.com/queries/8092306/) checked surplus keys, fields, signs, token quantities, USD null status and priced amounts. The pass condition also expects 308 keys per side. A new valid window may have different counts.
4. [Q09](https://dune.com/queries/8092322/) separated floating-point summation artifacts from row differences. [Q10](https://dune.com/queries/8092350/) closed the difference ledger. The 296 fully priced events, three missing debt prices and nine missing collateral prices sum to 308.

Two sides can agree when both lack a price. The historical enrichment uses price decimals, then token metadata, then a fallback of 18. It shares the minute pricing method with the comparison. Matching USD fields tests consistency with that method. Independent price accuracy needs a different source.

The [daily example](daily_debt.sql) treats multiple quotes, a decimal conflict and a missing quote as unpriced. Duplicate event keys are quarantined and counted. Do not publish days with rejected keys. A day with no input rows has no output. A day with events but no usable quote has a null priced sum.

## Corrections

- **21–24** · Incomplete catalogs and references to missing tables led to incorrect schema assumptions. Verify table availability and inspect actual column types before joining.
- **25–26** · A correct inclusion-exclusion expression was nearly changed. Keep the arithmetic check executable and track procedural issues separately.
- **27–28** · Reconstructed query drafts failed review. The evidence index uses the original accepted SQL. Preserve a query's text with its outputs when freezing a result.

[Earlier schema tables and complete historical correction log](https://github.com/six-decimals/onchain-data-portfolio/blob/b35dc742d87091d3eeaee74fa7141dd8502d596a/02-aave-liquidations/findings.md) · [Overview](README.md)
