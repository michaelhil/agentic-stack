<#
.SYNOPSIS
    Stop the Agentic Stack services

.DESCRIPTION
    Stops all Docker Compose services and optionally the native LLM server.

.PARAMETER WithLLM
    Also stop the native llama.cpp server

.PARAMETER RemoveVolumes
    Remove Docker volumes (WARNING: deletes data)

.EXAMPLE
    .\scripts\stop.ps1
    .\scripts\stop.ps1 -WithLLM
#>

param(
    [switch]$WithLLM,
    [switch]$RemoveVolumes
)

$ErrorActionPreference = "Stop"
$baseDir = Split-Path -Parent (Split-Path -Parent $PSCommandPath)

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Agentic Stack - Stopping Services" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Stop LLM server if requested
if ($WithLLM) {
    Write-Host "Stopping LLM server..." -ForegroundColor Yellow
    $llmProcesses = Get-Process -Name "llama-server", "llama-cli" -ErrorAction SilentlyContinue

    if ($llmProcesses) {
        foreach ($proc in $llmProcesses) {
            Write-Host "  Stopping $($proc.ProcessName) (PID: $($proc.Id))..." -ForegroundColor Gray
            Stop-Process -Id $proc.Id -Force
        }
        Write-Host "[OK] LLM server stopped" -ForegroundColor Green
    } else {
        Write-Host "[--] LLM server was not running" -ForegroundColor Gray
    }
    Write-Host ""
}

# Stop Docker services
Write-Host "Stopping Docker services..." -ForegroundColor Yellow
Set-Location $baseDir

if ($RemoveVolumes) {
    Write-Host "[WARN] Removing volumes will delete all data!" -ForegroundColor Red
    $confirm = Read-Host "Are you sure? (yes/no)"
    if ($confirm -eq "yes") {
        docker compose down -v
    } else {
        Write-Host "Cancelled. Stopping without removing volumes." -ForegroundColor Yellow
        docker compose down
    }
} else {
    docker compose down
}

if ($LASTEXITCODE -ne 0) {
    Write-Host "[WARN] Some services may not have stopped cleanly" -ForegroundColor Yellow
} else {
    Write-Host "[OK] Docker services stopped" -ForegroundColor Green
}

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Stack Stopped" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""
