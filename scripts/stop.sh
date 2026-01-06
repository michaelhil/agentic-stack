#!/usr/bin/env bash
# =============================================================================
# Agentic Stack - Stop Script (Linux/Mac)
# =============================================================================
# Stop all Docker Compose services
# Usage: ./scripts/stop.sh [--remove-volumes]
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"

REMOVE_VOLUMES=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --remove-volumes|-v) REMOVE_VOLUMES=true; shift ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

echo ""
echo "============================================"
echo "  Agentic Stack - Stopping Services"
echo "============================================"
echo ""

# Stop Docker services
echo "Stopping Docker services..."
cd "$BASE_DIR"

if [[ "$REMOVE_VOLUMES" == "true" ]]; then
    echo "[WARN] Removing volumes will delete all data!"
    read -p "Are you sure? (yes/no): " confirm
    if [[ "$confirm" == "yes" ]]; then
        docker compose down -v
    else
        echo "Cancelled. Stopping without removing volumes."
        docker compose down
    fi
else
    docker compose down
fi

echo "[OK] Docker services stopped"
echo ""
echo "============================================"
echo "  Stack Stopped"
echo "============================================"
echo ""
