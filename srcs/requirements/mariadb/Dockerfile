# ---------------------------------------------------------------------------
# MariaDB - penultimate stable Debian (bookworm)
# No password here: every credential is injected at runtime from
# /run/secrets/ by the entrypoint.
# ---------------------------------------------------------------------------
FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        mariadb-server \
        mariadb-client \
        gosu \
        gettext-base \
    && rm -rf /var/lib/apt/lists/*

# Our own server configuration (bind 0.0.0.0, no unix_socket root auth, ...)
COPY conf/50-server.cnf /etc/mysql/mariadb.conf.d/50-server.cnf

COPY tools/setup.sh /usr/local/bin/setup.sh
RUN chmod +x /usr/local/bin/setup.sh

# The database itself lives on the named volume.
VOLUME ["/var/lib/mysql"]

EXPOSE 3306

# The entrypoint finishes by exec'ing mysqld as PID 1's replacement:
# no infinite loop, no `tail -f`, no sleeping daemon.
ENTRYPOINT ["/usr/local/bin/setup.sh"]
CMD ["mysqld"]
