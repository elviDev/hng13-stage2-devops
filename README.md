# Blue/Green Deployment with Nginx Auto-Failover

This project implements a Blue/Green deployment strategy for Node.js services with automatic failover using Nginx as a reverse proxy.

## Overview

The setup includes:
- **Two identical Node.js services** (Blue and Green) running in separate containers
- **Nginx reverse proxy** that routes traffic and handles automatic failover
- **Health-based failover** with zero downtime when the active service fails
- **Manual toggle** capability between Blue and Green pools

## Architecture

```
Client Request → Nginx (Port 8080)
                   ↓
                   ├→ Blue Service (Primary, Port 8081)
                   └→ Green Service (Backup, Port 8082)
```

## Prerequisites

- Docker
- Docker Compose
- Internet connection (to pull pre-built images)

## Quick Start

1. **Clone this repository**
   ```bash
   git clone <your-repo-url>
   cd <repo-directory>
   ```

2. **Configure environment variables**
   
   Copy `.env.example` to `.env` (or modify the example directly):
   ```bash
   cp .env.example .env
   ```

3. **Start the services**
   ```bash
   docker-compose up -d
   ```

4. **Verify the deployment**
   ```bash
   curl http://localhost:8080/version
   ```

   You should see a response with headers:
   - `X-App-Pool: blue`
   - `X-Release-Id: v1.0.0-blue`

## Environment Variables

The following variables can be configured in `.env`:

| Variable | Description | Example |
|----------|-------------|---------|
| `BLUE_IMAGE` | Docker image for Blue service | `ghcr.io/hngprojects/hng_task_2_devops/hng_task_2_devops:latest` |
| `GREEN_IMAGE` | Docker image for Green service | `ghcr.io/hngprojects/hng_task_2_devops/hng_task_2_devops:latest` |
| `ACTIVE_POOL` | Active service pool (blue or green) | `blue` |
| `RELEASE_ID_BLUE` | Release identifier for Blue | `v1.0.0-blue` |
| `RELEASE_ID_GREEN` | Release identifier for Green | `v1.0.0-green` |
| `PORT` | Internal application port | `3000` |

## Available Endpoints

### Via Nginx (Port 8080)
- `GET http://localhost:8080/version` - Returns version info with pool and release headers
- `GET http://localhost:8080/healthz` - Health check endpoint

### Direct Service Access (for testing/chaos)
- **Blue Service (Port 8081)**
  - `GET http://localhost:8081/version`
  - `GET http://localhost:8081/healthz`
  - `POST http://localhost:8081/chaos/start` - Simulate downtime
  - `POST http://localhost:8081/chaos/stop` - End simulated downtime

- **Green Service (Port 8082)**
  - Same endpoints as Blue

## Testing Failover

### Automatic Failover Test

1. **Check current active pool**
   ```bash
   curl -i http://localhost:8080/version
   ```
   Should show `X-App-Pool: blue`

2. **Trigger chaos on Blue**
   ```bash
   curl -X POST "http://localhost:8081/chaos/start?mode=error"
   ```

3. **Verify automatic failover**
   ```bash
   curl -i http://localhost:8080/version
   ```
   Should now show `X-App-Pool: green` without any 5xx errors

4. **Test continuous requests during failure**
   ```bash
   for i in {1..20}; do
     curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8080/version
     sleep 0.5
   done
   ```
   All responses should be `200`

5. **Stop chaos and verify return to Blue**
   ```bash
   curl -X POST "http://localhost:8081/chaos/stop"
   # Wait a few seconds for Blue to recover
   sleep 5
   curl -i http://localhost:8080/version
   ```

### Manual Pool Toggle

To manually switch the active pool:

1. **Update `.env` file**
   ```bash
   # Change ACTIVE_POOL from blue to green
   ACTIVE_POOL=green
   ```

2. **Restart Nginx**
   ```bash
   docker-compose restart nginx
   ```

3. **Verify the change**
   ```bash
   curl -i http://localhost:8080/version
   ```

## How It Works

### Nginx Configuration

The Nginx configuration uses:
- **Upstream with backup directive**: One service is marked as primary, the other as backup
- **Tight timeouts**: 2-3 second timeouts for fast failure detection
- **Retry policy**: Automatically retries on error, timeout, and 5xx responses
- **Quick failure marking**: `max_fails=1` and `fail_timeout=3s` for rapid failover

### Failover Mechanism

1. **Normal Operation**: All traffic goes to the primary pool (default: Blue)
2. **Failure Detection**: When Blue returns 5xx or times out, Nginx marks it as failed
3. **Automatic Retry**: Within the same client request, Nginx retries with Green (backup)
4. **Client Experience**: Client receives 200 from Green without knowing about Blue's failure
5. **Recovery**: After `fail_timeout` (3s), Nginx tries Blue again

### Zero Downtime

The configuration ensures zero failed requests by:
- Using `proxy_next_upstream` to retry failed requests automatically
- Setting `proxy_next_upstream_tries 2` to allow one retry per request
- Marking the backup server to only receive traffic when primary fails
- Using short timeouts to detect failures quickly (< 3s total)

## Monitoring and Logs

**View logs:**
```bash
# All services
docker-compose logs -f

# Specific service
docker-compose logs -f nginx
docker-compose logs -f app_blue
docker-compose logs -f app_green
```

**Check container status:**
```bash
docker-compose ps
```

**Health checks:**
```bash
# Via Nginx
curl http://localhost:8080/healthz

# Direct to Blue
curl http://localhost:8081/healthz

# Direct to Green
curl http://localhost:8082/healthz
```

## Stopping the Services

```bash
docker-compose down
```

To also remove volumes:
```bash
docker-compose down -v
```

## Troubleshooting

### Services won't start
- Ensure ports 8080, 8081, 8082 are not in use
- Check Docker daemon is running
- Verify internet connectivity to pull images

### Failover not working
- Check Nginx logs: `docker-compose logs nginx`
- Verify chaos mode is active: `curl http://localhost:8081/healthz`
- Ensure both services are running: `docker-compose ps`

### Headers not showing correctly
- Verify you're using `-i` flag with curl to see headers
- Check that the upstream services are returning the headers

## CI/CD Integration

This setup is designed to work with automated CI/CD pipelines:

1. Set environment variables in your CI system
2. Run `docker-compose up -d`
3. Execute health checks and failover tests
4. Validate zero downtime during chaos tests

## License

This is a DevOps internship task for HNG Stage 2.

