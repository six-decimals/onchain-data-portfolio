# When did the protocol start earning a share of a swap fee?

The model needs a state for **one pool, one trade and the input token**. A daily fee rate cannot distinguish a trade before a setting change from a trade later in the same block.

## Observations at Ethereum block 25,622,409

The [fixed-block inventory](https://dune.com/queries/8122281/) found 71,570 created pools. Exactly 71,381 emitted one `SetFeeProtocol` event each, 189 had none and zero had more than one. The event keys were unique and all setting events matched a pool. A zero-valued field, a pool with no event and an event that leaves state unchanged are different cases.

The [earlier scan](https://dune.com/queries/8121270/) exposes `first_fee_setting_time_utc` as `MIN(evt_block_time)`. That inventory has its own scope. The fixed-block count query does not return this timestamp. Neither count nor time alone identifies a caller's intent. The governance record separately describes [the initial rollout](https://gov.uniswap.org/t/executed-unification-proposal/25881) and [a later expansion](https://gov.uniswap.org/t/executed-temp-check-protocol-fee-expansion-eight-more-chains-and-remaining-mainnet-v3-pools/26035).

## Translating the state into revenue

1. Seed both directional divisors with zero at pool creation.
2. Append the two new values at each setting event. Order by block number and event index within the pool.
3. Use `LEAD` to find the next boundary. A swap receives the last setting preceding its own event, including state from before the reporting window.
4. Select the divisor with the sold token. Estimate the swap fee from the base and fee tier. A zero divisor means no protocol share. Missing input mappings require a separate check because the macro also produces zero for an invalid divisor.

In the [local dbt fixture](test/), a setting event at index 5 changes divisors to 5 and 10. Selling token A at index 4 accrues no protocol revenue. At indices 6 and 7, equal $10 fees on opposite sides accrue $2 and $1 respectively. This test uses a synthetic pool.

For a new deployment I would separately check trade keys lost to the interval join, duplicate intervals, unknown sold tokens and divisors outside the supported range. Restricting candidate pools can reduce intermediate work but must retain their earlier state history.

## Evidence and corrections

- Source schemas · [PoolCreated](https://dune.com/queries/8120957/) · [SetFeeProtocol](https://dune.com/queries/8122289/) · [Trades](https://dune.com/queries/8120988/) · [Minute prices](https://dune.com/queries/8121053/)
- **31** · A moving time cutoff changed event counts. Pin the block when reporting the structure.
- **32** · A large event count initially suggested repeated updates. Grouping by pool showed one event per covered pool at the pinned cutoff. Future updates still require the interval logic.
- [Earlier investigation](https://github.com/six-decimals/onchain-data-portfolio/blob/b35dc742d87091d3eeaee74fa7141dd8502d596a/03-incremental-dbt/findings.md) · [Model](incremental_model.sql) · [Project](README.md)
