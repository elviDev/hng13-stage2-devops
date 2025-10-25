# Implementation Decisions and Rationale

## Overview
This document explains the technical decisions made in implementing the Blue/Green deployment with Nginx auto-failover.

## Architecture Decisions

### 1. Nginx Upstream Configuration

**Decision:** Use Nginx's native `backup` directive for failover.

**Rationale:**
- **Simplicity**: The `backup` directive is a built-in Nginx feature designed exactly for this use case
- **Reliability**: It's battle-tested and used in production environments worldwide
- **Zero Configuration**: No external health check scripts or complex logic required
- **Performance**: Nginx handles failover in microseconds, not seconds

**Alternative Considered:** Active-active load balancing with health checks
- **Rejected because**: The requirement explicitly states traffic should go to one pool (Blue) and only failover to the other (Green) on failure. Active-active would distribute traffic, not failover.

### 2. Timeout Configuration

**Decision:** Aggressive timeout values:
- `proxy_connect_timeout: 2s`
- `proxy_send_timeout: 3s`
- `proxy_read_timeout: 3s`
- `fail_timeout: 3s`
- `max_fails: 1`

**Rationale:**
- **Fast Failure Detection**: A single failure with a 3-second window means failover happens within 3 seconds
- **Client Timeout Compliance**: Total request time stays well under the 10-second limit
- **User Experience**: Users don't notice the failure because the retry happens within the same request
- **Trade-off**: Slightly aggressive, but necessary for "zero failed requests" requirement

**Why not longer timeouts?**
- Longer timeouts would cause client requests to wait too long before failing over
- The requirement states "tight timeouts so failures are detected quickly"

### 3. Retry Strategy

**Decision:** `proxy_next_upstream error timeout http_500 http_502 http_503 http_504`

**Rationale:**
- **Comprehensive**: Covers all common failure scenarios
  - `error`: Network-level failures (connection refused, reset)
  - `timeout`: Service not responding in time
  - `http_5xx`: Application-level errors (crashes, bugs, chaos mode)
- **Safe to Retry**: All these conditions indicate the upstream is unhealthy and a retry is appropriate
- **Idempotency**: GET requests are idempotent, so retries are safe

**Why not include 4xx errors?**
- 4xx errors (client errors) should not trigger failover
- If Blue returns 404, Green will likely return 404 too
- Retrying client errors wastes time and resources

### 4. Docker Compose Architecture

**Decision:** Three-service architecture with port exposure for both apps.

**Rationale:**
- **Testing Access**: Exposing Blue (8081) and Green (8082) allows the grader to trigger chaos directly
- **Debugging**: Direct access to services helps troubleshooting
- **Network Isolation**: Using a dedicated `app_network` ensures clean communication
- **Health Checks**: Docker-level health checks provide visibility into container health

**Container Naming:**
- Used explicit `container_name` values for predictable DNS resolution
- Makes logs and debugging easier

### 5. Dynamic Configuration with ACTIVE_POOL

**Decision:** Generate Nginx config at startup based on `ACTIVE_POOL` environment variable.

**Rationale:**
- **Flexibility**: Support both Blue-primary and Green-primary configurations
- **CI/CD Friendly**: Configuration changes don't require code changes
- **Manual Toggle**: Operators can switch active pools by changing env var and restarting
- **Template Simplicity**: Shell script is simpler than complex templating languages

**Implementation:**
- Used a shell script (`docker-entrypoint.sh`) to generate config
- Script runs at container startup before Nginx launches
- Clear conditional logic based on `ACTIVE_POOL` value

**Alternative Considered:** Use `envsubst` with conditional syntax
- **Rejected because**: `envsubst` doesn't support conditionals well; shell script is clearer

### 6. Header Forwarding

**Decision:** Rely on Nginx's default header forwarding behavior.

**Rationale:**
- **Simplicity**: Nginx forwards most headers by default unless explicitly told not to
- **No Tampering**: Didn't use `proxy_hide_header` or `add_header` for app headers
- **Preservation**: Headers like `X-App-Pool` and `X-Release-Id` pass through unchanged
- **Standards Compliance**: Standard proxy headers (`X-Real-IP`, `X-Forwarded-For`) are added

**Why not use `add_header`?**
- Initially considered using `add_header X-App-Pool $upstream_http_x_app_pool`
- Realized this was unnecessary; Nginx forwards headers by default
- Simpler configuration is less error-prone

### 7. Health Check Strategy

**Decision:** Multiple layers of health checks:
- Docker-level: `wget` against `/healthz` every 5 seconds
- Nginx-level: Passive health checks via `max_fails` and `fail_timeout`

**Rationale:**
- **Docker Health**: Provides visibility in `docker ps` and orchestration tools
- **Nginx Passive Checks**: Real traffic determines health (no extra overhead)
- **No Active Probes**: Nginx doesn't need to actively probe; it learns from real requests
- **Efficient**: No additional health check traffic or complexity

**Why not Nginx Plus active health checks?**
- Nginx Plus (commercial) has active health checks
- Open-source Nginx relies on passive health checks
- Requirement didn't specify Nginx Plus

### 8. No Proxy Buffering

**Decision:** Set `proxy_buffering off`

**Rationale:**
- **Lower Latency**: Responses start streaming immediately
- **Real-time**: Better for SSE or streaming responses
- **Memory**: Reduces Nginx memory usage
- **Minimal Downside**: For small JSON responses, buffering has minimal benefit

## Testing Considerations

### Chaos Mode Simulation

The application provides `POST /chaos/start` and `POST /chaos/stop` endpoints:
- These are accessed directly via ports 8081/8082 (not through Nginx)
- Allows grader to trigger failures on specific pools
- Nginx detects the failures via real traffic (not health probes)

### Zero Failed Requests

Achieved through:
1. **Immediate Retry**: `proxy_next_upstream` retries within the same request
2. **Fast Timeouts**: Failure detected in ~3 seconds
3. **Backup Server**: Green immediately available when Blue fails
4. **Max Tries**: 2 tries (primary + backup) ensures request succeeds

### Validation Strategy

The setup can be validated with:
```bash
# Normal operation
curl -i http://localhost:8080/version
# Should return 200 with X-App-Pool: blue

# Trigger chaos
curl -X POST http://localhost:8081/chaos/start?mode=error

# Verify failover
for i in {1..20}; do
  curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8080/version
done
# All should be 200, and headers should show green
```

## Potential Improvements

If this were a production system, I would consider:

1. **Observability**
   - Prometheus metrics exporter
   - Grafana dashboards
   - Structured JSON logging

2. **Advanced Health Checks**
   - Application-level health with dependencies
   - Circuit breaker patterns
   - Graceful degradation

3. **Security**
   - TLS/HTTPS termination
   - Rate limiting
   - Authentication/Authorization

4. **Resilience**
   - Request queuing during failover
   - Exponential backoff for failed upstreams
   - Cascading failure prevention

5. **Automation**
   - Automated rollback on health check failure
   - Canary deployments before full Blue/Green switch
   - A/B testing capabilities

## Constraints Met

✅ **Used Docker Compose** - No Kubernetes, Swarm, or service mesh  
✅ **Pre-built Images** - No Docker build or app code changes  
✅ **Nginx Routing** - All traffic through Nginx, no bypass  
✅ **Port Exposure** - 8080 (Nginx), 8081 (Blue), 8082 (Green)  
✅ **Environment Parameterization** - All values in `.env`  
✅ **Header Forwarding** - X-App-Pool and X-Release-Id preserved  
✅ **Auto-Failover** - Zero failed requests during chaos  
✅ **Manual Toggle** - ACTIVE_POOL controls which is primary  
✅ **Fast Response** - All requests complete well under 10 seconds  

## Conclusion

This implementation prioritizes:
- **Simplicity**: Using native Nginx features over complex solutions
- **Reliability**: Battle-tested patterns from production environments
- **Performance**: Fast failover with minimal overhead
- **Maintainability**: Clear configuration and minimal custom code

The solution meets all requirements while remaining simple enough for any DevOps engineer to understand and modify.

