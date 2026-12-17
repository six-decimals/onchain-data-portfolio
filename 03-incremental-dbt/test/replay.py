"""Reproduce a vanishing partition in a private, disposable DuckDB database.

Run with the pinned Python environment in this directory. Reads the actual
incremental template and fee macros from the parent folder. No RPC or Dune.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from decimal import Decimal
from importlib.metadata import version

import duckdb

MODEL = Path(__file__).resolve().parents[1]
DBT = Path(sys.executable).with_name("dbt.exe" if os.name == "nt" else "dbt")
ENV = dict(os.environ, DBT_SEND_ANONYMOUS_USAGE_STATS="false",
           DBT_USE_COLORS="false", DBT_VERSION_CHECK="false")
FIXTURE = """
CREATE SCHEMA dex;
CREATE SCHEMA prices;
CREATE SCHEMA uniswap_v3_ethereum;
CREATE TABLE prices.usd(blockchain VARCHAR, contract_address VARCHAR,
                        minute TIMESTAMP, price DOUBLE);
CREATE TABLE uniswap_v3_ethereum.uniswapv3factory_evt_poolcreated AS
  SELECT 'pool' AS pool, 'A' AS token0, 'B' AS token1, 10000 AS fee,
         1 AS evt_block_number, 1 AS evt_index;
CREATE TABLE uniswap_v3_ethereum.uniswapv3pool_evt_setfeeprotocol AS
  SELECT 'pool' AS contract_address, 10 AS evt_block_number, 5 AS evt_index,
         5 AS feeprotocol0new, 10 AS feeprotocol1new;
CREATE TABLE changes(d DATE, tx VARCHAR, b INTEGER, i INTEGER,
                     token VARCHAR, amount DOUBLE);
INSERT INTO changes VALUES
  ('2026-07-10','prior',10,4,'A',1000),
  ('2026-07-10','sold_A',10,6,'A',1000),
  ('2026-07-10','sold_B',10,7,'B',1000),
  ('2026-07-11','gone',11,1,'A',1000),
  ('2026-07-12','kept',12,1,'B',1000);
CREATE VIEW dex.trades AS
  SELECT d AS block_date, CAST(d AS TIMESTAMP) AS block_time,
         b AS block_number, tx AS tx_hash, i AS evt_index,
         'pool' AS project_contract_address, token AS token_sold_address,
         1 AS token_sold_amount, amount AS amount_usd, 'ethereum' AS blockchain,
         'uniswap' AS project, '3' AS version FROM changes;
"""
REVISION = """
DELETE FROM changes WHERE tx='gone';
UPDATE changes SET amount=2000 WHERE tx='kept';
INSERT INTO changes VALUES ('2026-07-13','new',13,1,'A',NULL);
"""


def require(condition, msg):
    if not condition:
        raise RuntimeError(msg)


def prepare(tmp):
    (tmp / 'macros').mkdir()
    (tmp / 'models').mkdir()
    (tmp / 'dbt_project.yml').write_text(
        "name: replay\nversion: '1.0.0'\nconfig-version: 2\nprofile: replay\n"
        "vars:\n  model_start_date: '2026-07-10'\n  model_end_date: '2026-07-14'\n")
    (tmp / 'profiles.yml').write_text(
        "replay:\n  target: local\n  outputs:\n    local:\n      type: duckdb\n"
        "      path: fixture.duckdb\n      threads: 1\n")
    shutil.copyfile(MODEL / "fee_logic_macro.sql", tmp / "macros/fees.sql")
    sql = (MODEL / "incremental_model.sql").read_text(encoding="utf-8")
    # DuckDB date syntax and text addresses. No change to the replacement key.
    sql, dates = re.subn(
        r"DATE_ADD\(\s*'day',\s*-2,\s*MAX\(existing.block_date\)\s*\)",
        "(MAX(existing.block_date) - 2)", sql)
    sql, addresses = re.subn(r"\b0x[a-f0-9]{40}\b", r"'\g<0>'", sql)
    require((dates, addresses) == (1, 1), "Check the dialect conversions")
    (tmp / "models/incremental_model.sql").write_text(
        sql.strip().removesuffix(";") + "\n", encoding="utf-8")


def run(tmp, full=False):
    cmd = [str(DBT), "run", "--profiles-dir", ".", "--select", "incremental_model"]
    if full:
        cmd.append("--full-refresh")
    proc = subprocess.run(cmd, cwd=tmp, env=ENV, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    require(proc.returncode == 0, proc.stdout[-2500:])
    with duckdb.connect(str(tmp / "fixture.duckdb"), read_only=True) as con:
        return con.sql("SELECT tx_hash, evt_index, fee_divisor, fees_usd, "
                       "revenue_usd, fee_base_usd IS NULL FROM incremental_model "
                       "ORDER BY tx_hash, evt_index").fetchall()


def main():
    require(DBT.exists(), "Install dbt in the same environment as Python")
    print(" / ".join(f"{p} {version(p)}" for p in ("duckdb", "dbt-core", "dbt-duckdb")))
    with tempfile.TemporaryDirectory(prefix="event-replay-") as folder:
        tmp = Path(folder)
        prepare(tmp)
        db = str(tmp / "fixture.duckdb")
        with duckdb.connect(db) as conn:
            conn.execute(FIXTURE)
        first = run(tmp, full=True)
        expected = [('gone', 1, 5, 10, 2, False), ('kept', 1, 10, 10, 1, False),
                    ('prior', 4, 0, 10, 0, False), ('sold_A', 6, 5, 10, 2, False),
                    ('sold_B', 7, 10, 10, 1, False)]
        require(first == expected, f"Unexpected initial rows {first}")
        print("PASS  Same block, setting at index 5. Divisors at 4, 6, 7 are 0, 5, 10.")
        with duckdb.connect(db) as conn:
            conn.execute(REVISION)
        staged = run(tmp)
        truth = [('kept', 1, 10, 20, 2, False), ('new', 1, 5, 0, 0, True)] + expected[2:]
        require(staged == [expected[0]] + truth, f"Review adapter behavior {staged}")
        delta = sum(r[3] for r in staged) - sum(r[3] for r in truth)
        require(delta == Decimal(10), "Unexpected fee drift")
        print("REJECT  Incremental output has 6 rows. July 11 is empty upstream, "
              "but gone remains and adds $10 of fees.")
        # Only this isolated fixture is certified complete. An empty feed in
        # production could indicate a failed load. Never clear it on that basis.
        refreshed = run(tmp, full=True)
        require(refreshed == truth, f"Unexpected full rebuild {refreshed}")
        require(run(tmp) == refreshed, "Replay changed the checked columns")
        print("PASS  Full rebuild and replay both match the 5 expected rows "
              "on the six selected fields. The new row is unpriced.")


if __name__ == "__main__":
    main()
