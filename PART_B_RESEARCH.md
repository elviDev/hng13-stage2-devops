# Part B: Infrastructure Setup & CLI Flow for Backend.im
## DevOps Research Task

**Author:** [Your Name]  
**Date:** October 25, 2025  
**Task:** Design infrastructure and workflow for AI-assisted deployment via Claude CLI

---

## Executive Summary

This document proposes a lightweight, open-source infrastructure that enables developers to deploy backend code to Backend.im directly through Claude Code CLI and other AI tools. The solution prioritizes simplicity, cost-efficiency, and minimal manual configuration while maintaining production-grade reliability.

**Key Objectives:**
- ✅ One-command deployment from local development to production
- ✅ AI-friendly CLI interface (Claude, Cursor, etc.)
- ✅ Open-source, cost-free tooling
- ✅ Minimal developer setup required
- ✅ Production-ready with proper observability

---

## 1. Problem Analysis

### Core Challenge
Developers need to go from:
```
Local Code → AI Tool Command → Live on Backend.im
```

### Key Requirements
1. **AI Tool Integration**: Commands must be simple enough for AI to construct
2. **Authentication**: Secure but seamless token-based auth
3. **Zero Infrastructure Knowledge**: Developers shouldn't need to understand K8s, Docker, or networking
4. **Instant Feedback**: Real-time deployment status and logs
5. **Cost**: Minimal to zero cost for hobby/learning projects

### Reference Implementation
The video demonstrates a flow similar to:
```bash
$ backend-cli deploy --name myapp --runtime node --port 3000
Building...
Deploying...
✓ Live at: https://myapp.backend.im
```

---

## 2. Proposed Architecture

### High-Level System Design

```
┌─────────────────┐
│  Developer's    │
│  Local Machine  │
│  + Claude CLI   │
└────────┬────────┘
         │
         │ (1) CLI Command
         │
         ▼
┌─────────────────┐
│   Backend.im    │
│   API Gateway   │
│   + Auth        │
└────────┬────────┘
         │
         │ (2) Validated Request
         │
         ▼
┌─────────────────┐
│  Build Service  │
│  (Buildpacks)   │
└────────┬────────┘
         │
         │ (3) Container Image
         │
         ▼
┌─────────────────┐
│   Container     │
│   Orchestrator  │
│   (Nomad/K3s)   │
└────────┬────────┘
         │
         │ (4) Deploy
         │
         ▼
┌─────────────────┐
│  Reverse Proxy  │
│  (Traefik)      │
└────────┬────────┘
         │
         │ (5) Public URL
         │
         ▼
┌─────────────────┐
│   myapp         │
│   .backend.im   │
└─────────────────┘
```

### Component Breakdown

| Component | Technology | Reasoning |
|-----------|-----------|-----------|
| **CLI Tool** | Go binary | Cross-platform, single binary, AI-friendly |
| **API Gateway** | Go (Fiber/Gin) | Fast, simple REST API |
| **Build System** | Cloud Native Buildpacks | Auto-detects language, no Dockerfile needed |
| **Container Runtime** | Containerd | Lightweight, OCI-compliant |
| **Orchestrator** | Nomad | Simpler than K8s, powerful enough for production |
| **Reverse Proxy** | Traefik | Auto-discovery, Let's Encrypt, minimal config |
| **Database** | PostgreSQL | User data, deployments, logs metadata |
| **Object Storage** | MinIO | S3-compatible, for build artifacts and logs |
| **Log Aggregation** | Loki | Lightweight, integrates with Traefik |
| **Metrics** | Prometheus | Standard observability |

---

## 3. Detailed Component Design

### 3.1 CLI Tool (`backend-cli`)

**Technology:** Go (compiled to single binary)

**Core Commands:**
```bash
backend-cli init          # Initialize project
backend-cli deploy        # Deploy current directory
backend-cli logs          # Stream logs
backend-cli status        # Check deployment status
backend-cli rollback      # Rollback to previous version
backend-cli env set       # Set environment variables
backend-cli domains add   # Add custom domain
```

**Why Go?**
- Single binary (no dependencies)
- Cross-platform (Windows, macOS, Linux)
- Fast execution
- Easy to distribute (curl script)

**Installation:**
```bash
curl -fsSL https://backend.im/install.sh | sh
```

**Authentication Flow:**
```bash
# First-time setup
$ backend-cli login
→ Opens browser to backend.im/auth
→ Copies token to clipboard
→ Saves to ~/.backend-cli/config.json

# AI tools can use environment variable
$ export BACKEND_CLI_TOKEN=xxx
$ backend-cli deploy
```

### 3.2 API Gateway

**Technology:** Go (Fiber framework)

**Key Endpoints:**
```
POST   /api/v1/auth/login          # Authentication
POST   /api/v1/deployments         # Create deployment
GET    /api/v1/deployments/:id     # Get deployment status
GET    /api/v1/deployments/:id/logs # Stream logs
POST   /api/v1/deployments/:id/rollback
PUT    /api/v1/apps/:id/env        # Update environment
POST   /api/v1/apps/:id/scale      # Scale instances
```

**Authentication:**
- JWT tokens with 30-day expiry
- API keys for CI/CD
- OAuth2 for GitHub/Google login

**Rate Limiting:**
- Token bucket algorithm
- 100 req/minute for free tier
- Per-user and per-IP limits

**Architecture:**
```go
type DeploymentRequest struct {
    AppName     string            `json:"app_name"`
    Runtime     string            `json:"runtime"`      // node, python, go, etc.
    Port        int               `json:"port"`
    Env         map[string]string `json:"env"`
    SourceURL   string            `json:"source_url"`   // Pre-signed S3 URL
    BuildCmd    string            `json:"build_cmd"`    // Optional
    StartCmd    string            `json:"start_cmd"`    // Optional
}

type Deployment struct {
    ID          string    `json:"id"`
    AppID       string    `json:"app_id"`
    Status      string    `json:"status"`  // building, deploying, live, failed
    URL         string    `json:"url"`
    CreatedAt   time.Time `json:"created_at"`
    BuildLogs   string    `json:"build_logs_url"`
}
```

### 3.3 Build Service

**Technology:** Cloud Native Buildpacks (Paketo)

**Why Buildpacks?**
- Auto-detects runtime (Node.js, Python, Go, Ruby, Java)
- No Dockerfile required
- Reproducible builds
- Security patches automatically applied
- Caching for fast rebuilds

**Build Flow:**
```bash
# Pack CLI (buildpacks implementation)
pack build myapp:v1 \
  --builder paketobuildpacks/builder:base \
  --path /tmp/user-code

# Auto-detects package.json → Node.js buildpack
# Auto-detects requirements.txt → Python buildpack
# Auto-detects go.mod → Go buildpack
```

**Optimization:**
- Build cache in MinIO
- Parallel builds (worker pool)
- Timeout: 10 minutes max
- Build logs streamed to user

### 3.4 Container Orchestrator

**Technology:** HashiCorp Nomad

**Why Nomad over Kubernetes?**
| Feature | Nomad | Kubernetes |
|---------|-------|------------|
| Setup Complexity | ⭐ (Single binary) | ⭐⭐⭐⭐⭐ (Many components) |
| Learning Curve | ⭐⭐ | ⭐⭐⭐⭐⭐ |
| Resource Usage | ~100MB RAM | ~2GB RAM |
| Multi-runtime | Native (Docker, exec, Java) | Docker-focused |
| Cost | Free | Free (but needs more resources) |

**Nomad Job Template:**
```hcl
job "myapp-v1" {
  datacenters = ["dc1"]
  type        = "service"

  group "app" {
    count = 1

    network {
      port "http" {
        to = 3000
      }
    }

    service {
      name = "myapp"
      port = "http"
      tags = [
        "traefik.enable=true",
        "traefik.http.routers.myapp.rule=Host(`myapp.backend.im`)"
      ]
      
      check {
        type     = "http"
        path     = "/health"
        interval = "10s"
        timeout  = "2s"
      }
    }

    task "web" {
      driver = "docker"

      config {
        image = "registry.backend.im/myapp:v1"
        ports = ["http"]
      }

      env {
        PORT = "${NOMAD_PORT_http}"
      }

      resources {
        cpu    = 256  # MHz
        memory = 256  # MB
      }
    }
  }
}
```

**Auto-scaling:**
```hcl
scaling {
  enabled = true
  min     = 1
  max     = 5
  
  policy {
    cooldown = "1m"
    
    check "cpu" {
      source = "prometheus"
      query  = "avg(cpu_usage)"
      
      strategy "target-value" {
        target = 70
      }
    }
  }
}
```

### 3.5 Reverse Proxy & TLS

**Technology:** Traefik

**Why Traefik?**
- Auto-discovers services from Nomad
- Automatic Let's Encrypt certificates
- WebSocket support
- Minimal configuration

**Configuration:**
```yaml
# traefik.yml
entryPoints:
  web:
    address: ":80"
    http:
      redirections:
        entryPoint:
          to: websecure
          scheme: https
  
  websecure:
    address: ":443"

providers:
  nomad:
    endpoint:
      address: "http://nomad:4646"
    exposedByDefault: false

certificatesResolvers:
  letsencrypt:
    acme:
      email: admin@backend.im
      storage: /acme/acme.json
      httpChallenge:
        entryPoint: web
```

**URL Pattern:**
- `<app-name>.backend.im` → Auto-provisioned
- Custom domains via DNS verification

### 3.6 Logging & Observability

**Stack:**
- **Logs:** Loki (lightweight, S3-backed)
- **Metrics:** Prometheus (resource usage, request rates)
- **Traces:** Tempo (optional, for distributed tracing)
- **Dashboards:** Grafana

**Log Flow:**
```
Container stdout/stderr
    ↓
Promtail (agent on each node)
    ↓
Loki (aggregation)
    ↓
API Gateway (query endpoint)
    ↓
CLI streams to developer
```

**Metrics Collected:**
- CPU, Memory, Network per app
- Request rate, latency, errors
- Build times
- Deployment success rate

---

## 4. Deployment Sequence Diagram

```
Developer          CLI              API Gateway       Build Service      Nomad           Traefik
    |               |                    |                  |               |               |
    |--deploy cmd-->|                    |                  |               |               |
    |               |--tar & upload----->|                  |               |               |
    |               |<--upload URL-------|                  |               |               |
    |               |--POST /deploy----->|                  |               |               |
    |               |                    |--trigger build-->|               |               |
    |               |                    |<--build logs-----|               |               |
    |<--stream logs-|<---stream logs-----|                  |               |               |
    |               |                    |<--image ready----|               |               |
    |               |                    |--submit job--------------------->|               |
    |               |                    |                  |               |--register---->|
    |               |                    |                  |               |<--discover----|
    |<--URL ready---|<--deployment ready-|<-----------------job running-----|               |
    |               |                    |                  |               |               |
```

### Step-by-Step Flow

1. **Developer Runs Command**
   ```bash
   $ cd my-nodejs-app
   $ backend-cli deploy
   ```

2. **CLI Preparation**
   - Detects runtime from files (`package.json` → Node.js)
   - Compresses source code (`.tar.gz`)
   - Reads `backend.toml` (optional config)
   - Validates auth token

3. **Upload Source**
   - Requests pre-signed S3 URL from API
   - Uploads tarball to MinIO
   - Returns source URL to API

4. **API Creates Deployment**
   - Generates deployment ID
   - Enqueues build job
   - Returns deployment ID to CLI

5. **Build Service**
   - Downloads source from MinIO
   - Runs buildpack detection
   - Builds container image
   - Pushes to registry
   - Updates deployment status

6. **Orchestration**
   - API submits Nomad job
   - Nomad pulls image
   - Starts container
   - Registers with Consul (service discovery)

7. **Routing**
   - Traefik discovers new service
   - Provisions TLS certificate
   - Routes traffic to container

8. **Notification**
   - API updates deployment status to "live"
   - CLI displays success message
   - Developer visits URL

---

## 5. Configuration & Customization

### `backend.toml` (Optional)

Developers can customize deployment with a config file:

```toml
[app]
name = "myapp"
runtime = "node"

[build]
builder = "paketobuildpacks/builder:base"
command = "npm run build"

[run]
command = "npm start"
port = 3000

[health]
path = "/health"
interval = "10s"

[resources]
cpu = 512      # MHz
memory = 512   # MB
instances = 2  # Replicas

[env]
NODE_ENV = "production"
# Secrets via CLI: backend-cli env set DATABASE_URL=...

[domains]
custom = ["www.example.com", "example.com"]
```

### Environment Variables

```bash
# Set via CLI
backend-cli env set KEY=VALUE

# Or in backend.toml
[env]
API_KEY = "from-file"

# Secrets (encrypted at rest)
backend-cli secret set DB_PASSWORD=xxx
```

---

## 6. Infrastructure Requirements

### Minimal Production Setup

**Single Server (initial MVP):**
- **Provider:** Hetzner, DigitalOcean, or Linode
- **Specs:** 4 vCPU, 8GB RAM, 160GB SSD
- **Cost:** ~$24-40/month
- **Capacity:** ~20-30 small apps

**Components on Single Server:**
- Nomad (server + client)
- Traefik
- PostgreSQL
- MinIO
- Prometheus + Loki + Grafana

**Network:**
```
Internet
   ↓
Traefik (Port 80/443)
   ↓
┌──────────────────────────┐
│  User Apps (Nomad Jobs)  │
│  app1, app2, app3, ...   │
└──────────────────────────┘
```

### Scaling to Multi-Node

**3-Node Cluster:**
- **Control Plane:** 1x server (Nomad server, PostgreSQL, API)
- **Worker Nodes:** 2x servers (Nomad clients, run user apps)
- **Cost:** ~$72-120/month
- **Capacity:** ~100-150 small apps

**Tools for Cluster:**
- **Provisioning:** Terraform
- **Config Management:** Ansible
- **Monitoring:** Prometheus + Grafana
- **Backups:** Restic → S3

---

## 7. Developer Experience (DX)

### First-Time Setup (< 2 minutes)

```bash
# Install CLI
curl -fsSL https://backend.im/install.sh | sh

# Login (opens browser)
backend-cli login

# Deploy
cd my-app
backend-cli deploy

# Output:
# 🔨 Building...
# 📦 Detected: Node.js 20
# 🚀 Deploying...
# ✅ Live at: https://my-app-abc123.backend.im
```

### AI Tool Integration

**Claude CLI Example:**
```bash
# In Cursor/Claude chat:
User: "Deploy this to backend.im"

AI: I'll deploy this for you.
[runs: backend-cli deploy --name myapp --port 3000]

Output: ✅ Deployed to https://myapp.backend.im
```

**Why AI-Friendly?**
- Simple command structure
- Predictable output format (JSON optional)
- Clear error messages
- Minimal required parameters

### Troubleshooting Flow

```bash
# View logs
backend-cli logs --tail 100 --follow

# Check status
backend-cli status

# SSH into container (debugging)
backend-cli exec -- /bin/sh

# Rollback
backend-cli rollback

# Scale
backend-cli scale --replicas 3
```

---

## 8. Security Considerations

### Authentication & Authorization
- **JWT Tokens:** 30-day expiry, refresh tokens for CLI
- **API Keys:** For CI/CD, scoped permissions
- **MFA:** Optional 2FA for accounts
- **RBAC:** Team/organization support

### Network Security
- **TLS Everywhere:** Traefik handles Let's Encrypt
- **Container Isolation:** Each app in separate network namespace
- **Secrets Management:** Encrypted env vars (age/sops)
- **Rate Limiting:** Per-user and per-app

### Build Security
- **Dependency Scanning:** Trivy scans container images
- **Vulnerability Alerts:** Email on CVEs
- **Read-Only Filesystems:** Containers run with minimal permissions
- **Network Policies:** Apps can't reach internal services

### Compliance
- **Logs Retention:** 30 days (configurable)
- **Data Encryption:** At rest (PostgreSQL, MinIO) and in transit (TLS)
- **GDPR:** User data deletion on request
- **Audit Logs:** All API calls logged

---

## 9. Cost Analysis

### Infrastructure Costs (Monthly)

| Tier | Users | Apps | Servers | Cost |
|------|-------|------|---------|------|
| **MVP** | 50 | 30 | 1x 8GB | $40 |
| **Growth** | 500 | 300 | 3x 8GB | $120 |
| **Scale** | 5000 | 3000 | 10x 16GB | $800 |

**Breakdown (Growth Tier):**
- Servers: $120/mo (3x $40)
- Domain: $12/yr
- Backups: Free (Hetzner included)
- Monitoring: Free (self-hosted)
- **Total:** ~$120-130/month

### Revenue Model (Optional)

| Plan | Price | Resources | Apps |
|------|-------|-----------|------|
| **Hobby** | Free | 256MB RAM, 0.25 CPU | 3 |
| **Developer** | $5/mo | 512MB RAM, 0.5 CPU | 10 |
| **Professional** | $25/mo | 2GB RAM, 2 CPU | Unlimited |
| **Team** | $100/mo | 8GB RAM, 8 CPU | Unlimited |

**Profit Margin:** ~70-80% at scale

---

## 10. Implementation Roadmap

### Phase 1: MVP (4-6 weeks)

**Week 1-2: Core Infrastructure**
- ✅ Provision single server (Terraform)
- ✅ Install Nomad, Traefik, PostgreSQL
- ✅ Setup DNS wildcard (*.backend.im)
- ✅ Basic API Gateway (auth, deployments)

**Week 3-4: Build Pipeline**
- ✅ Integrate Buildpacks
- ✅ Build queue (Redis-backed)
- ✅ Image registry (MinIO + Docker Registry)
- ✅ Log streaming

**Week 5-6: CLI Tool**
- ✅ Go CLI with basic commands
- ✅ Auth flow (browser + token)
- ✅ Deploy, logs, status commands
- ✅ Testing & documentation

### Phase 2: Polish (2-3 weeks)

- ✅ Custom domains
- ✅ Environment variables UI
- ✅ Rollback functionality
- ✅ Usage metrics dashboard
- ✅ Error handling & retries

### Phase 3: Scale (Ongoing)

- 🚀 Multi-node clustering
- 🚀 Auto-scaling
- 🚀 Database replication
- 🚀 Advanced monitoring
- 🚀 CI/CD integrations (GitHub Actions)

---

## 11. Alternative Approaches Considered

### A. Serverless (AWS Lambda, Cloudflare Workers)

**Pros:**
- No server management
- Auto-scaling
- Pay-per-use

**Cons:**
- ❌ Not open-source (vendor lock-in)
- ❌ Cold starts
- ❌ Complex local testing
- ❌ Costs add up quickly

**Verdict:** ❌ Doesn't meet open-source requirement

### B. Kubernetes (K3s/MicroK8s)

**Pros:**
- Industry standard
- Rich ecosystem
- Powerful features

**Cons:**
- ❌ Steep learning curve
- ❌ Resource-heavy
- ❌ Over-engineered for simple deployments

**Verdict:** ⚠️ Too complex for target audience

### C. Docker Swarm

**Pros:**
- Built into Docker
- Simpler than K8s
- Good for small clusters

**Cons:**
- ⚠️ Less active development
- ⚠️ Smaller ecosystem
- ⚠️ Fewer features than Nomad

**Verdict:** ⚠️ Nomad is more actively developed

### D. Platform-as-a-Service (Heroku, Render)

**Pros:**
- Excellent DX
- Proven model
- Many features

**Cons:**
- ❌ Not open-source
- ❌ Expensive at scale
- ❌ Can't self-host

**Verdict:** ❌ Not open-source, not self-hostable

---

## 12. Risk Mitigation

### Technical Risks

| Risk | Mitigation |
|------|------------|
| **Build failures** | Timeout after 10 min, detailed logs, retry logic |
| **Server downtime** | Health checks, auto-restart, monitoring alerts |
| **Storage full** | Quota limits, cleanup jobs, monitoring |
| **DDoS attacks** | Cloudflare proxy, rate limiting, WAF |
| **Database failure** | Daily backups, replication in Growth tier |

### Operational Risks

| Risk | Mitigation |
|------|------------|
| **Support load** | Documentation, FAQ, community Discord |
| **Abuse/spam** | Email verification, rate limits, manual review |
| **Cost overruns** | Usage alerts, per-user quotas, auto-scaling limits |
| **Legal issues** | Terms of Service, DMCA policy, privacy policy |

---

## 13. Success Metrics

### Key Performance Indicators (KPIs)

**Developer Experience:**
- Time to first deployment: < 5 minutes
- Build success rate: > 95%
- Deployment time: < 2 minutes
- Uptime: > 99.5%

**Business Metrics:**
- Active users
- Deployments per day
- Retention rate (30-day)
- NPS (Net Promoter Score)

**Technical Metrics:**
- Build time (p50, p95, p99)
- API latency (p50, p95)
- Error rate (< 1%)
- Resource utilization

---

## 14. Conclusion

### Summary

This proposal outlines a complete, production-ready infrastructure for Backend.im using:

✅ **Open-source tools:** Nomad, Traefik, Buildpacks, PostgreSQL, MinIO  
✅ **Simple CLI:** Single binary, AI-friendly commands  
✅ **Fast deployments:** < 2 minutes from command to live URL  
✅ **Cost-efficient:** ~$40/mo for MVP, ~$120/mo for 500 users  
✅ **Minimal config:** Auto-detection, sensible defaults  

### Why This Approach Works

1. **Simplicity First:** Nomad + Traefik is 10x simpler than K8s
2. **Developer-Centric:** Optimized for DX, not infrastructure complexity
3. **AI-Ready:** Simple commands that AI tools can easily construct
4. **Open Source:** All components can be self-hosted and customized
5. **Scalable:** Grows from single server to multi-node cluster

### Next Steps

1. **Prototype:** Build MVP in 6 weeks
2. **Beta:** Invite 50 developers to test
3. **Iterate:** Fix issues, add requested features
4. **Launch:** Public release with documentation
5. **Scale:** Add multi-node support, advanced features

### References

- [Cloud Native Buildpacks](https://buildpacks.io)
- [HashiCorp Nomad](https://www.nomadproject.io)
- [Traefik Proxy](https://traefik.io)
- [Paketo Buildpacks](https://paketo.io)
- [Render.com Architecture](https://render.com/docs) (inspiration)
- [Fly.io Approach](https://fly.io/docs/reference/architecture/) (inspiration)

---

**Document Version:** 1.0  
**Last Updated:** October 25, 2025  
**Contact:** [Your Email]

---

## Appendices

### Appendix A: Sample API Gateway Code

```go
// main.go
package main

import (
    "github.com/gofiber/fiber/v2"
    "github.com/gofiber/fiber/v2/middleware/cors"
    "github.com/gofiber/fiber/v2/middleware/logger"
)

func main() {
    app := fiber.New()
    
    app.Use(logger.New())
    app.Use(cors.New())
    
    // Auth
    app.Post("/api/v1/auth/login", handleLogin)
    
    // Deployments
    api := app.Group("/api/v1", authMiddleware)
    api.Post("/deployments", handleDeploy)
    api.Get("/deployments/:id", handleGetDeployment)
    api.Get("/deployments/:id/logs", handleStreamLogs)
    
    app.Listen(":3000")
}

func handleDeploy(c *fiber.Ctx) error {
    var req DeploymentRequest
    if err := c.BodyParser(&req); err != nil {
        return err
    }
    
    // Enqueue build job
    deployment := enqueueBuild(req)
    
    return c.JSON(deployment)
}
```

### Appendix B: Sample Nomad Job (Generated)

```hcl
job "myapp-20251025-abc123" {
  datacenters = ["dc1"]
  type        = "service"

  group "app" {
    count = 1

    network {
      port "http" {}
    }

    service {
      name = "myapp"
      port = "http"
      tags = [
        "traefik.enable=true",
        "traefik.http.routers.myapp.rule=Host(`myapp.backend.im`)",
        "traefik.http.routers.myapp.tls.certresolver=letsencrypt"
      ]
      
      check {
        type     = "http"
        path     = "/health"
        interval = "10s"
        timeout  = "2s"
      }
    }

    task "web" {
      driver = "docker"

      config {
        image = "registry.backend.im/myapp:20251025-abc123"
        ports = ["http"]
      }

      env {
        PORT        = "${NOMAD_PORT_http}"
        NODE_ENV    = "production"
      }

      template {
        data = <<EOH
{{ range service "database" }}
DATABASE_URL=postgres://{{ .Address }}:{{ .Port }}/myapp
{{ end }}
EOH
        destination = "secrets/app.env"
        env         = true
      }

      resources {
        cpu    = 256
        memory = 512
      }
    }
  }
}
```

### Appendix C: CLI Installation Script

```bash
#!/bin/sh
# install.sh

set -e

OS=$(uname -s | tr '[:upper:]' '[:lower:]')
ARCH=$(uname -m)

if [ "$ARCH" = "x86_64" ]; then
    ARCH="amd64"
elif [ "$ARCH" = "aarch64" ]; then
    ARCH="arm64"
fi

BINARY="backend-cli-${OS}-${ARCH}"
URL="https://releases.backend.im/latest/${BINARY}"

echo "Installing backend-cli for ${OS}/${ARCH}..."

curl -fsSL "$URL" -o /tmp/backend-cli
chmod +x /tmp/backend-cli
sudo mv /tmp/backend-cli /usr/local/bin/backend-cli

echo "✅ Installed successfully!"
echo "Run 'backend-cli login' to get started."
```

---

*End of Document*

