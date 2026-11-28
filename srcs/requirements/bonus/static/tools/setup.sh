#!/bin/sh
# ---------------------------------------------------------------------------
# Static site entrypoint - Inception bonus
# Renders the page's title from the environment, then exec's nginx as PID 1.
# ---------------------------------------------------------------------------
set -eu

DOMAIN_NAME="${DOMAIN_NAME:-login.42.fr}"

envsubst '${DOMAIN_NAME}' \
    < /usr/share/nginx/html/index.html \
    > /usr/share/nginx/html/.index.rendered.html
mv /usr/share/nginx/html/.index.rendered.html /usr/share/nginx/html/index.html

nginx -t
exec "$@"
