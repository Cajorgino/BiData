# Starts SQL, exports rpt tables to parquet, opens Power BI (no ODBC credential prompt).
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path $PSScriptRoot -Parent

Set-Location $RepoRoot
docker compose up -d
& (Join-Path $PSScriptRoot "Wait-SqlReady.ps1")
python (Join-Path $PSScriptRoot "export_pbi_data.py")

$pbip = Join-Path $RepoRoot "powerbi\ArcadeAnalytics.pbip"
Start-Process $pbip

Write-Host ""
Write-Host "Pronto. No Power BI Desktop: Inicio -> Atualizar (sem pedir login SQL)."
