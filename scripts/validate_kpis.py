#!/usr/bin/env python3
"""Sanity-check KPI logic against parquet (mirrors SQL business rules)."""

from __future__ import annotations

from datetime import timedelta
from pathlib import Path

import pandas as pd

TX_PATH = Path(r"C:\Users\ca_jo\Downloads\Transactions (1).parquet")
LOC_PATH = Path(r"C:\Users\ca_jo\Downloads\Locations (1).parquet")

UPSERT_BASE = {
    "Card $20": ("Offer $25", 5),
    "Card $40": ("Offer $50", 10),
    "Card $70": ("Offer $90", 20),
    "Card $90": ("Offer $130", 40),
}


def main() -> None:
    tx = pd.read_parquet(TX_PATH)
    sales = tx[tx.Type == "SALE"].copy()
    sales["Date"] = sales.Timestamp.dt.date

    sales = sales.sort_values(["LocationId", "CustomerId", "Timestamp"])
    sales["SaleRank"] = sales.groupby(["LocationId", "CustomerId"]).cumcount() + 1
    sales["ChargeType"] = sales.SaleRank.map(lambda r: "INITIAL" if r == 1 else "RECHARGE")

    lid = int(sales.LocationId.iloc[0])
    sub = sales[sales.LocationId == lid]
    initial = sub[sub.ChargeType == "INITIAL"]["ProductValue"].sum()
    recharge = sub[sub.ChargeType == "RECHARGE"]["ProductValue"].sum()
    print(f"Location {lid}: Initial spend={initial:,.0f} Recharge spend={recharge:,.0f}")

    eligible = sales[sales.ProductName.isin(list(UPSERT_BASE) + [v[0] for v in UPSERT_BASE.values()])]
    offers = set(v[0] for v in UPSERT_BASE.values())
    conv = (eligible.ProductName.isin(offers)).sum() / len(eligible)
    print(f"Upsell conversion (eligible txs): {conv:.2%}")

    visits = tx.groupby(["LocationId", "CustomerId"])["Timestamp"].apply(
        lambda s: sorted(set(s.dt.date))
    )

    def has_consecutive(dates):
        if len(dates) < 2:
            return False
        st = set(dates)
        return any((d + timedelta(days=1)) in st for d in dates)

    rate = visits.groupby(level=0).apply(lambda s: s.apply(has_consecutive).mean())
    print("Returning customer rate by location:")
    print(rate.to_string())


if __name__ == "__main__":
    main()
