#!/usr/bin/env bash
# =============================================================================
# Agentic Stack - Start Script (Linux/Mac)
# =============================================================================
# Start all Docker Compose services
# Usage: ./scripts/start.sh [--attached]
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"

ATTACHED=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --attached|-a) ATTACHED=true; shift ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

echo ""
echo "============================================"
echo "  Agentic Stack - Starting Services"
echo "============================================"
echo ""

# Check if .env exists
if [[ ! -f "$BASE_DIR/.env" ]]; then
    echo "[ERROR] .env file not found. Run setup.sh first."
    exit 1
fi

# Start Docker services
echo "Starting Docker services..."
cd "$BASE_DIR"

if [[ "$ATTACHED" == "true" ]]; then
    docker compose up
else
    docker compose up -d
fi

echo ""
echo "[OK] Docker services started"

# Wait for services to be healthy
echo ""
echo "Waiting for services to become healthy..."

SERVICES=("agentic-neo4j" "agentic-qdrant" "agentic-redis" "agentic-n8n")
MAX_WAIT=60

for service in "${SERVICES[@]}"; do
    echo -n "  Checking $service..."
    waited=0

    while [[ $waited -lt $MAX_WAIT ]]; do
        status=$(docker inspect --format='{{.State.Health.Status}}' "$service" 2>/dev/null || echo "")
        running=$(docker inspect --format='{{.State.Running}}' "$service" 2>/dev/null || echo "false")

        if [[ "$status" == "healthy" || ("$status" == "" && "$running" == "true") ]]; then
            echo " OK"
            break
        fi

        sleep 2
        waited=$((waited + 2))
        echo -n "."
    done

    if [[ $waited -ge $MAX_WAIT ]]; then
        echo " TIMEOUT"
    fi
done

echo ""
echo "============================================"
echo "  Stack Started Successfully"
echo "============================================"
echo ""
echo "Service URLs:"
echo "  n8n:          http://localhost:5678"
echo "  Neo4j:        http://localhost:7474"
echo "  Qdrant:       http://localhost:6333/dashboard"
echo "  MinIO:        http://localhost:9002"
echo "  Traefik:      http://localhost:8081"
echo "  MQTT:         localhost:1883"
echo ""
echo "Run './scripts/status.sh' to check service health"
echo ""
