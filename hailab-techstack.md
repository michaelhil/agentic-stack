# Agentic Stack - Local AI Infrastructure

## Purpose

A self-hosted infrastructure for building AI-powered applications that combines local LLM inference, knowledge graphs, vector search, and workflow automation. Designed for scenarios requiring data privacy, low latency, or offline capability.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        Traefik                              │
│                    (Reverse Proxy)                          │
└─────────────────────────────────────────────────────────────┘
                              │
        ┌─────────────────────┼─────────────────────┐
        ▼                     ▼                     ▼
┌──────────────┐    ┌──────────────┐    ┌──────────────────┐
│     n8n      │    │   LLM Server │    │   Qdrant         │
│  (Workflows) │◄──►│  (llama.cpp) │    │  (Vector Search) │
└──────────────┘    └──────────────┘    └──────────────────┘
        │                                        │
        ▼                                        │
┌──────────────┐    ┌──────────────┐            │
│    Neo4j     │    │    MinIO     │◄───────────┘
│ (Knowledge)  │    │   (Storage)  │
└──────────────┘    └──────────────┘
        │
┌──────────────┐    ┌──────────────┐
│    Redis     │    │  Mosquitto   │
│   (Cache)    │    │    (MQTT)    │
└──────────────┘    └──────────────┘
```

---

## Services

| Service | Purpose | Port |
|---------|---------|------|
| **LLM Server** | Local inference using llama.cpp with Llama 3.3 70B | 8080 |
| **n8n** | Visual workflow automation for building AI pipelines | 5678 |
| **Neo4j** | Graph database for knowledge representation and relationships | 7474 |
| **Qdrant** | Vector database for semantic search and RAG | 6333 |
| **MinIO** | S3-compatible object storage for documents and artifacts | 9000 |
| **Redis** | In-memory cache for session state and message queuing | 6379 |
| **Mosquitto** | MQTT broker for real-time event messaging | 1883 |
| **Traefik** | Reverse proxy with automatic service discovery | 8081 |

---

## Deployment

**Docker Services:** All services except the LLM server run in Docker containers on a shared network (`agentic-network`). Configuration is managed through environment variables in `.env`.

**LLM Server:** Runs natively on the host machine to leverage GPU acceleration directly. Uses llama.cpp server with a quantized 70B parameter model.

**Data Persistence:** Each service stores data in Docker volumes under `./data/`, ensuring persistence across container restarts.

**Health Monitoring:** An n8n workflow provides a dashboard that checks all services and reports their status.

---

## Use Cases

- **RAG Applications** - Combine vector search (Qdrant) with LLM for context-aware responses
- **Knowledge Graphs** - Build and query relationship data with Neo4j
- **Automated Workflows** - Create AI pipelines in n8n without coding
- **Real-time Systems** - Use MQTT for event-driven AI applications

---

## Getting Started

1. Copy `.env.example` to `.env` and configure settings
2. Start Docker services with `docker compose up -d`
3. Start the LLM server on the host machine
4. Access n8n at `http://localhost:5678`
5. Run the Stack Health Check workflow to verify all services
