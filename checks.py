"""Run small examples offline with Python 3.10+ and SQLite. No chain downloads."""
from datetime import datetime
from decimal import Decimal
from pathlib import Path
import sqlite3

HERE = Path(__file__).resolve().parent


def check(label, actual, expected):
    if actual != expected:
        raise RuntimeError(f"{label}\nExpected {expected}\nReceived {actual}")
    print("PASS ", label)


def run(db, name):
    sql = (HERE / name).read_text(encoding="utf-8")
    # SQLite stores ISO timestamps as text. No logic changes in the examples.
    sql = sql.replace("TIMESTAMP '2026-", "'2026-")
    return db.execute(sql).fetchall()


def truncate(unit, value):
    if value is None:
        return None
    fmt = {"minute": "%Y-%m-%d %H:%M:00", "day": "%Y-%m-%d"}[unit]
    return datetime.fromisoformat(value).strftime(fmt)


def aave(db):
    # Four USDT repayments from the receipt linked in the Aave README.
    # The two sides below are projections of those four events.
    db.execute("CREATE TABLE legs(tx TEXT, liquidator TEXT, idx INTEGER, raw INTEGER)")
    db.executemany("INSERT INTO legs VALUES ('tx', 'liq', ?, ?)",
                   [(958, 704720), (971, 810977), (980, 563996), (989, 942706)])
    join = """SELECT COUNT(*), SUM(d.raw) FROM legs d JOIN legs c
              ON d.tx=c.tx AND d.liquidator=c.liquidator"""
    check("Pairing by tx and liquidator creates 16 pairs and 12.089596 USDT",
          db.execute(join).fetchone(), (16, 12089596))
    check("The shared event index preserves 4 pairs and 3.022399 USDT",
          db.execute(join + " AND d.idx=c.idx").fetchone(), (4, 3022399))

    db.create_function("DATE_TRUNC", 2, truncate)
    db.executescript("""
        ATTACH DATABASE ':memory:' AS prices;
        CREATE TABLE query_8092290(block_time TEXT, tx_hash TEXT, evt_index INTEGER,
                                  debt_asset TEXT, debt_amount REAL, debt_decimals INTEGER);
        CREATE TABLE prices.usd(minute TEXT, contract_address TEXT, price REAL,
                                decimals INTEGER, blockchain TEXT);
        INSERT INTO query_8092290 VALUES
            ('2026-07-01 12:00:59','a',1,'A',10,6),
            ('2026-07-01 12:00:59','a',2,'A',20,6),
            ('2026-07-01 12:00:59','b',1,'B',5,6),
            ('2026-07-01 12:00:59','c',1,'C',8,6),
            ('2026-07-01 12:00:59','d',1,'A',99,6),
            ('2026-07-01 12:00:59','d',1,'A',99,6),
            ('2026-07-02 12:00:01','e',1,'A',10,6),
            ('2026-07-02 12:00:01','f',1,'C',10,6);
        INSERT INTO prices.usd VALUES
            ('2026-07-01 12:00:00','A',2,6,'ethereum'),
            ('2026-07-01 12:00:00','A',9,6,'another_chain'),
            ('2026-07-01 12:00:00','C',2,6,'ethereum'),
            ('2026-07-01 12:00:00','C',3,6,'ethereum'),
            ('2026-07-02 12:00:00','A',1,18,'ethereum');
    """)
    check("Daily debt rejects duplicate keys, isolates quote issues and keeps NULL",
          run(db, "02-aave-liquidations/daily_debt.sql"),
          [('2026-07-01', 6, 2, 4, 3, 2, 2, 1, 60),
           ('2026-07-02', 2, 0, 2, 2, 0, 2, 0, None)])


def screening(db):
    check("Gross, largest and positive net credits with zero conservation error",
          run(db, "05-own-methodology/transfer_examples.sql"),
          [('return', 'USDC', 200, 100, 0, 0), ('route', 'USDC', 51, 17, 17, 0),
           ('split', 'USDC', 160, 100, 160, 0), ('swap', 'USDC', 100, 100, 100, 0),
           ('swap', 'USDT', 100, 100, 100, 0)])
    check("Marginal review workload from frozen Q11B aggregates",
          run(db, "05-own-methodology/review_changes.sql"),
          [('50%', '25%', 24850, 23966, 877, 7, 1),
           ('50%', 'any', 77986, 74060, 3764, 162, 1),
           ('25%', 'any', 53136, 50094, 2887, 155, 1)])
    extra = sum([10886, 4226, 1876, 142666]) - 147761 - 2 * 5932
    check("15 to 29 addresses can have three or four signal families",
          ((extra + 1) // 2, extra), (15, 29))


def fees(db):
    rows = run(db, "01-fee-base-fix/policy_cases.sql")
    check("Seven proposed fee-base decisions on synthetic examples",
          (len(rows), [r for r in rows if not r[-1]]), (7, []))
    fee = Decimal('1000') * Decimal('0.01')
    splits = [(fee / d, fee - (fee - fee / d) - fee / d) for d in (5, 10)]
    check("Both sides balance even if the wrong divisor is used", splits, [(2, 0), (1, 0)])
    check("Net change in priced rows across two snapshots",
          (3105887 - 12224) - (3105881 - 12314), 96)


if __name__ == "__main__":
    with sqlite3.connect(":memory:") as db:
        screening(db)
        aave(db)
        fees(db)
    print("Local examples only. Run the dbt adapter test separately.")
