# What an incremental run can miss

A fee model can balance perfectly and still report the wrong protocol revenue. At $1,000 of fee base and a 1% fee, divisor 5 pays the protocol $2. Divisor 10 pays $1. Both leave zero residual if the LP share is calculated by subtraction. The [dbt test](test/) checks the expected directional splits, including a setting change inside one block.

## Two sources of drift

| Fixed Ethereum window | Trade rows | Missing fee base | Priced rows | Fees, USD |
| --- | ---: | ---: | ---: | ---: |
| [Earlier snapshot](https://dune.com/queries/8075341/) | 3,105,881 | 12,314 | 3,093,567 | 7,437,622.456387 |
| [Later snapshot](https://dune.com/queries/8127558/) | 3,105,887 | 12,224 | 3,093,663 | 7,437,623.041819 |
| Net change | +6 | −90 | +96 | +0.585432 |

**Upstream revisions.** The [source diagnostic](https://dune.com/queries/8126413/) found equal source and joined key sets in the later run. Comparing historical counts cannot tell us that exactly 90 existing trades gained prices. Adding six priced trades and filling 90 prices gives the same counts as removing 90 unpriced trades and adding 96 priced ones. A key-level diff across retained snapshots would distinguish them.

**Replacement behavior.** A full result and the [three-date simulation](https://dune.com/queries/8127229/) agreed on one snapshot. The simulation selects retained rows outside a prescribed range. A dbt adapter can instead derive the delete set from the dates in the new rows. In the [synthetic test](test/replay.py), every row for one date disappears upstream. A stale event survives the incremental run. A full rebuild from complete inputs restores the expected result.

For a published table I would stage the requested range, verify the source is complete for each date, then replace the certified dates including confirmed empty dates. I would compare expected and staged event keys in both directions, reject duplicates and replay the batch before promoting it. Missing input without a completion signal warrants investigation. Deleting a date on that evidence alone can erase valid data.

The model uses `block_date` as its replacement key and `(tx_hash, evt_index)` as its event key. The default start is two calendar days before the latest stored date. An explicit start and exclusive end can bound a backfill. Changes to the shared fee logic need a full rebuild. The template does not implement the certification procedure above.

## What did the smaller query save?

| Workload | Selected trades | Seconds, in recorded order | Median | Mean |
| --- | ---: | --- | ---: | ---: |
| [Full](https://dune.com/queries/8145809/) | 3,105,887 | 7, 8, 21, 5, 10 | 8 | 10.2 |
| [Three dates](https://dune.com/queries/8145953/) | 284,882 | 11, 13, 6, 7, 10 | 10 | 9.4 |

The smaller query selected 90.83% fewer trades. The primary median test missed the 50% improvement target. The mean points the other way because the full series contains a 21-second run. The first seven-second observation has no surviving query page. Its URL is blank in the [record](benchmark.csv). All ten observations are retained.

The benchmark used fixed dates. It changed the time span, time predicate and candidate-pool restriction together. Selected rows cannot establish bytes scanned. A follow-up would compare candidate-pool filtering on and off at a fixed date range and predicate, alternate execution order and collect scanned bytes and plan details if available.

## Correction record

- **29–30** · An incomplete query reference and a schema mix-up led to checking each source separately. The historical macro page [8126792](https://dune.com/queries/8126792/) now displays a different query under its old title. The [full-path check](parity_check.sql) has its own ID, [8127558](https://dune.com/queries/8127558/). I cannot verify the original standalone test from the current editor text.
- **31–32** · See [fee-state findings](findings.md) for the fixed block cutoff and the distinct-pool count.
- **33–35** · Separate process failures from model mismatches. Source changes invalidated a check against old totals. Test both paths on the same source snapshot.
- **36–39** · The benchmark engine was Medium. A wrongly assigned run link was removed. Keep the run ledger, SQL and link inventory together, and check that published files actually include the promised corrections.

[Previous detailed notes and original change log](https://github.com/six-decimals/onchain-data-portfolio/blob/b35dc742d87091d3eeaee74fa7141dd8502d596a/03-incremental-dbt/optimization_notes.md) · [Project](README.md)
