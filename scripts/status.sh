#!/usr/bin/env bash
# =============================================================================
# Agentic Stack - Status Script (Linux/Mac)
# =============================================================================
# Check status of all services
# Usage: ./scripts/status.sh [--detailed]
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"

DETAILED=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --detailed|-d) DETAILED=true; shift ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

echo ""
echo "============================================"
echo "  Agentic Stack - Status"
echo "============================================"
echo ""

# -----------------------------------------------------------------------------
# Docker Services Status
# -----------------------------------------------------------------------------
echo "Docker Services:"
echo "---------------"

cd "$BASE_DIR"
docker compose ps

echo ""

# -----------------------------------------------------------------------------
# Service Endpoints
# -----------------------------------------------------------------------------
echo "Service Endpoints:"
echo "------------------"

check_endpoint() {
    local name="$1"
    local url="$2"
    local check_url="$3"

    echo -n "  $name: "

    if curl -sf --max-time 2 "$check_url" > /dev/null 2>&1; then
        echo -e "\033[32m$url\033[0m"
    else
        echo -e "\033[31m$url\033[0m (unavailable)"
    fi
}

check_endpoint "n8n" "http://localhost:5678" "http://localhost:5678/healthz"
check_endpoint "Neo4j Browser" "http://localhost:7474" "http://localhost:7474"
check_endpoint "Qdrant" "http://localhost:6333/dashboard" "http://localhost:6333/readyz"
check_endpoint "MinIO Console" "http://localhost:9002" "http://localhost:9000/minio/health/live"
check_endpoint "Traefik Dashboard" "http://localhost:8081" "http://localhost:8081/api/overview"
check_endpoint "LLM API" "http://localhost:8080" "http://localhost:8080/health"

echo ""
echo "  MQTT: localhost:1883 (use MQTT client to test)"
echo "  Redis: localhost:6379 (use redis-cli to test)"
echo ""

# -----------------------------------------------------------------------------
# Resource Usage
# -----------------------------------------------------------------------------
if [[ "$DETAILED" == "true" ]]; then
    echo "Resource Usage:"
    echo "---------------"
    docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}"
    echo ""

    echo "Recent Logs (last 5 lines per service):"
    echo "----------------------------------------"

    for service in agentic-n8n agentic-neo4j agentic-qdrant agentic-redis agentic-mosquitto; do
        echo ""
        echo "  [$service]"
        docker logs "$service" --tail 5 2>&1 | sed 's/^/    /'
    done
    echo ""
fi
