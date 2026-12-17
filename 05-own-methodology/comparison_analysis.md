# Comparing address screening with Visa Onchain Analytics

The [Visa transactions dashboard](https://visa.allium.so/transactions) estimates adjusted stablecoin volume and transaction counts. My [Ethereum study](README.md) creates an address review list. The unit matters whenever a client asks why two charts diverge.

## What changed in the public method?

Visa's [September 18, 2026 changelog](https://visa.allium.so/changelog) reports a refresh from roughly 15 million to 600 million labeled addresses, broader identification of automated and infrastructure activity and new short-term routing checks. It describes the adjusted-volume definition as unchanged. Adjusted volume fell, while adjusted transaction count declined by less than 2%.

My [earlier comparison](https://github.com/six-decimals/onchain-data-portfolio/blob/b35dc742d87091d3eeaee74fa7141dd8502d596a/05-own-methodology/comparison_analysis.md) drew on [an earlier Visa article](https://corporate.visa.com/en/sites/visa-perspectives/trends-insights/making-sense-of-stablecoins.html) and a prior methodology page. Its label count and category discussion are historical. The refresh note explicitly describes exclusions for labeled exchanges, contracts, bots, bridges and other infrastructure, as well as minting and burning. I use that dated note for the refresh. The precise label list and full implementation remain outside this study.

## Why a client could see a large change

A high-value automated route can account for few transactions. Relabeling it can change dollars much more than counts even when the underlying transfers stay the same. The changelog gives an example involving a Solana program. This project covers Ethereum and does not identify that program.

In the other direction, thousands of new low-value addresses can greatly expand a review queue while barely moving a volume chart. In my fixed cohort, lowering one screening threshold from 50% to any qualifying occurrence adds 3,764 addresses. We cannot convert that count into excluded dollars. A transaction may involve several flagged addresses and a single address may serve many users.

## How I would investigate a reported drop

1. Freeze chains, contracts, time boundaries and the input snapshot. Compare gross transfers and the transaction keys before applying labels.
2. On the same input, compare both label versions with rules held fixed. Then vary the rules with labels held fixed. Show any interaction separately.
3. Count transaction keys once, report the volume and transaction-count changes together, and inspect the largest changed routes. Report the unassigned remainder when label history is unavailable.

This is a proposed comparison. Running it would require versioned labels and rules. The [largest-leg examples](transfer_examples.sql) test counting choices on isolated transactions. They do not reconstruct Visa's dashboard.

[Method](README.md) · [Threshold calculations](review_changes.sql) · [Portfolio](../README.md)
