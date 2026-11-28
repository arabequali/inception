# ---------------------------------------------------------------------------
# WordPress + php-fpm - penultimate stable Debian (bookworm)
#
# WordPress + php-fpm.
# NO web server inside: NGINX is the only entry point and proxies to our
# php-fpm pool on port 9000.
# ---------------------------------------------------------------------------
FROM debian:bookworm

# `wordpress` is the Debian package of WordPress (pinned by the distribution,
# so no `latest` tag); it brings the sources in /usr/share/wordpress.
RUN apt-get update && apt-get install -y --no-install-recommends \
        wordpress \
        php8.2-fpm \
        php8.2-mysql \
        php8.2-curl \
        php8.2-gd \
        php8.2-intl \
        php8.2-mbstring \
        php8.2-xml \
        php8.2-zip \
        ca-certificates \
        curl \
        mariadb-client \
        gettext-base \
        gosu \
    && rm -rf /var/lib/apt/lists/*

# WP-CLI: used by the entrypoint to install WordPress non-interactively.
RUN curl -fsSL -o /usr/local/bin/wp \
        https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar \
    && chmod +x /usr/local/bin/wp \
    && wp --info --allow-root >/dev/null 2>&1 || true

# php-fpm pool: listen on 0.0.0.0:9000 so nginx (another container) can reach it
COPY conf/www.conf /etc/php/8.2/fpm/pool.d/www.conf
COPY conf/php.ini /etc/php/8.2/fpm/conf.d/99-inception.ini

COPY tools/setup.sh /usr/local/bin/setup.sh
RUN chmod +x /usr/local/bin/setup.sh

# The object-cache plugin, fetched at build time by the redis image, is
# handed over through a shared location so `wp plugin install` stays offline.
COPY --from=redis:inception /opt/wp-cli-plugin/ /opt/wp-cli-plugin/

WORKDIR /var/www/html

VOLUME ["/var/www/html"]

EXPOSE 9000

ENTRYPOINT ["/usr/local/bin/setup.sh"]
CMD ["php-fpm8.2", "--nodaemonize"]
