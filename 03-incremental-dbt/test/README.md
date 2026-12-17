# Can a vanished trading day survive an incremental rebuild?

This test reads the [repository template](../incremental_model.sql) and [fee macros](../fee_logic_macro.sql), creates a temporary dbt project and runs four builds against synthetic data in DuckDB. It needs no warehouse credentials or existing database.

From the repository root with Python 3.12 on macOS or Linux, use a separate environment.

```sh
replay_env="$(mktemp -d)"
python3.12 -m venv "$replay_env"
"$replay_env/bin/python" -m pip install -r 03-incremental-dbt/test/requirements.txt
"$replay_env/bin/python" 03-incremental-dbt/test/replay.py
```

Or use `python 03-incremental-dbt/test/replay.py` in an environment with the [pinned dependencies](requirements.txt).

## Expected result

| Step | Rows | Estimated fees | Interpretation |
| --- | ---: | ---: | --- |
| Initial full rebuild | 5 | $50 | Settings change at index 5. Trades at 4, 6 and 7 see divisors 0, 5 and 10. |
| Incremental after revision | 6 | $60 | Reject. A stale July 11 trade adds $10. |
| Full rebuild on revised inputs | 5 | $50 | Matches the expected keys, divisors, fees, revenue and null flags. |
| Replay | 5 | $50 | The six selected fields stay unchanged. |

The input deletes the last trade for July 11, doubles the value of a July 12 trade and adds an unpriced July 13 trade. A delete driven by dates present in the incoming rows misses July 11. The test prints `REJECT` for the stale intermediate state and returns success only when it reproduces that failure and verifies recovery. This is a characterization test. If the model changes to handle empty dates, update the intermediate expectation after confirming the corrected output.

The [script](replay.py) changes the date arithmetic syntax, quotes a hexadecimal pool address as text and removes a trailing statement terminator in a temporary copy. The synthetic pool avoids the AVAIL price branch. DuckDB and DuneSQL can differ in numeric evaluation. This tests event order, direction and incremental behavior on dbt-duckdb. It does not certify Dune execution or a deployed pipeline.

[Refresh design](../optimization_notes.md) · [Project](../README.md)
