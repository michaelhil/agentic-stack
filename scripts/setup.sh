#!/usr/bin/env bash
# =============================================================================
# Agentic Stack - Setup Script (Linux/Mac)
# =============================================================================
# Initial setup script for first-time installation
# Usage: ./scripts/setup.sh [--generate-passwords]
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"

GENERATE_PASSWORDS=false
FORCE=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --generate-passwords) GENERATE_PASSWORDS=true; shift ;;
        --force) FORCE=true; shift ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

echo ""
echo "============================================"
echo "  Agentic Stack - Setup"
echo "============================================"
echo ""

# -----------------------------------------------------------------------------
# Check Prerequisites
# -----------------------------------------------------------------------------
echo "Checking prerequisites..."

# Check Docker
if command -v docker &> /dev/null; then
    echo "  [OK] Docker: $(docker --version)"
else
    echo "  [ERROR] Docker not found. Please install Docker."
    exit 1
fi

# Check Docker Compose
if docker compose version &> /dev/null; then
    echo "  [OK] Docker Compose: $(docker compose version)"
else
    echo "  [ERROR] Docker Compose not found."
    exit 1
fi

# Check if Docker is running
if docker info &> /dev/null; then
    echo "  [OK] Docker daemon is running"
else
    echo "  [ERROR] Docker daemon is not running. Please start Docker."
    exit 1
fi

echo ""

# -----------------------------------------------------------------------------
# Create .env file
# -----------------------------------------------------------------------------
ENV_FILE="$BASE_DIR/.env"
ENV_EXAMPLE="$BASE_DIR/.env.example"

if [[ -f "$ENV_FILE" && "$FORCE" != "true" ]]; then
    echo "Environment file .env already exists."
    echo "  Use --force to overwrite."
else
    echo "Creating .env file..."
    cp "$ENV_EXAMPLE" "$ENV_FILE"

    if [[ "$GENERATE_PASSWORDS" == "true" ]]; then
        echo "  Generating secure passwords..."

        # Generate random password
        generate_password() {
            openssl rand -base64 18 | tr -d '/+=' | head -c "$1"
        }

        # Replace default passwords
        if [[ "$OSTYPE" == "darwin"* ]]; then
            # macOS sed syntax
            sed -i '' "s/N8N_BASIC_AUTH_PASSWORD=changeme/N8N_BASIC_AUTH_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i '' "s/NEO4J_PASSWORD=changeme/NEO4J_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i '' "s/REDIS_PASSWORD=changeme/REDIS_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i '' "s/MQTT_PASSWORD=changeme/MQTT_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i '' "s/MINIO_ROOT_PASSWORD=changeme123/MINIO_ROOT_PASSWORD=$(generate_password 20)/" "$ENV_FILE"
        else
            # Linux sed syntax
            sed -i "s/N8N_BASIC_AUTH_PASSWORD=changeme/N8N_BASIC_AUTH_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i "s/NEO4J_PASSWORD=changeme/NEO4J_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i "s/REDIS_PASSWORD=changeme/REDIS_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i "s/MQTT_PASSWORD=changeme/MQTT_PASSWORD=$(generate_password 16)/" "$ENV_FILE"
            sed -i "s/MINIO_ROOT_PASSWORD=changeme123/MINIO_ROOT_PASSWORD=$(generate_password 20)/" "$ENV_FILE"
        fi

        echo "  [OK] Secure passwords generated"
    fi

    echo "  [OK] Created .env file"
fi

echo ""

# -----------------------------------------------------------------------------
# Create Data Directories
# -----------------------------------------------------------------------------
echo "Creating data directories..."

DATA_DIRS=(
    "data/n8n"
    "data/neo4j/data"
    "data/neo4j/logs"
    "data/neo4j/plugins"
    "data/qdrant"
    "data/redis"
    "data/mosquitto/data"
    "data/mosquitto/log"
    "data/minio"
    "logs/traefik"
)

for dir in "${DATA_DIRS[@]}"; do
    full_path="$BASE_DIR/$dir"
    if [[ ! -d "$full_path" ]]; then
        mkdir -p "$full_path"
        echo "  [OK] Created $dir"
    else
        echo "  [--] $dir exists"
    fi
done

echo ""

# -----------------------------------------------------------------------------
# Generate Mosquitto Password File
# -----------------------------------------------------------------------------
echo "Setting up Mosquitto authentication..."

MQTT_PASSWORD_FILE="$BASE_DIR/config/mosquitto/password.txt"

# Load password from .env
MQTT_USER=$(grep "^MQTT_USER=" "$ENV_FILE" | cut -d '=' -f2)
MQTT_PASS=$(grep "^MQTT_PASSWORD=" "$ENV_FILE" | cut -d '=' -f2)

MQTT_USER=${MQTT_USER:-admin}
MQTT_PASS=${MQTT_PASS:-changeme}

echo "  Generating password hash..."

# Remove old password file and create new
rm -f "$MQTT_PASSWORD_FILE"
touch "$MQTT_PASSWORD_FILE"

# Use mosquitto container to generate password
docker run --rm \
    -v "$BASE_DIR/config/mosquitto:/mosquitto/config" \
    eclipse-mosquitto:2 \
    mosquitto_passwd -b /mosquitto/config/password.txt "$MQTT_USER" "$MQTT_PASS" 2>/dev/null || true

echo "  [OK] Mosquitto password configured"
echo ""

# -----------------------------------------------------------------------------
# Pull Docker Images
# -----------------------------------------------------------------------------
echo "Pulling Docker images (this may take a while)..."

cd "$BASE_DIR"
docker compose pull

echo ""
echo "  [OK] All images pulled"
echo ""

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
echo "============================================"
echo "  Setup Complete!"
echo "============================================"
echo ""
echo "Next steps:"
echo "  1. Review and customize .env file"
echo "  2. Start the stack:  ./scripts/start.sh"
echo "  3. Check status:     ./scripts/status.sh"
echo ""
echo "Service URLs (after starting):"
echo "  n8n:          http://localhost:5678"
echo "  Neo4j:        http://localhost:7474"
echo "  Qdrant:       http://localhost:6333"
echo "  MinIO:        http://localhost:9002"
echo "  Traefik:      http://localhost:8081"
echo "  MQTT:         localhost:1883"
echo ""
