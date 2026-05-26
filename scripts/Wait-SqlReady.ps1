# Waits until SQL Server in Docker accepts logins (avoids PBI pre-login handshake errors).
param(
    [string]$Server = "127.0.0.1,1433",
    [string]$User = "sa",
    [string]$Password = "ArcadeAnalytics!2026",
    [int]$TimeoutSeconds = 120
)

$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
while ((Get-Date) -lt $deadline) {
    $status = docker compose -f (Join-Path $PSScriptRoot "..\docker-compose.yml") ps --format json 2>$null | ConvertFrom-Json
    if ($status.Health -eq "healthy") {
        sqlcmd -S $Server -U $User -P $Password -C -Q "SELECT 1" -b 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "SQL ready on $Server"
            exit 0
        }
    }
    Write-Host "Waiting for SQL..."
    Start-Sleep -Seconds 3
}
Write-Error "SQL not ready after $TimeoutSeconds seconds. Run: docker compose up -d"
exit 1
