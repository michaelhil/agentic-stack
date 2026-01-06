<#
.SYNOPSIS
    Start the Agentic Stack services

.DESCRIPTION
    Starts all Docker Compose services and optionally the native LLM server.

.PARAMETER WithLLM
    Also start the native llama.cpp server

.PARAMETER LLMModel
    Model to use for LLM server (default: Llama-3.3-70B-Instruct-Q4_K_M)

.PARAMETER Detached
    Run in detached mode (default: true)

.EXAMPLE
    .\scripts\start.ps1
    .\scripts\start.ps1 -WithLLM
    .\scripts\start.ps1 -WithLLM -LLMModel "Mistral-Small-24B-Instruct-2501-Q6_K"
#>

param(
    [switch]$WithLLM,
    [string]$LLMModel = "Llama-3.3-70B-Instruct-Q4_K_M",
    [switch]$Attached
)

$ErrorActionPreference = "Stop"
$baseDir = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$llmServerDir = "C:\Users\mhild\Desktop\dev\llm-server"

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Agentic Stack - Starting Services" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Check if .env exists
$envFile = Join-Path $baseDir ".env"
if (-not (Test-Path $envFile)) {
    Write-Host "[ERROR] .env file not found. Run setup.ps1 first." -ForegroundColor Red
    exit 1
}

# Start Docker services
Write-Host "Starting Docker services..." -ForegroundColor Yellow
Set-Location $baseDir

if ($Attached) {
    docker compose up
} else {
    docker compose up -d
}

if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] Failed to start Docker services" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "[OK] Docker services started" -ForegroundColor Green

# Optionally start LLM server
if ($WithLLM) {
    Write-Host ""
    Write-Host "Starting LLM server..." -ForegroundColor Yellow

    if (-not (Test-Path $llmServerDir)) {
        Write-Host "[ERROR] LLM server directory not found: $llmServerDir" -ForegroundColor Red
        exit 1
    }

    # Check if already running
    $llmProcess = Get-Process -Name "llama-server" -ErrorAction SilentlyContinue
    if ($llmProcess) {
        Write-Host "[WARN] LLM server is already running (PID: $($llmProcess.Id))" -ForegroundColor Yellow
    } else {
        # Start in new window
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "& '$llmServerDir\start-server.ps1' -Model '$LLMModel'"
        Write-Host "[OK] LLM server starting in new window" -ForegroundColor Green
    }
}

# Wait for services to be healthy
Write-Host ""
Write-Host "Waiting for services to become healthy..." -ForegroundColor Yellow

$maxWait = 60
$waited = 0
$services = @("agentic-neo4j", "agentic-qdrant", "agentic-redis", "agentic-n8n")

foreach ($service in $services) {
    Write-Host "  Checking $service..." -ForegroundColor Gray -NoNewline

    $healthy = $false
    $waited = 0

    while (-not $healthy -and $waited -lt $maxWait) {
        $status = docker inspect --format='{{.State.Health.Status}}' $service 2>$null
        if ($status -eq "healthy" -or $status -eq $null) {
            # No health check or healthy
            $running = docker inspect --format='{{.State.Running}}' $service 2>$null
            if ($running -eq "true") {
                $healthy = $true
            }
        }

        if (-not $healthy) {
            Start-Sleep -Seconds 2
            $waited += 2
            Write-Host "." -NoNewline
        }
    }

    if ($healthy) {
        Write-Host " OK" -ForegroundColor Green
    } else {
        Write-Host " TIMEOUT" -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Stack Started Successfully" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Service URLs:" -ForegroundColor Yellow
Write-Host "  n8n:          http://localhost:5678" -ForegroundColor White
Write-Host "  Neo4j:        http://localhost:7474" -ForegroundColor White
Write-Host "  Qdrant:       http://localhost:6333/dashboard" -ForegroundColor White
Write-Host "  MinIO:        http://localhost:9002" -ForegroundColor White
Write-Host "  Traefik:      http://localhost:8081" -ForegroundColor White
Write-Host "  MQTT:         localhost:1883" -ForegroundColor White
if ($WithLLM) {
    Write-Host "  LLM Server:   http://localhost:8080" -ForegroundColor White
}
Write-Host ""
Write-Host "Run '.\scripts\status.ps1' to check service health" -ForegroundColor Gray
Write-Host ""
