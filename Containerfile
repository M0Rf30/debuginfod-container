FROM rockylinux/rockylinux:10-ubi-init

LABEL org.opencontainers.image.source="https://github.com/M0Rf30/debuginfod-container"
LABEL org.opencontainers.image.description="debuginfod HTTP server for ELF/DWARF debug artifacts"
LABEL org.opencontainers.image.licenses="MIT"

# Install debuginfod and dependencies
RUN dnf update -y && \
    dnf install -y \
        elfutils-debuginfod \
        ca-certificates \
        wget \
    && dnf clean all \
    && rm -rf /var/cache/dnf

# Create directories and set permissions (debuginfod user already exists)
RUN mkdir -p /srv/artifacts /var/lib/debuginfod /var/cache/debuginfod && \
    chown -R debuginfod:debuginfod \
        /var/lib/debuginfod \
        /var/cache/debuginfod

# Switch to non-root user
USER debuginfod:debuginfod

# Set environment variables
ENV TMPDIR=/var/cache/debuginfod
ENV DEBUGINFOD_URLS=""

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget --no-verbose --tries=1 --spider http://localhost:8002/metrics || exit 1

# Expose the default debuginfod port
EXPOSE 8002

# Use tini-like behavior with proper signal handling in Fedora
ENTRYPOINT ["debuginfod"]

# Default command: scan for ELF/DWARF files, disable source scanning for security
CMD ["debuginfod", \
     "-F", \
     "-d", "/var/lib/debuginfod/index.sqlite", \
     "-p", "8002", \
     "-t", "300", \
     "-g", "86400", \
     "-c", "2", \
     "--disable-source-scan", \
     "/srv/artifacts"]