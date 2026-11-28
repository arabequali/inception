# ---------------------------------------------------------------------------
# NGINX - penultimate stable Debian (bookworm)
# TLSv1.2 / TLSv1.3 only, port 443 only. It is the single entry point.
# ---------------------------------------------------------------------------
FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        nginx \
        openssl \
        gettext-base \
    && rm -rf /var/lib/apt/lists/*

COPY conf/nginx.conf.template /etc/nginx/templates/nginx.conf.template
COPY tools/setup.sh /usr/local/bin/setup.sh
RUN chmod +x /usr/local/bin/setup.sh

EXPOSE 443

# setup.sh: self-signed certificate (first boot), envsubst on the template,
# then exec nginx in the foreground so it is PID 1 and handles signals.
ENTRYPOINT ["/usr/local/bin/setup.sh"]
CMD ["nginx", "-g", "daemon off;"]
