# Uniswap V3 · Validation results

Ethereum, UTC `[2026-06-14, 2026-07-14)`. Results refer to the later source snapshot unless stated otherwise.

| Question | Evidence | Result |
| --- | --- | --- |
| Do source keys survive the settings join? | [Source diagnostic](https://dune.com/queries/8126413/) | 3,105,887 on each side. No unmatched keys. |
| Does the full optimized path agree with the baseline? | [Same-statement comparison](https://dune.com/queries/8127558/) | 142 repairs on each side. No key, field or monetary differences. |
| Does explicit three-date replacement work here? | [Dune simulation](https://dune.com/queries/8127229/) | 2,821,005 retained plus 284,882 recomputed rows. No differences. |
| Did runtime meet the target? | [Run ledger](benchmark.csv) | No. The full median was 8 s and the three-date median 10 s. |
| What if one entire date disappears? | [Local dbt fixture](test/) | The incremental output retained a stale event. A full rebuild from complete input recovered the expected five rows. |

The default template overlaps two days before the last stored day, the stored day itself and any newer complete dates. The last comparison uses synthetic data in DuckDB. The historical Dune tests use SQL equivalents.

[Project](README.md) · [Refresh behavior](optimization_notes.md) · [Protocol settings](findings.md) · [Previous validation notes](https://github.com/six-decimals/onchain-data-portfolio/blob/b35dc742d87091d3eeaee74fa7141dd8502d596a/03-incremental-dbt/SUMMARY.md)
