# ---------------------------------------------------------------------------
# BONUS - Adminer, database web interface (no ready-made image)
# PHP built-in server serves Adminer on port 8080.
# ---------------------------------------------------------------------------
FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        adminer \
        php8.2-cli \
        php8.2-mysql \
        php8.2-mbstring \
    && rm -rf /var/lib/apt/lists/*

# Debian ships Adminer in /usr/share/adminer; expose it as the site root.
RUN mkdir -p /var/www/adminer \
    && cp -a /usr/share/adminer/. /var/www/adminer/ \
    && ln -sf /usr/share/adminer/adminer.php /var/www/adminer/index.php

WORKDIR /var/www/adminer

EXPOSE 8080

# The PHP built-in server is a real foreground process: it stays PID 1 and
# handles SIGTERM. No loop, no `tail -f`.
CMD ["php", "-S", "0.0.0.0:8080", "-t", "/var/www/adminer"]
