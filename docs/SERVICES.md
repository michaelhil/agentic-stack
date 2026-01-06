# Service Reference

Detailed documentation for each service in the Agentic Stack.

## Table of Contents
- [LLM Server (llama.cpp)](#llm-server-llamacpp)
- [n8n](#n8n)
- [Neo4j](#neo4j)
- [Qdrant](#qdrant)
- [Redis](#redis)
- [Mosquitto (MQTT)](#mosquitto-mqtt)
- [MinIO](#minio)
- [Traefik](#traefik)

---

## LLM Server (llama.cpp)

### Overview
Local LLM inference using llama.cpp with CUDA GPU acceleration. Runs natively (not in Docker) for optimal performance.

### Endpoints
| Endpoint | Method | Description |
|----------|--------|-------------|
| `/v1/chat/completions` | POST | Chat completion (OpenAI-compatible) |
| `/v1/completions` | POST | Text completion |
| `/v1/models` | GET | List available models |
| `/v1/embeddings` | POST | Generate embeddings |
| `/health` | GET | Health check |

### Configuration
Location: `../llm-server/`

Key parameters:
```bash
--ctx-size 8192      # Context window size
--n-gpu-layers 99    # Layers to offload to GPU
--flash-attn         # Enable flash attention
--parallel 4         # Concurrent request slots
```

### Example Usage
```typescript
const response = await fetch('http://localhost:8080/v1/chat/completions', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    model: 'Llama-3.3-70B-Instruct-Q4_K_M',
    messages: [{ role: 'user', content: 'Explain RAG in one sentence.' }],
    temperature: 0.7,
    max_tokens: 256
  })
});
```

### Performance Tips
- Use `--flash-attn` for longer contexts
- Adjust `--parallel` based on workload
- Monitor VRAM usage with `nvidia-smi`

---

## n8n

### Overview
Workflow automation platform for building agentic workflows and API integrations.

### Access
- URL: http://localhost:5678
- Default credentials: Set in `.env` (N8N_BASIC_AUTH_USER/PASSWORD)

### Key Features
- Visual workflow builder
- 400+ integrations
- Webhook triggers
- JavaScript/Python code nodes
- Error handling and retry logic

### Common Use Cases
1. **RAG Pipeline**: Document → Embed → Store in Qdrant
2. **Agent Loops**: Query → LLM → Tool → Response
3. **Simulator Monitoring**: MQTT → Process → Alert
4. **Scheduled Tasks**: Cron → Fetch → Analyze → Report

### API Access
```typescript
// Trigger webhook workflow
await fetch('http://localhost:5678/webhook/your-workflow-id', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ query: 'Process this' })
});
```

### Configuration
Environment variables in `.env`:
```bash
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=your-password
```

---

## Neo4j

### Overview
Graph database for knowledge representation and relationship queries.

### Access
- Browser: http://localhost:7474
- Bolt: bolt://localhost:7687
- Default credentials: neo4j / (set in .env)

### Key Features
- Cypher query language
- APOC procedures library
- Full-text search
- Graph algorithms

### Example Queries
```cypher
// Create nodes
CREATE (p:Procedure {name: 'Emergency Shutdown', code: 'ES-001'})
CREATE (e:Equipment {name: 'Reactor Core', id: 'RC-1'})
CREATE (p)-[:APPLIES_TO]->(e)

// Find related procedures
MATCH (p:Procedure)-[:APPLIES_TO]->(e:Equipment {name: 'Reactor Core'})
RETURN p.name, p.code

// Path finding
MATCH path = shortestPath(
  (start:Equipment {id: 'RC-1'})-[*]-(end:Equipment {id: 'CW-3'})
)
RETURN path
```

### Connection Example
```typescript
import neo4j from 'neo4j-driver';

const driver = neo4j.driver(
  'bolt://localhost:7687',
  neo4j.auth.basic('neo4j', process.env.NEO4J_PASSWORD!)
);

const session = driver.session();
try {
  const result = await session.run(
    'MATCH (n:Procedure) RETURN n.name LIMIT 10'
  );
  result.records.forEach(record => {
    console.log(record.get('n.name'));
  });
} finally {
  await session.close();
}
```

### Memory Configuration
In `.env`:
```bash
NEO4J_HEAP_INITIAL=512m   # Initial heap
NEO4J_HEAP_MAX=2G         # Maximum heap
NEO4J_PAGECACHE=1G        # Page cache for graph data
```

---

## Qdrant

### Overview
Vector database for similarity search and RAG applications.

### Access
- REST API: http://localhost:6333
- Dashboard: http://localhost:6333/dashboard
- gRPC: localhost:6334

### Key Concepts
- **Collection**: Container for vectors (like a table)
- **Point**: A vector with payload (metadata)
- **Distance**: Cosine, Euclidean, or Dot product

### Example Operations
```typescript
import { QdrantClient } from '@qdrant/js-client-rest';

const client = new QdrantClient({ url: 'http://localhost:6333' });

// Create collection
await client.createCollection('documents', {
  vectors: { size: 1024, distance: 'Cosine' }
});

// Insert vectors
await client.upsert('documents', {
  points: [{
    id: 'doc-001',
    vector: [...], // 1024-dim embedding
    payload: {
      title: 'Emergency Procedures',
      content: '...',
      category: 'safety'
    }
  }]
});

// Search
const results = await client.search('documents', {
  vector: queryEmbedding,
  limit: 5,
  filter: {
    must: [{ key: 'category', match: { value: 'safety' } }]
  }
});
```

### Configuration
File: `config/qdrant/config.yaml`
```yaml
storage:
  on_disk_payload: false  # Keep payloads in memory
service:
  max_request_size_mb: 10
```

---

## Redis

### Overview
In-memory data store for caching, pub/sub, and message queues.

### Access
- Port: 6379
- Password: Set in `.env` (REDIS_PASSWORD)

### Key Use Cases
1. **LLM Response Caching**: Cache expensive LLM calls
2. **Session Storage**: User session data
3. **Pub/Sub**: Real-time event distribution
4. **Rate Limiting**: API throttling

### Example Usage
```typescript
import Redis from 'ioredis';

const redis = new Redis({
  host: 'localhost',
  port: 6379,
  password: process.env.REDIS_PASSWORD
});

// Caching
await redis.setex('llm:response:hash123', 3600, JSON.stringify(response));
const cached = await redis.get('llm:response:hash123');

// Pub/Sub
const subscriber = redis.duplicate();
subscriber.subscribe('alerts');
subscriber.on('message', (channel, message) => {
  console.log(`Alert: ${message}`);
});

redis.publish('alerts', JSON.stringify({ level: 'warning', msg: 'High temp' }));
```

### Configuration
In `.env`:
```bash
REDIS_PASSWORD=your-password
REDIS_MAXMEMORY=256mb  # Memory limit
```

---

## Mosquitto (MQTT)

### Overview
Lightweight MQTT message broker for IoT and simulator integration.

### Access
- MQTT: localhost:1883
- WebSocket: localhost:9001
- Credentials: Set in `.env` (MQTT_USER/PASSWORD)

### Key Concepts
- **Topic**: Hierarchical message channel (e.g., `simulator/reactor/temp`)
- **QoS**: Quality of Service (0, 1, or 2)
- **Retained**: Messages stored for new subscribers

### Example Usage
```typescript
import mqtt from 'mqtt';

const client = mqtt.connect('mqtt://localhost:1883', {
  username: process.env.MQTT_USER,
  password: process.env.MQTT_PASSWORD
});

// Subscribe
client.subscribe('simulator/#');
client.on('message', (topic, message) => {
  console.log(`${topic}: ${message.toString()}`);
});

// Publish
client.publish('simulator/reactor/temp', JSON.stringify({
  value: 350.5,
  unit: 'celsius',
  timestamp: Date.now()
}));
```

### Topic Structure Recommendation
```
simulator/
├── {device-id}/
│   ├── status
│   ├── readings
│   └── alerts
└── system/
    ├── heartbeat
    └── commands
```

### Configuration
File: `config/mosquitto/mosquitto.conf`

---

## MinIO

### Overview
S3-compatible object storage for documents, logs, and artifacts.

### Access
- API: http://localhost:9000
- Console: http://localhost:9002
- Credentials: Set in `.env` (MINIO_ROOT_USER/PASSWORD)

### Key Concepts
- **Bucket**: Container for objects (like a folder)
- **Object**: File with metadata
- **Presigned URL**: Temporary access URL

### Example Usage
```typescript
import { Client } from 'minio';

const minio = new Client({
  endPoint: 'localhost',
  port: 9000,
  useSSL: false,
  accessKey: process.env.MINIO_ROOT_USER!,
  secretKey: process.env.MINIO_ROOT_PASSWORD!
});

// Create bucket
await minio.makeBucket('documents');

// Upload file
await minio.fPutObject('documents', 'manual.pdf', '/path/to/manual.pdf');

// Download file
await minio.fGetObject('documents', 'manual.pdf', '/tmp/manual.pdf');

// Generate presigned URL (1 hour)
const url = await minio.presignedGetObject('documents', 'manual.pdf', 3600);
```

### Bucket Structure Recommendation
```
documents/          # RAG source documents
├── manuals/
├── procedures/
└── incidents/

artifacts/          # Workflow outputs
├── reports/
└── exports/

logs/              # Archived logs
```

---

## Traefik

### Overview
Reverse proxy and load balancer with automatic service discovery.

### Access
- HTTP: Port 80
- HTTPS: Port 443
- Dashboard: http://localhost:8081

### Key Features
- Automatic Docker service discovery
- SSL/TLS termination
- Load balancing
- Path-based routing

### Adding Custom Routes
File: `config/traefik/dynamic/services.yml`

```yaml
http:
  routers:
    my-app:
      rule: "Host(`myapp.localhost`)"
      service: my-app
      entryPoints:
        - web

  services:
    my-app:
      loadBalancer:
        servers:
          - url: "http://host.docker.internal:3000"
```

### Configuration
File: `config/traefik/traefik.yml`

For production with SSL:
```yaml
certificatesResolvers:
  letsencrypt:
    acme:
      email: your-email@example.com
      storage: /etc/traefik/acme.json
      httpChallenge:
        entryPoint: web
```
