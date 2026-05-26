#!/usr/bin/env python3
"""
Load parquet into stg.Locations / stg.Transactions.

Methods:
  pyodbc  - fast_executemany batched INSERT (benchmark-friendly)
  bcp     - CSV export + bcp.exe (fastest on Windows client)
  bulk    - CSV + BULK INSERT (requires Docker bind mount data/import)

Use --skip-pipeline (default when --limit-rows is set) to load stg only.
"""

from __future__ import annotations

import argparse
import csv
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

import pandas as pd
import pyodbc

TX_COLUMNS = [
    "LocationId",
    "CustomerId",
    "Timestamp",
    "Type",
    "GameName",
    "GameId",
    "MachineId",
    "ProductPos",
    "ProductName",
    "ProductValue",
]

BCP_EXE = Path(r"C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\bcp.exe")
IMPORT_DIR = Path(__file__).resolve().parents[1] / "data" / "import"
DELIM = "|"


def log(msg: str) -> None:
    print(msg, flush=True)


def pick_driver() -> str:
    for name in ("ODBC Driver 18 for SQL Server", "ODBC Driver 17 for SQL Server", "SQL Server"):
        if name in pyodbc.drivers():
            return name
    raise RuntimeError(f"No SQL Server ODBC driver. Installed: {pyodbc.drivers()}")


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Load arcade parquet into stg (benchmark + bulk options).")
    p.add_argument("--server", default="localhost")
    p.add_argument("--database", default="ArcadeAnalytics")
    p.add_argument("--trusted", action="store_true", default=True)
    p.add_argument("--no-trusted", dest="trusted", action="store_false")
    p.add_argument("--uid", default=None)
    p.add_argument("--pwd", default=None)
    p.add_argument("--locations", type=Path, default=Path(r"C:\Users\ca_jo\Downloads\Locations (1).parquet"))
    p.add_argument("--transactions", type=Path, default=Path(r"C:\Users\ca_jo\Downloads\Transactions (1).parquet"))
    p.add_argument("--batch-size", type=int, default=10_000)
    p.add_argument("--limit-rows", type=int, default=None, help="Load only first N transaction rows (benchmark).")
    p.add_argument("--method", choices=("pyodbc", "bcp", "bulk"), default="pyodbc")
    p.add_argument("--skip-pipeline", action="store_true", help="Do not run etl.usp_RunFullPipeline.")
    p.add_argument("--run-pipeline", dest="skip_pipeline", action="store_false")
    p.set_defaults(skip_pipeline=None)
    return p.parse_args()


def resolve_skip_pipeline(args: argparse.Namespace) -> bool:
    if args.skip_pipeline is None:
        return args.limit_rows is not None
    return args.skip_pipeline


def connect(args: argparse.Namespace, *, autocommit: bool = False) -> pyodbc.Connection:
    driver = pick_driver()
    if args.trusted and not args.uid and not args.pwd:
        cs = (
            f"DRIVER={{{driver}}};SERVER={args.server};DATABASE={args.database};"
            "Trusted_Connection=yes;TrustServerCertificate=yes;"
        )
    else:
        cs = (
            f"DRIVER={{{driver}}};SERVER={args.server};DATABASE={args.database};"
            f"UID={args.uid};PWD={args.pwd};TrustServerCertificate=yes;"
        )
    return pyodbc.connect(cs, autocommit=autocommit)


def scalar(conn: pyodbc.Connection, sql: str) -> int:
    cur = conn.cursor()
    cur.execute(sql)
    row = cur.fetchone()
    return int(row[0]) if row and row[0] is not None else 0


def ensure_import_table(conn: pyodbc.Connection) -> None:
    sql = """
    IF OBJECT_ID(N'stg.TransactionsImport', N'U') IS NULL
    BEGIN
        CREATE TABLE stg.TransactionsImport (
            LocationId INT NOT NULL, CustomerId BIGINT NOT NULL,
            [Timestamp] DATETIME2(7) NOT NULL, [Type] VARCHAR(20) NOT NULL,
            GameName VARCHAR(300) NULL, GameId INT NULL, MachineId INT NULL,
            ProductPos VARCHAR(300) NULL, ProductName VARCHAR(300) NULL, ProductValue FLOAT NULL
        );
    END;
    """
    cur = conn.cursor()
    cur.execute(sql)
    conn.commit()


def finalize_import(conn: pyodbc.Connection) -> None:
    cur = conn.cursor()
    cur.execute(
        """
        INSERT INTO stg.Transactions
        (LocationId, CustomerId, [Timestamp], [Type], GameName, GameId, MachineId, ProductPos, ProductName, ProductValue)
        SELECT LocationId, CustomerId, [Timestamp], [Type], GameName, GameId, MachineId, ProductPos, ProductName, ProductValue
        FROM stg.TransactionsImport;
        TRUNCATE TABLE stg.TransactionsImport;
        """
    )
    conn.commit()


def truncate_stg(conn: pyodbc.Connection) -> None:
    cur = conn.cursor()
    cur.execute("TRUNCATE TABLE stg.TransactionsImport;")
    cur.execute("TRUNCATE TABLE stg.Transactions;")
    cur.execute("TRUNCATE TABLE stg.Locations;")
    conn.commit()
    log("  Truncated stg.Locations, stg.Transactions, stg.TransactionsImport.")


def load_locations(conn: pyodbc.Connection, loc: pd.DataFrame) -> None:
    sql = "INSERT INTO stg.Locations (LocationId, LocationName) VALUES (?, ?)"
    rows = [(int(r.LocationId), str(r.LocationName)) for r in loc.itertuples(index=False)]
    cur = conn.cursor()
    cur.fast_executemany = True
    cur.executemany(sql, rows)
    conn.commit()
    log(f"  stg.Locations: {len(rows):,} rows.")


def tx_row_tuple(row: pd.Series) -> tuple:
    ts = row["Timestamp"]
    if hasattr(ts, "to_pydatetime"):
        ts = ts.to_pydatetime()
    return (
        int(row["LocationId"]),
        int(row["CustomerId"]),
        ts,
        str(row["Type"]),
        None if pd.isna(row["GameName"]) else str(row["GameName"]),
        None if pd.isna(row["GameId"]) else int(row["GameId"]),
        None if pd.isna(row["MachineId"]) else int(row["MachineId"]),
        None if pd.isna(row["ProductPos"]) else str(row["ProductPos"]),
        None if pd.isna(row["ProductName"]) else str(row["ProductName"]),
        None if pd.isna(row["ProductValue"]) else float(row["ProductValue"]),
    )


def load_transactions_pyodbc(conn: pyodbc.Connection, tx: pd.DataFrame, batch_size: int) -> dict:
    sql = """
        INSERT INTO stg.Transactions
        (LocationId, CustomerId, [Timestamp], [Type], GameName, GameId, MachineId, ProductPos, ProductName, ProductValue)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """
    total = len(tx)
    batches = max(1, (total + batch_size - 1) // batch_size)
    log(f"  Method=pyodbc | rows={total:,} | batch_size={batch_size:,} | batches={batches}")

    cur = conn.cursor()
    cur.fast_executemany = True
    t_all = time.perf_counter()
    loaded = 0

    for bi in range(1, batches + 1):
        start = (bi - 1) * batch_size
        chunk = tx.iloc[start : start + batch_size]
        t_batch = time.perf_counter()
        rows = [tx_row_tuple(chunk.iloc[i]) for i in range(len(chunk))]
        cur.executemany(sql, rows)
        conn.commit()
        batch_sec = time.perf_counter() - t_batch
        loaded += len(rows)
        elapsed = time.perf_counter() - t_all
        batch_rps = len(rows) / batch_sec if batch_sec > 0 else 0.0
        cum_rps = loaded / elapsed if elapsed > 0 else 0.0
        log(
            f"    batch {bi}/{batches}: +{len(rows):,} in {batch_sec:.2f}s "
            f"({batch_rps:,.0f} rows/s) | total {loaded:,}/{total:,} ({cum_rps:,.0f} rows/s avg)"
        )

    total_sec = time.perf_counter() - t_all
    return {"method": "pyodbc", "rows": loaded, "seconds": total_sec, "rows_per_sec": loaded / total_sec if total_sec else 0}


def format_csv_value(val) -> str:
    if val is None or (isinstance(val, float) and pd.isna(val)) or pd.isna(val):
        return ""
    if isinstance(val, pd.Timestamp):
        return val.strftime("%Y-%m-%d %H:%M:%S.%f")
    return str(val)


def export_transactions_csv(tx: pd.DataFrame, csv_path: Path) -> None:
    t0 = time.perf_counter()
    out = tx.copy()
    out["Timestamp"] = out["Timestamp"].dt.strftime("%Y-%m-%d %H:%M:%S.%f")
    for col in ("LocationId", "CustomerId", "GameId", "MachineId"):
        out[col] = out[col].apply(lambda v: "" if pd.isna(v) else str(int(v)))
    out["ProductValue"] = out["ProductValue"].apply(lambda v: "" if pd.isna(v) else repr(float(v)))
    out.to_csv(
        csv_path,
        sep=DELIM,
        index=False,
        header=False,
        na_rep="",
        quoting=csv.QUOTE_MINIMAL,
        lineterminator="\r\n",
    )
    log(f"  CSV export: {len(tx):,} rows -> {csv_path} ({time.perf_counter() - t0:.1f}s)")


def parse_bcp_rows_copied(stdout: str) -> int | None:
    matches = re.findall(r"(\d+)\s+linhas?\s+copiadas", stdout, flags=re.IGNORECASE)
    if not matches:
        return None
    return int(matches[-1])


def load_transactions_bcp(args: argparse.Namespace, conn: pyodbc.Connection, tx: pd.DataFrame, csv_path: Path | None = None) -> dict:
    if not BCP_EXE.exists():
        raise FileNotFoundError(f"bcp.exe not found at {BCP_EXE}")

    tmp = csv_path is None
    if csv_path is None:
        IMPORT_DIR.mkdir(parents=True, exist_ok=True)
        csv_path = IMPORT_DIR / "transactions_bcp.csv"

    export_transactions_csv(tx, csv_path)
    t0 = time.perf_counter()
    cmd = [
        str(BCP_EXE),
        "stg.TransactionsImport",
        "in",
        str(csv_path),
        "-S",
        args.server,
        "-d",
        args.database,
        "-c",
        "-t",
        DELIM,
        "-k",
    ]
    if args.trusted and not args.uid:
        cmd.extend(["-T"])
    else:
        cmd.extend(["-U", args.uid or "sa", "-P", args.pwd or ""])

    log(f"  Method=bcp | rows={len(tx):,} (bcp loads entire file; --batch-size ignored)")
    log(f"    cmd: {' '.join(cmd[:10])} ...")
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.stdout.strip():
        for line in proc.stdout.strip().splitlines():
            log(f"    bcp: {line}")
    copied = parse_bcp_rows_copied(proc.stdout)
    if proc.returncode != 0 or copied != len(tx) or "SQLState" in proc.stdout:
        if proc.stderr.strip():
            log(proc.stderr)
        detail = f"copied={copied}" if copied is not None else "copied=unknown"
        raise RuntimeError(f"bcp failed (exit={proc.returncode}, {detail}, expected={len(tx):,})")

    t_bcp = time.perf_counter() - t0
    bcp_rps = len(tx) / t_bcp if t_bcp > 0 else 0.0
    log(f"    bcp import: {len(tx):,} rows in {t_bcp:.2f}s ({bcp_rps:,.0f} rows/s)")

    t_fin = time.perf_counter()
    finalize_import(conn)
    fin_sec = time.perf_counter() - t_fin
    log(f"    finalize INSERT->stg.Transactions: {fin_sec:.2f}s")

    total_sec = time.perf_counter() - t0
    if tmp:
        csv_path.unlink(missing_ok=True)
    rows = len(tx)
    return {"method": "bcp", "rows": rows, "seconds": total_sec, "rows_per_sec": rows / total_sec if total_sec else 0}


def load_transactions_bulk(args: argparse.Namespace, conn: pyodbc.Connection, tx: pd.DataFrame) -> dict:
    IMPORT_DIR.mkdir(parents=True, exist_ok=True)
    csv_path = IMPORT_DIR / "transactions.csv"
    container_path = "/var/opt/mssql/import/transactions.csv"

    export_transactions_csv(tx, csv_path)
    t0 = time.perf_counter()
    sql = f"""
        BULK INSERT stg.TransactionsImport
        (LocationId, CustomerId, [Timestamp], [Type], GameName, GameId, MachineId, ProductPos, ProductName, ProductValue)
        FROM '{container_path}'
        WITH (
            DATAFILETYPE = 'char',
            FIELDTERMINATOR = '{DELIM}',
            ROWTERMINATOR = '0x0d0a',
            TABLOCK,
            KEEPNULLS,
            MAXERRORS = 0
        );
    """
    log(f"  Method=bulk | rows={len(tx):,} | file={csv_path}")
    log(f"    container path: {container_path}")
    cur = conn.cursor()
    try:
        cur.execute(sql)
        conn.commit()
    except pyodbc.Error as ex:
        raise RuntimeError(
            "BULK INSERT failed. Run: docker compose up -d --force-recreate "
            "(requires bind mount ./data/import:/var/opt/mssql/import)."
        ) from ex

    finalize_import(conn)
    total_sec = time.perf_counter() - t0
    return {"method": "bulk", "rows": len(tx), "seconds": total_sec, "rows_per_sec": len(tx) / total_sec if total_sec else 0}


def run_pipeline(conn: pyodbc.Connection) -> None:
    log("Running EXEC etl.usp_RunFullPipeline ...")
    t0 = time.perf_counter()
    cur = conn.cursor()
    cur.execute("EXEC etl.usp_RunFullPipeline;")
    while True:
        if cur.description:
            cur.fetchall()
        if not cur.nextset():
            break
    conn.commit()
    log(f"  Pipeline finished in {time.perf_counter() - t0:.1f}s.")


def print_summary(stats: dict, tx_count: int) -> None:
    log("--- Benchmark summary ---")
    log(f"  method:      {stats['method']}")
    log(f"  rows loaded: {stats['rows']:,}")
    log(f"  duration:    {stats['seconds']:.2f}s")
    log(f"  throughput:  {stats['rows_per_sec']:,.0f} rows/s")
    if tx_count != stats["rows"]:
        log(f"  WARNING: stg count {tx_count:,} != expected {stats['rows']:,}")
    est_full = 2_140_715 / stats["rows_per_sec"] if stats["rows_per_sec"] > 0 else float("inf")
    log(f"  est. full 2.14M: {est_full / 60:.1f} min at this throughput")


def main() -> int:
    args = parse_args()
    skip_pipeline = resolve_skip_pipeline(args)

    log(f"ODBC driver: {pick_driver()}")
    log(f"method={args.method} batch_size={args.batch_size:,} limit_rows={args.limit_rows} skip_pipeline={skip_pipeline}")

    ping = connect(args)
    try:
        cur = ping.cursor()
        cur.execute("SELECT GETDATE()")
        log(f"  SQL OK: {cur.fetchone()[0]}")
    finally:
        ping.close()

    log("Reading parquet...")
    loc = pd.read_parquet(args.locations)
    tx = pd.read_parquet(args.transactions, columns=TX_COLUMNS)
    tx["Timestamp"] = pd.to_datetime(tx["Timestamp"])
    if args.limit_rows is not None:
        tx = tx.iloc[: args.limit_rows].copy()
    log(f"  Locations={len(loc):,} | Transactions to load={len(tx):,}")

    conn = connect(args)
    stats: dict
    try:
        ensure_import_table(conn)
        truncate_stg(conn)
        load_locations(conn, loc)

        log("Loading stg.Transactions...")
        if args.method == "pyodbc":
            stats = load_transactions_pyodbc(conn, tx, args.batch_size)
        elif args.method == "bcp":
            stats = load_transactions_bcp(args, conn, tx)
        else:
            stats = load_transactions_bulk(args, conn, tx)

        tx_cnt = scalar(conn, "SELECT COUNT(*) FROM stg.Transactions")
        log(f"  Verified stg.Transactions={tx_cnt:,}")
        print_summary(stats, tx_cnt)
        if tx_cnt != len(tx):
            raise RuntimeError(f"Count mismatch: expected {len(tx):,}, got {tx_cnt:,}")
    finally:
        if conn is not None:
            conn.close()

    if not skip_pipeline:
        pc = connect(args)
        try:
            run_pipeline(pc)
        finally:
            pc.close()
        log("Pipeline complete.")
    else:
        log("Skipped etl.usp_RunFullPipeline (--skip-pipeline / benchmark mode).")

    log("Done.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        log(f"ERROR: {exc}")
        raise
