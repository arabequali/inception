# ---------------------------------------------------------------------------
# BONUS - Redis object cache for WordPress
# Built from Debian (penultimate stable), no ready-made image.
# ---------------------------------------------------------------------------
FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        redis-server \
        curl \
    && rm -rf /var/lib/apt/lists/*

# WP-CLI installs the Redis object-cache plugin used by the wordpress service.
# (WP-CLI needs no PHP: it ships its own.) `|| true` keeps the bonus
# non-blocking: without network access at build time, the stack still builds.
RUN curl -fsSL -o /tmp/redis-cache.zip \
        https://downloads.wordpress.org/plugin/redis-cache.latest-stable.zip \
    && mkdir -p /opt/wp-cli-plugin \
    && cp /tmp/redis-cache.zip /opt/wp-cli-plugin/redis-cache.zip \
    && rm -f /tmp/redis-cache.zip \
    || true

COPY conf/redis.conf /etc/redis/redis.conf

# Redis listens on the docker network only (it is never published on the host).
EXPOSE 6379

# exec redis-server as PID 1: it handles SIGTERM itself, no wrapper loop.
ENTRYPOINT ["redis-server", "/etc/redis/redis.conf"]
