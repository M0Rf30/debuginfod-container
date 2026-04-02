# debuginfod Container

[![Docker Image CI](https://github.com/M0Rf30/debuginfod-container/actions/workflows/docker.yml/badge.svg)](https://github.com/M0Rf30/debuginfod-container/actions/workflows/docker.yml)
[![Docker Hub](https://img.shields.io/docker/pulls/m0rf30/debuginfod)](https://hub.docker.com/r/m0rf30/debuginfod)
[![Docker Image Size](https://img.shields.io/docker/image-size/m0rf30/debuginfod/latest)](https://hub.docker.com/r/m0rf30/debuginfod)

A containerized [debuginfod](https://sourceware.org/elfutils/Debuginfod.html) HTTP server for serving ELF/DWARF debug artifacts by build-id.

## What is debuginfod?

debuginfod is part of the elfutils package and provides an HTTP service that indexes ELF binaries, DWARF debuginfo, and source files by their build-id. Debug clients like `gdb`, `perf`, and `eu-stack` can automatically fetch debug symbols from debuginfod servers.

## Features

- 🐳 **Multi-architecture support**: `linux/amd64`, `linux/arm64`
- 🔒 **Security-focused**: Non-root user, minimal Rocky Linux UBI base, source scanning disabled by default
- 📊 **Health checks**: Built-in health endpoint monitoring
- 🔄 **Auto-updates**: Dependabot configuration for base image and GitHub Actions updates
- 🏷️ **Semantic versioning**: Proper Git tag-based versioning with Docker Hub publishing
- 🛡️ **Vulnerability scanning**: Trivy security scanning in CI/CD pipeline

## Quick Start

### Basic Usage

```bash
# Pull and run with default settings
docker run -d \
  --name debuginfod \
  -p 8002:8002 \
  -v /path/to/debug/artifacts:/srv/artifacts:ro \
  -v debuginfod-db:/var/lib/debuginfod \
  m0rf30/debuginfod:latest
```

### Production Deployment with Docker Compose

```yaml
version: '3.8'

services:
  debuginfod:
    image: m0rf30/debuginfod:latest
    container_name: debuginfod
    restart: unless-stopped
    ports:
      - "8002:8002"
    volumes:
      - /opt/debug-artifacts:/srv/artifacts:ro
      - debuginfod-db:/var/lib/debuginfod
      - debuginfod-cache:/var/cache/debuginfod
    environment:
      - DEBUGINFOD_URLS=https://debuginfod.fedoraproject.org/  # Optional: federation
    healthcheck:
      test: ["CMD", "wget", "--no-verbose", "--tries=1", "--spider", "http://localhost:8002/metrics"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 10s

volumes:
  debuginfod-db:
  debuginfod-cache:
```

### Kubernetes Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: debuginfod
spec:
  replicas: 1
  selector:
    matchLabels:
      app: debuginfod
  template:
    metadata:
      labels:
        app: debuginfod
    spec:
      containers:
      - name: debuginfod
        image: m0rf30/debuginfod:latest
        ports:
        - containerPort: 8002
        volumeMounts:
        - name: artifacts
          mountPath: /srv/artifacts
          readOnly: true
        - name: database
          mountPath: /var/lib/debuginfod
        - name: cache
          mountPath: /var/cache/debuginfod
        resources:
          requests:
            memory: "256Mi"
            cpu: "100m"
          limits:
            memory: "1Gi"
            cpu: "500m"
      volumes:
      - name: artifacts
        hostPath:
          path: /opt/debug-artifacts
      - name: database
        persistentVolumeClaim:
          claimName: debuginfod-db-pvc
      - name: cache
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: debuginfod-service
spec:
  selector:
    app: debuginfod
  ports:
  - protocol: TCP
    port: 8002
    targetPort: 8002
  type: ClusterIP
```

## Configuration

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `TMPDIR` | Temporary extraction directory | `/var/cache/debuginfod` |
| `DEBUGINFOD_URLS` | Upstream debuginfod servers for federation | `""` |

### Volumes

| Path | Description | Required |
|------|-------------|----------|
| `/srv/artifacts` | Debug artifacts to scan (mount read-only) | Yes |
| `/var/lib/debuginfod` | SQLite database storage | Yes |
| `/var/cache/debuginfod` | Temporary file extraction | Recommended |

### Default Command Options

The container runs debuginfod with these default options:

- `-F`: Scan for ELF/DWARF files
- `-d /var/lib/debuginfod/index.sqlite`: Database location
- `-p 8002`: Listen on port 8002
- `-t 300`: Rescan interval (5 minutes)
- `-g 86400`: Groom interval (24 hours)
- `-c 2`: Concurrency level
- `--disable-source-scan`: Disable source scanning (security)

### Custom Configuration

Override the default command to customize behavior:

```bash
docker run -d \
  --name debuginfod \
  -p 8002:8002 \
  -v /path/to/rpms:/srv/artifacts:ro \
  -v debuginfod-db:/var/lib/debuginfod \
  m0rf30/debuginfod:latest \
  debuginfod -R -d /var/lib/debuginfod/index.sqlite -p 8002 -t 600 /srv/artifacts
```

## Client Configuration

Configure debug clients to use your debuginfod server:

```bash
# Set the debuginfod server URL
export DEBUGINFOD_URLS="http://your-server:8002/"

# Use with gdb
gdb ./my-binary
(gdb) bt  # Symbols will be automatically fetched

# Use with perf
perf record ./my-binary
perf report  # Source code will be displayed if available
```

## Monitoring

### Health Check

The container includes a health check endpoint:

```bash
curl http://localhost:8002/metrics
```

### Prometheus Metrics

debuginfod exposes Prometheus-compatible metrics at `/metrics`:

- HTTP request counts and timing
- Database statistics
- Scan progress and timing

## Security Considerations

This container implements security best practices:

- ✅ Runs as non-root user (`debuginfod:debuginfod`)
- ✅ Source scanning disabled by default (`--disable-source-scan`)
- ✅ Minimal Alpine Linux base image
- ✅ Regular security scanning with Trivy
- ✅ Read-only artifact volumes recommended

For production deployments:

1. **Use HTTPS reverse proxy** (nginx, Traefik, etc.)
2. **Implement authentication/authorization** if needed
3. **Limit network access** with firewalls
4. **Monitor resource usage** (CPU, memory, disk I/O)
5. **Regular vulnerability scanning** of both container and artifacts

## Development

### Building Locally

```bash
# Build for current architecture
docker build -f Containerfile -t debuginfod:local .

# Multi-arch build (requires buildx)
docker buildx build --platform linux/amd64,linux/arm64 -f Containerfile -t debuginfod:local .
```

### Testing

```bash
# Start a test instance with sample artifacts
docker run --rm -it \
  -p 8002:8002 \
  -v /usr/lib/debug:/srv/artifacts:ro \
  debuginfod:local

# Test the service
curl http://localhost:8002/metrics
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test with the provided examples
5. Submit a pull request

## Automated Updates

This repository uses:

- **Dependabot** for automatic dependency updates
- **GitHub Actions** for automated building and publishing
- **Trivy scanning** for vulnerability detection
- **Multi-architecture builds** for broad compatibility

## License

MIT License. See [LICENSE](LICENSE) for details.

## Links

- [debuginfod Documentation](https://sourceware.org/elfutils/Debuginfod.html)
- [Docker Hub Repository](https://hub.docker.com/r/m0rf30/debuginfod)
- [GitHub Repository](https://github.com/M0Rf30/debuginfod-container)
- [elfutils Project](https://sourceware.org/elfutils/)