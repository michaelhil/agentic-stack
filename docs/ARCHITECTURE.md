# Architecture Overview

This document describes the architecture of the Agentic Stack and design decisions made for operator support tool development.

## Design Principles

1. **Performance First**: Native LLM for maximum GPU utilization
2. **Portability**: Docker for services, scripts for reproducibility
3. **Simplicity**: Minimal configuration, sensible defaults
4. **Maintainability**: Clear separation of concerns, documented interfaces
5. **Compatibility**: OpenAI-compatible APIs, standard protocols

## System Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              USER APPLICATIONS                              │
│                         (Bun/Node/Vite - Your Code)                        │
└─────────────────────────────────────────────────────────────────────────────┘
        │                    │                    │                    │
        │ HTTP/REST          │ Bolt              │ gRPC/REST          │ MQTT
        ▼                    ▼                    ▼                    ▼
┌───────────────┐   ┌───────────────┐   ┌───────────────┐   ┌───────────────┐
│   LLM API     │   │    Neo4j      │   │    Qdrant     │   │   Mosquitto   │
│  (llama.cpp)  │   │   (Graphs)    │   │   (Vectors)   │   │    (MQTT)     │
│   :8080       │   │  :7474/:7687  │   │  :6333/:6334  │   │  :1883/:9001  │
└───────────────┘   └───────────────┘   └───────────────┘   └───────────────┘
        │                    │                    │                    │
        │ Native             └────────────────────┴────────────────────┘
        │                                         │
        │                                    Docker Network
        │                                    (agentic-network)
        │                                         │
        │                    ┌────────────────────┴────────────────────┐
        │                    │                                         │
        │           ┌───────────────┐                         ┌───────────────┐
        │           │     n8n       │                         │     MinIO     │
        │           │  (Workflows)  │                         │   (Storage)   │
        │           │    :5678      │                         │  :9000/:9002  │
        │           └───────────────┘                         └───────────────┘
        │                    │                                         │
        │                    │              ┌───────────────┐          │
        │                    │              │     Redis     │          │
        │                    └──────────────│   (Cache)     │──────────┘
        │                                   │    :6379      │
        │                                   └───────────────┘
        │
┌───────────────────────────────────────────────────────────────────────────┐
│                              EXTERNAL SYSTEMS                              │
├───────────────────────────────────────────────────────────────────────────┤
│  Simulators (MQTT/HTTP)  │  Internet APIs  │  Other Network Hosts         │
└───────────────────────────────────────────────────────────────────────────┘
```

## Component Responsibilities

### LLM Server (Native)
- **Purpose**: Natural language processing, reasoning, code generation
- **Technology**: llama.cpp with CUDA acceleration
- **API**: OpenAI-compatible REST API
- **Why Native**: Direct GPU access, no container overhead (~10% faster)

### Neo4j (Docker)
- **Purpose**: Knowledge graph storage, relationship queries
- **Use Cases**:
  - Domain knowledge modeling
  - Procedure relationships
  - Equipment hierarchies
  - Causal reasoning
- **Why Neo4j**: Mature, excellent query language (Cypher), APOC extensions

### Qdrant (Docker)
- **Purpose**: Vector similarity search for RAG
- **Use Cases**:
  - Document retrieval
  - Semantic search
  - Finding similar procedures/incidents
- **Why Qdrant**: Fast, Rust-based, good filtering, no dependencies

### n8n (Docker)
- **Purpose**: Workflow automation, API orchestration
- **Use Cases**:
  - Multi-step agentic workflows
  - External API integration
  - Scheduled tasks
  - Webhook handlers
- **Why n8n**: Visual builder, self-hosted, extensive integrations

### Mosquitto (Docker)
- **Purpose**: MQTT message broker for real-time data
- **Use Cases**:
  - Simulator data streams
  - Sensor integration
  - Event distribution
- **Why MQTT**: Industry standard for IoT/simulators, lightweight

### Redis (Docker)
- **Purpose**: Caching, pub/sub, session storage
- **Use Cases**:
  - LLM response caching
  - Real-time event pub/sub
  - Rate limiting
  - Session management

### MinIO (Docker)
- **Purpose**: S3-compatible object storage
- **Use Cases**:
  - Document storage for RAG
  - Log archives
  - Model artifacts
  - Workflow outputs

### Traefik (Docker)
- **Purpose**: Reverse proxy, service discovery
- **Use Cases**:
  - Unified routing
  - SSL termination
  - Load balancing
  - Service discovery

## Data Flow Patterns

### RAG (Retrieval Augmented Generation)

```
User Query
    │
    ▼
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   Embed     │───▶│   Search    │───▶│   Retrieve  │
│   Query     │    │   Qdrant    │    │   MinIO     │
└─────────────┘    └─────────────┘    └─────────────┘
                                              │
                                              ▼
                                      ┌─────────────┐
                   ┌──────────────────│   Context   │
                   │                  │   + Query   │
                   ▼                  └─────────────┘
            ┌─────────────┐
            │   LLM       │
            │   Generate  │
            └─────────────┘
                   │
                   ▼
              Response
```

### Knowledge Graph Query

```
User Question
    │
    ▼
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   LLM       │───▶│   Neo4j     │───▶│   LLM       │
│   Parse     │    │   Query     │    │   Synthesize│
└─────────────┘    └─────────────┘    └─────────────┘
                                              │
                                              ▼
                                         Response
```

### Simulator Integration

```
Simulator
    │
    │ MQTT
    ▼
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│  Mosquitto  │───▶│    n8n      │───▶│    LLM      │
│  Broker     │    │  Workflow   │    │   Analyze   │
└─────────────┘    └─────────────┘    └─────────────┘
                                              │
                                              ▼
                                      ┌─────────────┐
                                      │   Action    │
                                      │   (Alert,   │
                                      │   Response) │
                                      └─────────────┘
```

## Network Architecture

### Docker Network
- Name: `agentic-network`
- Subnet: `172.28.0.0/16`
- All Docker services communicate over this network
- Host access via `host.docker.internal`

### Port Mappings

| Service | Internal Port | External Port | Protocol |
|---------|---------------|---------------|----------|
| Traefik | 80, 443, 8080 | 80, 443, 8081 | HTTP/S |
| n8n | 5678 | 5678 | HTTP |
| Neo4j HTTP | 7474 | 7474 | HTTP |
| Neo4j Bolt | 7687 | 7687 | Bolt |
| Qdrant HTTP | 6333 | 6333 | HTTP |
| Qdrant gRPC | 6334 | 6334 | gRPC |
| Redis | 6379 | 6379 | Redis |
| Mosquitto | 1883, 9001 | 1883, 9001 | MQTT/WS |
| MinIO API | 9000 | 9000 | HTTP |
| MinIO Console | 9001 | 9002 | HTTP |
| LLM Server | 8080 | 8080 | HTTP (native) |

## Security Considerations

### Current State (Development)
- Basic authentication on all services
- No SSL/TLS (localhost only)
- Passwords in `.env` file

### Production Recommendations
1. Enable TLS via Traefik with Let's Encrypt
2. Use strong, unique passwords (generated via setup script)
3. Network isolation (firewall rules)
4. Consider Keycloak for SSO
5. API key management for external access
6. Regular security updates

## Scaling Considerations

### Vertical Scaling
- Increase Docker memory limits
- Add more GPU VRAM for larger models
- Increase Neo4j heap for larger graphs

### Horizontal Scaling
- Qdrant supports clustering
- Redis can be clustered
- n8n can use external PostgreSQL for HA
- Neo4j has enterprise clustering

### Performance Tuning
- Adjust batch sizes for LLM
- Tune Neo4j memory settings
- Configure Qdrant segment sizes
- Enable Redis persistence selectively

## Extension Points

### Adding New Services
1. Add service to `docker-compose.yml`
2. Add configuration to `config/`
3. Update `.env.example` with new variables
4. Add to status check in `scripts/status.*`
5. Document in README

### Custom Applications
Place in `apps/` directory:
```
apps/
├── operator-dashboard/     # Vite + React
├── alert-processor/        # Bun service
└── rag-pipeline/          # Document processing
```

### Workflow Templates
n8n workflows can be exported/imported:
```
workflows/
├── rag-query.json
├── simulator-monitor.json
└── alert-handler.json
```
