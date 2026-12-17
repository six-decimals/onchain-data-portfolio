# Ethereum stablecoins · From transfers to a review queue

Two questions guide this project. How much of each token changed hands within a transaction? Which active addresses warrant review under a stated rule?

[Small SQL examples](transfer_examples.sql) · [Full movement query](movement.sql) · [Classification](https://dune.com/queries/8233932) · [Numeric results and query index](SUMMARY.md)

## What a transfer total misses

[USDC logs 240, 242 and 243](https://etherscan.io/tx/0x4f112cb6a1cb5565f36c30ad7e508c33703f952f6febfa68e8fdda80dfc3fe19#eventlog) each carry 17,000,000 base units. The intermediate addresses receive and send the same amount within this transaction. Each ends flat in USDC. The last address gains 17 USDC. Its identity and the purpose of the transfer remain separate questions.

| One transaction, one token | Sum of legs | Largest leg | Sum of positive net changes |
| --- | ---: | ---: | ---: |
| Three consecutive 17 USDC legs, observed | 51 | 17 | 17 |
| One sender pays 100 and 60 to two recipients, illustrative | 160 | 100 | 160 |
| A sends 100 to B and B returns 100, illustrative | 200 | 100 | 0 |

I keep positive transfers between nonzero, distinct addresses. Within each transaction and token I subtract sent amounts from receipts per address, then add the positive balances. The sum of all signed balances must be zero. An intermediary can provide a valuable service and still end flat. A real payment followed by a refund can also end flat.

**Main window** · Ethereum, USDC and USDT, `[2026-06-14, 2026-07-14)` UTC. The [coverage check](https://dune.com/queries/8171875) found 50,207,977 rows in each of the decoded and curated tables. For each token, row counts, distinct event key counts and raw amount totals matched. The check did not compare individual events across tables.

The [eligible set](https://dune.com/queries/8197270) had 45,639,272 transfers and 18,524,529 transaction-token groups. Figures below are billions of token units, rounded after summing.

| Token | Gross transfers | Sum of group maxima | Positive net credits | Net / gross |
| --- | ---: | ---: | ---: | ---: |
| USDC | 1,360.68 | 811.28 | 364.37 | 26.78% |
| USDT | 558.62 | 386.05 | 247.81 | 44.36% |

The split example shows an undercount. Across this window the sum of group maxima was **2.23×** net movement for USDC and **1.56×** for USDT. The direction depends on transaction structure. None of these totals measures retail purchases.

## What changes the review queue?

An address qualifies if at least one token has 10 or more nonzero transaction-token groups over at least four active days. Each of the 399,930 qualifying addresses gets up to four signals based on timing, counterparty concentration, funding and cost. The families can be correlated. Two or more send an address to review.

The cost test compares the entire transaction's execution fee with its combined USDC and USDT movement at nominal face value. Each qualifying address-token group inherits that comparison. The address may have paid none of the gas. The cost flag fires at the selected threshold when at least half of an address's qualifying groups meet the test.

| Required frequency | Cost flag | No flags | One family | Two or more | Extra reviews vs 50% |
| --- | ---: | ---: | ---: | ---: | ---: |
| **At least 50%** | 142,666 | 246,237 | 147,761 | **5,932** | — |
| At least 25% | 167,516 | 222,271 | 170,850 | 6,809 | 877 |
| At least once | 220,652 | 172,177 | 218,057 | 9,696 | 3,764 |

**What would a looser rule buy?** Moving from 50% to once adds 77,986 cost flags. Of those, 74,060 go from zero to one family, 3,764 cross from one to two and 162 were already in review. The queue grows **63.45%**. How many of the additional reviews are useful is unknown.

[Derive the transitions in SQL](review_changes.sql) using the three saved [Q11B rows](https://dune.com/queries/8233932). The rules are nested on the same cohort. Only the cost flag changes. This recovers group sizes without identifying individual addresses. The diagnostic query exposes all three choices. The 50% rule was selected after that comparison.

<details>
<summary>How many addresses can have more than two signals?</summary>

Timing, counterparty, funding and cost contribute 10,886 + 4,226 + 1,876 + 142,666 = 159,654 hits. The 147,761 single hits and two per reviewed address consume 159,625. The surplus is 29. A three-hit address uses one extra hit and a four-hit address uses two. That puts **15 to 29** addresses at three or four hits, leaving **5,903 to 5,917** with exactly two. Strong funding is a subset of the funding flag. These bounds follow from the totals.

</details>

## Where I would use it

For triage I would first sample the 877 addresses that enter at 25%, alongside addresses already in review. I would check transaction senders, contract roles and counterparties before deciding whether the extra workload pays off. A change of rule alone cannot establish accuracy.

The historical labels `organic candidate`, `ambiguous` and `likely inorganic` mean zero, one and at least two flags. An address is a proxy. The 1.48% review rate cannot estimate the share of bots, people or payment volume.

- [40 selected cases](https://dune.com/queries/8238924) covered 10,710 groups. Three families were recomputed. Funding was inherited. Only 12 cases had a public label.
- [Two adjacent windows](https://dune.com/queries/8239247) used three families in both windows, omitting funding. The main-window count with those three was 5,525. The earlier window had 3,306 out of 350,671.
- [Method and failure cases](findings.md) · [Comparison with Visa Onchain Analytics](comparison_analysis.md) · [Original expanded notes](https://github.com/six-decimals/onchain-data-portfolio/blob/b35dc742d87091d3eeaee74fa7141dd8502d596a/05-own-methodology/README.md) · [Portfolio](../README.md)
