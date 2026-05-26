#!/usr/bin/env python3
"""Export rpt tables to parquet for Power BI (refresh without SQL credentials in Desktop)."""

from __future__ import annotations

import re
from pathlib import Path

import pandas as pd
import pyodbc

REPO = Path(__file__).resolve().parent.parent
OUT_DIR = REPO / "powerbi" / "data" / "rpt"
EXPR_FILE = REPO / "powerbi" / "ArcadeAnalytics.SemanticModel" / "definition" / "expressions.tmdl"

TABLES = [
    "DimLocation",
    "FactLocationPeriodKpi",
    "FactUpsellDaily_A",
    "DimLocation_A",
    "DimDate_A",
    "FactUpsellDaily_B",
    "DimLocation_B",
    "DimDate_B",
]

CONN_STR = (
    "DRIVER={ODBC Driver 17 for SQL Server};"
    "SERVER=127.0.0.1,1433;DATABASE=ArcadeAnalytics;"
    "UID=sa;PWD=ArcadeAnalytics!2026;"
    "Encrypt=yes;TrustServerCertificate=yes;"
)


def sync_pbi_data_path(path: Path) -> None:
    text = EXPR_FILE.read_text(encoding="utf-8")
    escaped = str(path).replace("\\", "\\\\")
    updated, count = re.subn(
        r'expression PbiDataPath = ".*?"',
        f'expression PbiDataPath = "{escaped}"',
        text,
        count=1,
    )
    if count != 1:
        raise RuntimeError(f"Could not update PbiDataPath in {EXPR_FILE}")
    EXPR_FILE.write_text(updated, encoding="utf-8")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    conn = pyodbc.connect(CONN_STR)
    try:
        for table in TABLES:
            df = pd.read_sql(f"SELECT * FROM rpt.{table}", conn)
            out = OUT_DIR / f"{table}.parquet"
            df.to_parquet(out, index=False)
            print(f"{table}: {len(df):,} rows -> {out.name}")
    finally:
        conn.close()

    sync_pbi_data_path(OUT_DIR)
    print(f"PbiDataPath updated in expressions.tmdl")


if __name__ == "__main__":
    main()
