# Arcade Analytics — BI Project

Enterprise star-schema solution for arcade SALE/PLAY analytics (SQL Server + Power BI).

## Repository layout

```
BiData/
  docs/BUSINESS_RULES.md      # Grain & KPI definitions
  sql/                        # DDL + indexes
  sql/etl/                    # Stored procedures
  scripts/                    # Deploy, load, validate
  powerbi/                    # PBIP semantic model + report shell
  docker-compose.yml          # Optional SQL Server 2022
```

## Quick start

### 1. SQL Server

**Docker:**

```powershell
docker compose up -d
# SA password: ArcadeAnalytics!2026
```

**Deploy objects:**

```powershell
.\scripts\Deploy-Sql.ps1 -Server localhost
```

For Docker SA auth, deploy with sqlcmd `-U sa -P "ArcadeAnalytics!2026"` (adjust `Deploy-Sql.ps1` if needed).

### 2. Load sample data

```powershell
pip install pandas pyarrow pyodbc sqlalchemy
python scripts\load_parquet.py --server localhost --locations "C:\Users\ca_jo\Downloads\Locations (1).parquet" --transactions "C:\Users\ca_jo\Downloads\Transactions (1).parquet"
```

### 3. Power BI

Open `powerbi/ArcadeAnalytics.pbip`, set SQL connection, refresh, build visuals per `powerbi/README.md`.

## Pipeline

```
stg → dw (dims + FactSale + FactPlay + FactCustomerLocationDaily)
    → rpt (FactLocationPeriodKpi D/W/M, FactUpsellDaily, islands A/B)
```

Orchestrator: `EXEC etl.usp_RunFullPipeline;`

## Validation

```powershell
python scripts\validate_kpis.py
```

Compare returning rate (~25%) and upsell conversion (~50%) with `rpt` tables.

## Performance notes

- Columnstore indexes on `dw.FactSale` / `dw.FactPlay`
- KPIs pre-aggregated at D/W/M in SQL
- Distinct customer metrics computed at period grain (not summed from daily uniques)
- See architecture plan for Synapse/Fabric distribution guidance

## Compliance

| Requirement | Implementation |
|-------------|----------------|
| T-SQL stored procedures | `sql/etl/usp_*.sql` |
| Populate report tables | `rpt.*` built by ETL |
| Power BI import only | PBIP → `rpt` schema |
| No Power Query transforms | Raw SQL partitions |
| Star schema | `stg` / `dw` / `rpt` |
| Report 2 independent filters | Disconnected islands A/B |
