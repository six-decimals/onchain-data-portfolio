# Comparison with the Visa Onchain Analytics Methodology

## Sources

Two public sources.

The article Making sense of stablecoins, by Cuy Sheffield, Visa, first published April 25, 2024, updated July 21, 2025.

The methodology note on the Transactions page of the Visa Onchain Analytics Dashboard.

https://corporate.visa.com/en/sites/visa-perspectives/trends-insights/making-sense-of-stablecoins.html

https://visaonchainanalytics.com/transactions

## What This Page Compares

First, a note on units. The comparison here concerns the dollar-volume adjustment on the Visa dashboard. My project classifies actors. It sorts 399,930 qualified address actor proxies, sustained onchain actors, into three classes. A volume percentage and an actor percentage cannot be translated into each other. So this page compares methods, never headline numbers.

## Their Method, in Their Own Terms

The dashboard splits stablecoin activity into Adjusted and Unadjusted.

The method draws on over 3 million labeled addresses sourced by Allium Labs. The labels are probabilistic determinations of the entities and thematic categories behind commonly used addresses.

Labeled organic categories enter Adjusted directly. Those categories include centralized exchanges, decentralized exchanges, lending, investment funds, minting and burning, and on and off ramps.

Heuristic filters handle the unlabeled addresses.

The single directional volume filter counts only the largest stablecoin amount transferred within a single transaction. It removes the redundant internal transactions of a complex smart contract interaction.

The 30-day threshold excludes unlabeled addresses with more than 1,000 transactions or 10 million dollars in transfer volume in a given 30-day period.

Retail Sized covers Adjusted transactions under 250 dollars.

Their page calls these filters best-guess approaches. It says they are not exhaustive. It says the labeling coverage keeps improving.

The filters and methodology were agreed on collaboratively by Visa, Artemis, Allium, and Castle Island Ventures.

## What I Read in That Design

This is my reading from the outside. It may be wrong. I see three constraints.

The method runs across many chains and many coins every day. The rules must stay cheap at scale. The label layer must stay reusable across many chains and outputs.

The main readers need stable and citable aggregates. The output is therefore a set of continuously refreshed point metrics rather than classifications with unresolved classes.

A public cross-chain product needs categories that stay legible at aggregate scale. Its disclosed method therefore combines entity labels, transaction-structure reduction, and rolling activity thresholds. It does not attempt a three-class behavioral judgment for every sustained actor.

Under those constraints the design makes sense to me. My project ran under different constraints. That difference explains the three differences below.

## Difference One. What Can Be Checked.

They publish the filter descriptions and the thresholds. An outside reader can reconstruct the stated heuristic logic.

The exact label set and the implementation used by the dashboard are not published on these pages. The exact dashboard figures cannot be independently derived from the public materials alone. That is a normal boundary for a commercial data product, not a methodological flaw.

My project is smaller than theirs in every dimension. That smallness bought one property. Every classification rule, every threshold, and every query is public. Anyone can run my method and check my numbers line by line.

## Difference Two. Where the Methods Converge, and Where They Split.

Two pairs converge. Neither pair is an equation.

Their single directional volume filter keeps the largest stablecoin transfer inside one transaction. My counterpart is balanced transaction-token movement. I merge 45,639,272 eligible main-window events into 18,524,529 transaction-token groups before any judgment. Both moves address event multiplicity before higher-level analysis. They work at different grains and retain different quantities. One keeps the largest transfer. The other keeps one balanced transaction-token movement measure.

In the second pair, their labels and thresholds determine which transfers enter adjusted volume. My four signal families classify qualified actor proxies by temporal behavior, counterparty concentration, funding source, and economic rationality. The goals converge. The units do not.

The split is what gets judged. Their method categorizes through entity labels, transaction-structure reduction, and activity thresholds. It does not attempt a per-actor behavioral judgment. My signal families ask what the behavior of each sustained actor looks like in the public data.

Entity labels appear in my work at two edges. A label can veto one path into the funding family. Labels annotate the audit cases after selection. No label alone places an address into any of the three classes.

Both sides state their limits. Their page says best-guess and not exhaustive. My documentation publishes sensitivity tables and keeps the unresolved actors visible.

## Difference Three. The Shape of the Deliverable.

Their deliverable is a set of continuously updated aggregate metrics. Volume, counts, Retail Sized shares, category splits, and time series all refresh on the dashboard. In the article, one 30-day window adjusts from 3.9 trillion dollars to 817.5 billion dollars of volume.

My deliverable is one frozen actor-level classification that preserves uncertainty. The `organic candidate` class holds 61.6 percent of the 399,930 actors. The `ambiguous` class holds 36.9 percent. The `likely inorganic` class holds 1.5 percent. I publish strict and inclusive bounds so the ambiguous middle stays visible.

I also publish the sensitivity in both directions. Across three economic threshold settings the `likely inorganic` count moves from 9,696 to 6,809 to 5,932. The `organic candidate` count moves from 172,177 to 222,271 to 246,237.

The different output shapes follow from different estimands and product requirements.

## Why the Two Numbers Must Not Be Compared Directly

The deeper reason is that the two methods estimate different things.

Their Adjusted is an aggregate volume measure. It is produced after removing labeled bots, intra-exchange activity, redundant internal smart-contract transfers, and unlabeled addresses above its rolling activity thresholds. It keeps centralized exchange deposits and withdrawals, decentralized exchange volume, lending, and similar labeled categories as organic activity.

My `organic candidate` asks a different question about a different unit. It asks whether the behavior of a sustained actor looks organic under four public rules.

Different targets. Different units. Different chains. Different windows. A gap between the two outputs proves nothing about either side.

The valid comparison is therefore the method-level comparison above.

## One Possible Complement

One small thought follows from the split above.

Because the labels are probabilistic determinations, behavioral disagreement can help prioritize cases for human review. A method that classifies by behavior, and that lets no label place an address into a class alone, can surface those disagreement cases. That is a narrower claim than validation.

My sensitivity tables show how my results move when thresholds move. They do not show that my classes match true identities. My own known-entity audit returned an inconclusive result on exactly that question. The audit machinery itself is public.

| Evidence | Public query |
| --- | --- |
| 05-Q12A-known-entity-extreme-case-audit | https://dune.com/queries/8238802 |
| 05-Q12B-individual-case-evidence-audit | https://dune.com/queries/8238924 |
| 05-Q12C-two-window-lightweight-validation | https://dune.com/queries/8239247 |

My project can only test what public data can compute. It cannot see how the label set is built. So this would be a partial screen at best. The direction still seems useful to me.

## An Attempt at Their Open Question

The article ends with an invitation. It asks what the best methodologies are for adjusted volume.

This repository does not yet estimate adjusted volume. It is not a full answer. It offers one candidate component. That component is a fully public behavioral classification layer, auditable line by line. It could become one input to such an estimate.

Anyone can rerun it, dispute it, or improve it. I would welcome all three.
