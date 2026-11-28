#!/bin/sh
# ---------------------------------------------------------------------------
# NGINX entrypoint - Inception
#
#  1. generates a self-signed certificate on first boot if none exists
#     (CN = $DOMAIN_NAME, SAN for the domain and localhost)
#  2. renders the site configuration from its template with envsubst
#  3. exec's nginx in the foreground: nginx is PID 1, no wrapper loop
# ---------------------------------------------------------------------------
set -eu

SSL_DIR="/etc/nginx/ssl"
CERT="$SSL_DIR/inception.crt"
KEY="$SSL_DIR/inception.key"

DOMAIN_NAME="${DOMAIN_NAME:?DOMAIN_NAME is not set}"
LOGIN="${LOGIN:-$DOMAIN_NAME}"

log() { printf '[nginx] %s\n' "$*"; }

mkdir -p "$SSL_DIR" /var/log/nginx

# ---- 1. TLS certificate ---------------------------------------------------
if [ ! -s "$CERT" ] || [ ! -s "$KEY" ]; then
    log "no certificate found, generating a self-signed one for ${DOMAIN_NAME}"
    openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
        -keyout "$KEY" -out "$CERT" \
        -subj "/C=FR/ST=IDF/L=Paris/O=42/OU=42Paris/CN=${DOMAIN_NAME}/emailAddress=${LOGIN}@student.42.fr" \
        -addext "subjectAltName=DNS:${DOMAIN_NAME},DNS:localhost,IP:127.0.0.1" \
        2>/dev/null
    chmod 600 "$KEY"
else
    log "existing certificate reused"
fi

# ---- 2. render the configuration -----------------------------------------
# Only the variables we own are substituted: nginx's own $variables are kept.
envsubst '${DOMAIN_NAME}' \
    < /etc/nginx/templates/nginx.conf.template \
    > /etc/nginx/conf.d/inception.conf

# Debian ships a default site on port 80: drop it, port 443 must be the only
# entry point.
rm -f /etc/nginx/sites-enabled/default

nginx -t

# ---- 3. hand PID 1 to nginx ----------------------------------------------
log "starting nginx on https://${DOMAIN_NAME}:443 (TLSv1.2/TLSv1.3 only)"
exec "$@"
