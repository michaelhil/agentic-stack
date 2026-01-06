# Agentic Stack

A reference architecture for AI-powered operator support tools, combining local LLMs, knowledge graphs, RAG, and workflow automation.

## Overview

This stack provides the infrastructure for building intelligent operator support systems for control rooms and aviation applications. It integrates:

- **Local LLM inference** via llama.cpp (native, for optimal GPU performance)
- **Knowledge graphs** via Neo4j for structured domain knowledge
- **Vector search** via Qdrant for RAG (Retrieval Augmented Generation)
- **Workflow automation** via n8n for agentic workflows
- **Real-time messaging** via MQTT (Mosquitto) for simulator integration
- **Object storage** via MinIO for documents and artifacts

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                      NATIVE (Host Machine)                      │
├─────────────────────────────────────────────────────────────────┤
│  llama.cpp server          │    Your Applications              │
│  (GPU-accelerated LLM)     │    (Bun/Node/Vite)                │
└────────────────────────────┴────────────────────────────────────┘
                    ↕ HTTP/WebSocket
┌─────────────────────────────────────────────────────────────────┐
│                       Docker Compose                            │
├──────────┬──────────┬──────────┬──────────┬────────────────────┤
│   n8n    │  Neo4j   │  Qdrant  │  Redis   │     Mosquitto      │
│  :5678   │  :7474   │  :6333   │  :6379   │     :1883/:9001    │
├──────────┴──────────┴──────────┴──────────┼────────────────────┤
│              MinIO (:9000/:9002)          │      Traefik       │
│              (S3-compatible storage)      │      :80/:8081     │
└───────────────────────────────────────────┴────────────────────┘
```

## Quick Start

### Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) with Docker Compose
- Windows 10/11, macOS, or Linux
- For LLM: NVIDIA GPU with CUDA support (optional but recommended)

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/your-org/agentic-stack.git
   cd agentic-stack
   ```

2. **Run setup**
   ```powershell
   # Windows
   .\scripts\setup.ps1 -GeneratePasswords

   # Linux/Mac
   ./scripts/setup.sh --generate-passwords
   ```

3. **Start the stack**
   ```powershell
   # Windows
   .\scripts\start.ps1

   # Linux/Mac
   ./scripts/start.sh
   ```

4. **Verify services**
   ```powershell
   # Windows
   .\scripts\status.ps1

   # Linux/Mac
   ./scripts/status.sh
   ```

## Service URLs

| Service | URL | Description |
|---------|-----|-------------|
| n8n | http://localhost:5678 | Workflow automation UI |
| Neo4j Browser | http://localhost:7474 | Knowledge graph UI |
| Qdrant | http://localhost:6333/dashboard | Vector database UI |
| MinIO Console | http://localhost:9002 | Object storage UI |
| Traefik | http://localhost:8081 | Reverse proxy dashboard |
| LLM API | http://localhost:8080 | OpenAI-compatible API |

## LLM Server

The LLM server runs natively (not in Docker) for optimal GPU performance. See `../llm-server/` for configuration.

**Start the LLM server:**
```powershell
# Windows
..\llm-server\server.bat Llama-3.3-70B-Instruct-Q4_K_M

# Or with the stack
.\scripts\start.ps1 -WithLLM
```

**Available models:**
- `Llama-3.3-70B-Instruct-Q4_K_M` (40 GB)
- `Mistral-Small-24B-Instruct-2501-Q6_K` (19 GB)

## Configuration

All configuration is managed through environment variables in `.env`. Key settings:

```bash
# Service ports
N8N_PORT=5678
NEO4J_HTTP_PORT=7474
QDRANT_HTTP_PORT=6333

# Authentication (change in production!)
N8N_BASIC_AUTH_PASSWORD=your-secure-password
NEO4J_PASSWORD=your-secure-password
REDIS_PASSWORD=your-secure-password
```

See `.env.example` for all available options.

## Directory Structure

```
agentic-stack/
├── docker-compose.yml      # Service definitions
├── .env.example            # Environment template
├── .env                    # Your configuration (gitignored)
├── config/                 # Service configurations
│   ├── traefik/
│   ├── mosquitto/
│   ├── neo4j/
│   └── qdrant/
├── data/                   # Persistent data (gitignored)
├── logs/                   # Log files (gitignored)
├── scripts/                # Management scripts
│   ├── setup.ps1 / setup.sh
│   ├── start.ps1 / start.sh
│   ├── stop.ps1 / stop.sh
│   └── status.ps1 / status.sh
├── apps/                   # Your applications
└── docs/                   # Documentation
```

## Integration Examples

### Connecting to LLM (OpenAI-compatible)

```typescript
import OpenAI from 'openai';

const client = new OpenAI({
  baseURL: 'http://localhost:8080/v1',
  apiKey: 'not-required',
});

const response = await client.chat.completions.create({
  model: 'Llama-3.3-70B-Instruct-Q4_K_M',
  messages: [{ role: 'user', content: 'Hello!' }],
});
```

### Connecting to Neo4j

```typescript
import neo4j from 'neo4j-driver';

const driver = neo4j.driver(
  'bolt://localhost:7687',
  neo4j.auth.basic('neo4j', process.env.NEO4J_PASSWORD)
);

const session = driver.session();
const result = await session.run('MATCH (n) RETURN n LIMIT 10');
```

### Connecting to Qdrant

```typescript
import { QdrantClient } from '@qdrant/js-client-rest';

const client = new QdrantClient({ url: 'http://localhost:6333' });

await client.createCollection('documents', {
  vectors: { size: 1024, distance: 'Cosine' },
});
```

### Publishing to MQTT

```typescript
import mqtt from 'mqtt';

const client = mqtt.connect('mqtt://localhost:1883', {
  username: 'admin',
  password: process.env.MQTT_PASSWORD,
});

client.publish('simulator/events', JSON.stringify({ event: 'alert' }));
```

## Management

```powershell
# Start all services
.\scripts\start.ps1

# Start with LLM server
.\scripts\start.ps1 -WithLLM

# Stop all services
.\scripts\stop.ps1

# Check status
.\scripts\status.ps1
.\scripts\status.ps1 -Detailed

# View logs
docker compose logs -f n8n
docker compose logs -f neo4j

# Restart a single service
docker compose restart qdrant
```

## Backup & Restore

Data is stored in the `data/` directory. To backup:

```bash
# Stop services first
./scripts/stop.sh

# Backup data directory
tar -czvf backup-$(date +%Y%m%d).tar.gz data/

# Restore
tar -xzvf backup-20240115.tar.gz
```

## Troubleshooting

### Services won't start
```bash
# Check Docker is running
docker info

# Check for port conflicts
netstat -an | findstr "5678 7474 6333"

# View service logs
docker compose logs
```

### Neo4j out of memory
Increase heap size in `.env`:
```bash
NEO4J_HEAP_MAX=2G
NEO4J_PAGECACHE=1G
```

### LLM server not responding
```bash
# Check if running
.\scripts\status.ps1

# Check GPU
nvidia-smi

# Restart LLM server
..\llm-server\server.bat Llama-3.3-70B-Instruct-Q4_K_M
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## License

[Your license here]

## Acknowledgments

- [llama.cpp](https://github.com/ggerganov/llama.cpp) - LLM inference
- [n8n](https://n8n.io/) - Workflow automation
- [Neo4j](https://neo4j.com/) - Graph database
- [Qdrant](https://qdrant.tech/) - Vector database
