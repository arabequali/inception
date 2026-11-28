# ---------------------------------------------------------------------------
# BONUS - Static showcase site (plain HTML/CSS/JS, no PHP)
# NGINX from Debian, serving only static files on port 80 (bonus port).
# ---------------------------------------------------------------------------
FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        nginx \
        gettext-base \
    && rm -rf /var/lib/apt/lists/*

COPY conf/site.conf /etc/nginx/conf.d/site.conf
COPY site/ /usr/share/nginx/html/
COPY tools/setup.sh /usr/local/bin/setup.sh
RUN chmod +x /usr/local/bin/setup.sh \
    && rm -f /etc/nginx/sites-enabled/default

EXPOSE 80

ENTRYPOINT ["/usr/local/bin/setup.sh"]
CMD ["nginx", "-g", "daemon off;"]
