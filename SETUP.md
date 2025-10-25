# Quick Setup Guide

## Prerequisites
- Docker installed
- Docker Compose installed

## Setup Instructions

### 1. Create Environment File

Create a `.env` file in the project root with the following content:

```env
# Container Images
BLUE_IMAGE=ghcr.io/hngprojects/hng_task_2_devops/hng_task_2_devops:latest
GREEN_IMAGE=ghcr.io/hngprojects/hng_task_2_devops/hng_task_2_devops:latest

# Active Pool (blue or green)
ACTIVE_POOL=blue

# Release IDs
RELEASE_ID_BLUE=v1.0.0-blue
RELEASE_ID_GREEN=v1.0.0-green

# Application Port (default: 3000)
PORT=3000
```

### 2. Make Scripts Executable (Linux/Mac)

```bash
chmod +x docker-entrypoint.sh
chmod +x test-failover.sh
```

### 3. Start Services

```bash
docker-compose up -d
```

### 4. Verify Deployment

```bash
curl http://localhost:8080/version
```

Expected response headers:
- `X-App-Pool: blue`
- `X-Release-Id: v1.0.0-blue`

### 5. Test Failover (Optional)

Run the automated test script:

```bash
./test-failover.sh
```

Or manually test:

```bash
# Trigger chaos on Blue
curl -X POST "http://localhost:8081/chaos/start?mode=error"

# Verify failover to Green
curl -i http://localhost:8080/version
# Should show X-App-Pool: green

# Stop chaos
curl -X POST "http://localhost:8081/chaos/stop"
```

## Troubleshooting

### Ports Already in Use

If you get "port already in use" errors:

```bash
# Check what's using the ports
# Windows:
netstat -ano | findstr ":8080"
netstat -ano | findstr ":8081"
netstat -ano | findstr ":8082"

# Linux/Mac:
lsof -i :8080
lsof -i :8081
lsof -i :8082

# Stop conflicting services or change ports in docker-compose.yml
```

### Services Not Starting

Check logs:

```bash
docker-compose logs -f
```

### Reset Everything

```bash
docker-compose down -v
docker-compose up -d
```

## Configuration

### Change Active Pool

1. Edit `.env`:
   ```
   ACTIVE_POOL=green  # Change from blue to green
   ```

2. Restart Nginx:
   ```bash
   docker-compose restart nginx
   ```

### Custom Release IDs

Edit `.env`:
```
RELEASE_ID_BLUE=v2.0.0-blue-prod
RELEASE_ID_GREEN=v2.0.0-green-staging
```

Then restart services:
```bash
docker-compose up -d
```

## Endpoints

| Service | URL | Purpose |
|---------|-----|---------|
| Nginx Proxy | http://localhost:8080 | Main entry point |
| Blue Direct | http://localhost:8081 | Direct access to Blue |
| Green Direct | http://localhost:8082 | Direct access to Green |

### Available Routes

- `GET /version` - Version info with pool and release headers
- `GET /healthz` - Health check
- `POST /chaos/start?mode=error` - Simulate errors (direct access only)
- `POST /chaos/stop` - Stop chaos mode (direct access only)

## Submission Checklist

For HNG Stage 2 submission:

- [ ] Repository contains:
  - [ ] `docker-compose.yml`
  - [ ] `nginx.conf.template`
  - [ ] `docker-entrypoint.sh`
  - [ ] `README.md`
  - [ ] `DECISION.md`
  - [ ] `.env` file created locally (not committed)
- [ ] Services start successfully with `docker-compose up -d`
- [ ] Blue is active by default
- [ ] Chaos test triggers automatic failover to Green
- [ ] Zero failed requests during failover
- [ ] Headers show correct pool and release ID
- [ ] Part B research document completed

## Support

If you encounter issues:
1. Check the logs: `docker-compose logs -f`
2. Verify all files are present: `ls -la`
3. Ensure Docker daemon is running
4. Check port availability
5. Review README.md for detailed troubleshooting

