<#
.SYNOPSIS
    Check status of Agentic Stack services

.DESCRIPTION
    Displays the status of all Docker services and the native LLM server,
    including health checks and resource usage.

.PARAMETER Detailed
    Show detailed information including logs preview

.EXAMPLE
    .\scripts\status.ps1
    .\scripts\status.ps1 -Detailed
#>

param(
    [switch]$Detailed
)

$baseDir = Split-Path -Parent (Split-Path -Parent $PSCommandPath)

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Agentic Stack - Status" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# -----------------------------------------------------------------------------
# Docker Services Status
# -----------------------------------------------------------------------------
Write-Host "Docker Services:" -ForegroundColor Yellow
Write-Host "---------------" -ForegroundColor Yellow

Set-Location $baseDir
$composeStatus = docker compose ps --format json 2>$null | ConvertFrom-Json

if ($composeStatus) {
    foreach ($service in $composeStatus) {
        $name = $service.Name
        $state = $service.State
        $health = $service.Health
        $ports = $service.Publishers | ForEach-Object { "$($_.PublishedPort)" } | Select-Object -Unique

        $statusColor = switch ($state) {
            "running" { "Green" }
            "exited" { "Red" }
            default { "Yellow" }
        }

        $healthStr = if ($health) { "($health)" } else { "" }
        $portsStr = if ($ports) { "[$($ports -join ', ')]" } else { "" }

        Write-Host "  $name" -NoNewline
        Write-Host " $state " -ForegroundColor $statusColor -NoNewline
        Write-Host "$healthStr $portsStr" -ForegroundColor Gray
    }
} else {
    Write-Host "  No services running or Docker not available" -ForegroundColor Red
}

Write-Host ""

# -----------------------------------------------------------------------------
# LLM Server Status
# -----------------------------------------------------------------------------
Write-Host "LLM Server (Native):" -ForegroundColor Yellow
Write-Host "--------------------" -ForegroundColor Yellow

$llmProcess = Get-Process -Name "llama-server" -ErrorAction SilentlyContinue

if ($llmProcess) {
    Write-Host "  Status: " -NoNewline
    Write-Host "Running" -ForegroundColor Green -NoNewline
    Write-Host " (PID: $($llmProcess.Id))" -ForegroundColor Gray

    # Try to get health status
    try {
        $health = Invoke-RestMethod -Uri "http://localhost:8080/health" -TimeoutSec 2 -ErrorAction Stop
        Write-Host "  Health: " -NoNewline
        Write-Host "OK" -ForegroundColor Green

        # Get model info if available
        try {
            $models = Invoke-RestMethod -Uri "http://localhost:8080/v1/models" -TimeoutSec 2 -ErrorAction Stop
            if ($models.data) {
                Write-Host "  Model: $($models.data[0].id)" -ForegroundColor Gray
            }
        } catch {}

    } catch {
        Write-Host "  Health: " -NoNewline
        Write-Host "Not responding" -ForegroundColor Yellow
    }

    # Memory usage
    $mem = [math]::Round($llmProcess.WorkingSet64 / 1GB, 2)
    Write-Host "  Memory: ${mem} GB" -ForegroundColor Gray

} else {
    Write-Host "  Status: " -NoNewline
    Write-Host "Not running" -ForegroundColor Gray
    Write-Host "  Start with: ..\llm-server\server.bat <model-name>" -ForegroundColor Gray
}

Write-Host ""

# -----------------------------------------------------------------------------
# Service Endpoints
# -----------------------------------------------------------------------------
Write-Host "Service Endpoints:" -ForegroundColor Yellow
Write-Host "------------------" -ForegroundColor Yellow

$endpoints = @(
    @{ Name = "n8n"; URL = "http://localhost:5678"; Check = "http://localhost:5678/healthz" }
    @{ Name = "Neo4j Browser"; URL = "http://localhost:7474"; Check = "http://localhost:7474" }
    @{ Name = "Qdrant"; URL = "http://localhost:6333/dashboard"; Check = "http://localhost:6333/readyz" }
    @{ Name = "MinIO Console"; URL = "http://localhost:9002"; Check = "http://localhost:9000/minio/health/live" }
    @{ Name = "Traefik Dashboard"; URL = "http://localhost:8081"; Check = "http://localhost:8081/api/overview" }
    @{ Name = "LLM API"; URL = "http://localhost:8080"; Check = "http://localhost:8080/health" }
)

foreach ($ep in $endpoints) {
    Write-Host "  $($ep.Name): " -NoNewline

    try {
        $response = Invoke-WebRequest -Uri $ep.Check -TimeoutSec 2 -UseBasicParsing -ErrorAction Stop
        Write-Host $ep.URL -ForegroundColor Green
    } catch {
        Write-Host $ep.URL -ForegroundColor Red -NoNewline
        Write-Host " (unavailable)" -ForegroundColor Gray
    }
}

Write-Host ""
Write-Host "  MQTT: localhost:1883 (use MQTT client to test)" -ForegroundColor Gray
Write-Host "  Redis: localhost:6379 (use redis-cli to test)" -ForegroundColor Gray

Write-Host ""

# -----------------------------------------------------------------------------
# Resource Usage
# -----------------------------------------------------------------------------
if ($Detailed) {
    Write-Host "Resource Usage:" -ForegroundColor Yellow
    Write-Host "---------------" -ForegroundColor Yellow
    docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}"
    Write-Host ""
}

# -----------------------------------------------------------------------------
# Recent Logs (if detailed)
# -----------------------------------------------------------------------------
if ($Detailed) {
    Write-Host "Recent Logs (last 5 lines per service):" -ForegroundColor Yellow
    Write-Host "----------------------------------------" -ForegroundColor Yellow

    $services = @("agentic-n8n", "agentic-neo4j", "agentic-qdrant", "agentic-redis", "agentic-mosquitto")

    foreach ($service in $services) {
        Write-Host ""
        Write-Host "  [$service]" -ForegroundColor Cyan
        docker logs $service --tail 5 2>&1 | ForEach-Object { Write-Host "    $_" -ForegroundColor Gray }
    }
    Write-Host ""
}
