# Deploy Arcade Analytics SQL objects
param(
    [string]$Server = "localhost",
    [string]$SqlUser = "",
    [string]$SqlPassword = "",
    [string]$Database = "ArcadeAnalytics",
    [switch]$UseTrustedConnection = $true,
    [int]$WaitSeconds = 120
)
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$SqlRoot = Join-Path $Root "sql"
$UseSqlAuth = -not [string]::IsNullOrEmpty($SqlUser)
if ($UseSqlAuth) { $UseTrustedConnection = $false }
function Invoke-SqlQuery {
    param([string]$Query, [string]$Db = "master")
    if ($UseTrustedConnection) { sqlcmd -S $Server -E -C -d $Db -Q $Query -W -b -t 30 }
    else { sqlcmd -S $Server -U $SqlUser -P $SqlPassword -C -d $Db -Q $Query -W -b -t 30 }
    if ($LASTEXITCODE -ne 0) { throw "sqlcmd query failed" }
}
function Wait-SqlServer {
    param([int]$TimeoutSec = 120)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    Write-Host "Waiting for SQL Server on $Server..."
    while ((Get-Date) -lt $deadline) {
        try { Invoke-SqlQuery -Query "SELECT 1"; Write-Host "SQL Server is ready."; return }
        catch { Start-Sleep -Seconds 3 }
    }
    throw "SQL Server not ready after ${TimeoutSec}s"
}
function Invoke-SqlFile {
    param([string]$Path, [string]$Db = $Database)
    Write-Host "Running $Path ..."
    if ($UseTrustedConnection) { sqlcmd -S $Server -E -C -d $Db -b -i $Path }
    else { sqlcmd -S $Server -U $SqlUser -P $SqlPassword -C -d $Db -b -i $Path }
    if ($LASTEXITCODE -ne 0) { throw "sqlcmd failed: $Path" }
}
Wait-SqlServer -TimeoutSec $WaitSeconds
Invoke-SqlFile (Join-Path $SqlRoot "00_CreateDatabase.sql") -Db "master"
$files = @("01_CreateSchemas.sql","02_stg_Tables.sql","03_dw_Dimensions.sql","04_dw_Facts.sql","05_rpt_Tables.sql","06_dw_Indexes.sql","07_rpt_Indexes.sql","08_dw_Seed_DimUpsellPair.sql","etl\usp_Build_dw_DimDate.sql","etl\usp_Build_dw_Dimensions.sql","etl\usp_Build_dw_FactSale.sql","etl\usp_Build_dw_FactPlay.sql","etl\usp_Build_dw_FactCustomerLocationDaily.sql","etl\usp_Build_rpt_LocationDailyMetrics.sql","etl\usp_Build_rpt_LocationPeriodKpi.sql","etl\usp_Build_rpt_UpsellDaily.sql","etl\usp_Refresh_rpt_ReportingLayer.sql","etl\usp_RunFullPipeline.sql","etl\usp_Load_stg_FromBulk.sql")
foreach ($f in $files) { Invoke-SqlFile (Join-Path $SqlRoot $f) }
Write-Host "Deploy complete."
