# Power BI — Arcade Analytics

## Model design

| Report | Tables | Relationships |
|--------|--------|-----------------|
| Report 1 | `FactLocationPeriodKpi`, `DimLocation` | Single island |
| Report 2A | `FactUpsellDaily_A`, `DimLocation_A`, `DimDate_A` | Disconnected island A |
| Report 2B | `FactUpsellDaily_B`, `DimLocation_B`, `DimDate_B` | Disconnected island B |

**No relationships** between A and B tables.

## Setup (automático — recomendado)

1. Na raiz do repo:
   ```powershell
   .\scripts\Setup-PbiConnection.ps1
   ```
   Isso sobe o Docker SQL, exporta as 8 tabelas `rpt` para parquet e abre o `.pbip`.
2. No Power BI Desktop: **Início → Atualizar** — **sem pedir credenciais SQL** (fonte = ficheiros locais).

Para atualizar dados depois de novo ETL:
```powershell
docker compose up -d
.\scripts\Wait-SqlReady.ps1
python scripts\export_pbi_data.py
```
Depois **Atualizar** no Power BI.

Ficheiros em `powerbi/data/rpt/*.parquet` (caminho em `expressions.tmdl` → `PbiDataPath`).

## Setup manual (SQL direto — não usado no modelo atual)

O conector ODBC do Power BI **não aceita** `Uid`/`Pwd` na connection string; credenciais teriam de ser introduzidas manualmente uma vez na UI.

### Erro: pre-login handshake / conexão cancelada pelo host remoto

This usually means SQL was **still starting** or the container **restarted** while Power BI connected.

1. `docker compose ps` — status must be **healthy**; if `Up` is only 1–2 minutes, wait or run `Wait-SqlReady.ps1`.
2. Close Power BI, run `docker compose up -d`, wait for **healthy**, then reopen and refresh.
3. Do not refresh while `docker logs arcade-sql` shows database recovery in progress.
4. Requires **ODBC Driver 17 for SQL Server** (not only Driver 18).

## Report 1 visuals

- Slicer: `FactLocationPeriodKpi[PeriodGrain]` (D / W / M)
- Slicer: `DimLocation[LocationName]` (multi-select)
- Slicer: `FactLocationPeriodKpi[PeriodStartDate]` (range)
- Table: `DimLocation[LocationName]`, `FactLocationPeriodKpi[PeriodStartDate]`, measures from `_Measures_Report1`

## Report 2 visuals

**Left table (A):** only fields from `DimLocation_A`, `DimDate_A`, `_Measures_Report2_A`

**Right table (B):** only fields from `DimLocation_B`, `DimDate_B`, `_Measures_Report2_B`

Row axis: `LocationName` — one row per location.

## Import mode

All tables use **Import** from `rpt` schema. No Power Query transformations beyond SQL connection.
