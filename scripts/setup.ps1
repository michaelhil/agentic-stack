<#
.SYNOPSIS
    Initial setup script for Agentic Stack on Windows

.DESCRIPTION
    This script performs first-time setup:
    - Validates prerequisites (Docker, etc.)
    - Creates .env from .env.example if needed
    - Generates secure passwords
    - Creates required directories
    - Initializes service configurations

.EXAMPLE
    .\scripts\setup.ps1
    .\scripts\setup.ps1 -GeneratePasswords

.NOTES
    Run this script once before starting the stack for the first time.
#>

param(
    [switch]$GeneratePasswords,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$baseDir = Split-Path -Parent (Split-Path -Parent $PSCommandPath)

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Agentic Stack - Setup" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# -----------------------------------------------------------------------------
# Check Prerequisites
# -----------------------------------------------------------------------------
Write-Host "Checking prerequisites..." -ForegroundColor Yellow

# Check Docker
try {
    $dockerVersion = docker --version
    Write-Host "  [OK] Docker: $dockerVersion" -ForegroundColor Green
} catch {
    Write-Host "  [ERROR] Docker not found. Please install Docker Desktop." -ForegroundColor Red
    Write-Host "          https://www.docker.com/products/docker-desktop/" -ForegroundColor Gray
    exit 1
}

# Check Docker Compose
try {
    $composeVersion = docker compose version
    Write-Host "  [OK] Docker Compose: $composeVersion" -ForegroundColor Green
} catch {
    Write-Host "  [ERROR] Docker Compose not found." -ForegroundColor Red
    exit 1
}

# Check if Docker is running
try {
    docker info | Out-Null
    Write-Host "  [OK] Docker daemon is running" -ForegroundColor Green
} catch {
    Write-Host "  [ERROR] Docker daemon is not running. Please start Docker Desktop." -ForegroundColor Red
    exit 1
}

Write-Host ""

# -----------------------------------------------------------------------------
# Create .env file
# -----------------------------------------------------------------------------
$envFile = Join-Path $baseDir ".env"
$envExample = Join-Path $baseDir ".env.example"

if ((Test-Path $envFile) -and -not $Force) {
    Write-Host "Environment file .env already exists." -ForegroundColor Yellow
    Write-Host "  Use -Force to overwrite." -ForegroundColor Gray
} else {
    Write-Host "Creating .env file..." -ForegroundColor Yellow
    Copy-Item $envExample $envFile

    if ($GeneratePasswords) {
        Write-Host "  Generating secure passwords..." -ForegroundColor Gray

        # Generate random passwords
        function New-RandomPassword {
            param([int]$Length = 24)
            $chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^&*'
            -join ((1..$Length) | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
        }

        $content = Get-Content $envFile -Raw
        $content = $content -replace 'N8N_BASIC_AUTH_PASSWORD=changeme', "N8N_BASIC_AUTH_PASSWORD=$(New-RandomPassword 16)"
        $content = $content -replace 'NEO4J_PASSWORD=changeme', "NEO4J_PASSWORD=$(New-RandomPassword 16)"
        $content = $content -replace 'REDIS_PASSWORD=changeme', "REDIS_PASSWORD=$(New-RandomPassword 16)"
        $content = $content -replace 'MQTT_PASSWORD=changeme', "MQTT_PASSWORD=$(New-RandomPassword 16)"
        $content = $content -replace 'MINIO_ROOT_PASSWORD=changeme123', "MINIO_ROOT_PASSWORD=$(New-RandomPassword 20)"

        Set-Content $envFile $content
        Write-Host "  [OK] Secure passwords generated" -ForegroundColor Green
    }

    Write-Host "  [OK] Created .env file" -ForegroundColor Green
}

Write-Host ""

# -----------------------------------------------------------------------------
# Create Data Directories
# -----------------------------------------------------------------------------
Write-Host "Creating data directories..." -ForegroundColor Yellow

$dataDirs = @(
    "data/n8n",
    "data/neo4j/data",
    "data/neo4j/logs",
    "data/neo4j/plugins",
    "data/qdrant",
    "data/redis",
    "data/mosquitto/data",
    "data/mosquitto/log",
    "data/minio",
    "logs/traefik"
)

foreach ($dir in $dataDirs) {
    $fullPath = Join-Path $baseDir $dir
    if (-not (Test-Path $fullPath)) {
        New-Item -ItemType Directory -Path $fullPath -Force | Out-Null
        Write-Host "  [OK] Created $dir" -ForegroundColor Green
    } else {
        Write-Host "  [--] $dir exists" -ForegroundColor Gray
    }
}

Write-Host ""

# -----------------------------------------------------------------------------
# Generate Mosquitto Password File
# -----------------------------------------------------------------------------
Write-Host "Setting up Mosquitto authentication..." -ForegroundColor Yellow

$mqttPasswordFile = Join-Path $baseDir "config/mosquitto/password.txt"

# Load password from .env
$envContent = Get-Content $envFile
$mqttUser = ($envContent | Select-String "MQTT_USER=(.*)").Matches.Groups[1].Value
$mqttPass = ($envContent | Select-String "MQTT_PASSWORD=(.*)").Matches.Groups[1].Value

if ([string]::IsNullOrEmpty($mqttUser)) { $mqttUser = "admin" }
if ([string]::IsNullOrEmpty($mqttPass)) { $mqttPass = "changeme" }

# Create a temporary container to generate the password hash
Write-Host "  Generating password hash..." -ForegroundColor Gray
try {
    # Remove old password file
    if (Test-Path $mqttPasswordFile) {
        Remove-Item $mqttPasswordFile -Force
    }

    # Create empty file first
    "" | Out-File -FilePath $mqttPasswordFile -Encoding ascii -NoNewline

    # Use mosquitto container to generate password
    docker run --rm -v "${baseDir}/config/mosquitto:/mosquitto/config" eclipse-mosquitto:2 mosquitto_passwd -b /mosquitto/config/password.txt $mqttUser $mqttPass 2>&1 | Out-Null

    Write-Host "  [OK] Mosquitto password configured" -ForegroundColor Green
} catch {
    Write-Host "  [WARN] Could not generate Mosquitto password. Will retry on first start." -ForegroundColor Yellow
}

Write-Host ""

# -----------------------------------------------------------------------------
# Pull Docker Images
# -----------------------------------------------------------------------------
Write-Host "Pulling Docker images (this may take a while)..." -ForegroundColor Yellow

Set-Location $baseDir
docker compose pull

Write-Host ""
Write-Host "  [OK] All images pulled" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Setup Complete!" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Review and customize .env file" -ForegroundColor White
Write-Host "  2. Start the stack:  .\scripts\start.ps1" -ForegroundColor White
Write-Host "  3. Check status:     .\scripts\status.ps1" -ForegroundColor White
Write-Host ""
Write-Host "Service URLs (after starting):" -ForegroundColor Yellow
Write-Host "  n8n:          http://localhost:5678" -ForegroundColor White
Write-Host "  Neo4j:        http://localhost:7474" -ForegroundColor White
Write-Host "  Qdrant:       http://localhost:6333" -ForegroundColor White
Write-Host "  MinIO:        http://localhost:9002" -ForegroundColor White
Write-Host "  Traefik:      http://localhost:8081" -ForegroundColor White
Write-Host "  MQTT:         localhost:1883" -ForegroundColor White
Write-Host "  LLM Server:   http://localhost:8080 (native)" -ForegroundColor White
Write-Host ""
