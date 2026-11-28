#!/bin/sh
# ---------------------------------------------------------------------------
# MariaDB entrypoint - Inception
#
#  1. reads the root / user passwords from Docker secrets
#  2. prepares /var/lib/mysql (named volume) on first boot only
#  3. starts mysqld temporarily (socket only, --skip-networking) to create the
#     database, the two accounts and their grants
#  4. shuts that temporary server down and exec's the real mysqld as PID 1
#
# Nothing here loops forever: step 4 replaces this shell, so mysqld itself
# becomes PID 1 and receives the signals sent by `docker stop`.
# ---------------------------------------------------------------------------
set -eu

DATA_DIR="/var/lib/mysql"
SOCKET="/run/mysqld/mysqld.sock"
RUNDIR="/run/mysqld"

SECRETS_DIR="${SECRETS_DIR:-/run/secrets}"

DB_NAME="${MYSQL_DATABASE:?MYSQL_DATABASE is not set}"
DB_USER="${MYSQL_USER:?MYSQL_USER is not set}"

log() { printf '[mariadb] %s\n' "$*"; }

# ---- 1. credentials from Docker secrets -----------------------------------
read_secret() {
    file="$SECRETS_DIR/$1"
    if [ ! -r "$file" ]; then
        log "FATAL: secret '$1' not found at $file"
        exit 1
    fi
    # strip only the trailing newline, keep everything else byte for byte
    printf '%s' "$(cat "$file")"
}

ROOT_PASSWORD="$(read_secret db_root_password)"
DB_PASSWORD="$(read_secret db_password)"

# ---- 2. first-boot initialisation of the data directory -------------------
mkdir -p "$RUNDIR" /var/log/mysql
chown -R mysql:mysql "$DATA_DIR" "$RUNDIR" /var/log/mysql

if [ ! -d "$DATA_DIR/mysql" ]; then
    log "empty data directory: initialising system tables"
    mariadb-install-db --user=mysql --datadir="$DATA_DIR" --auth-root-authentication-method=normal >/dev/null
    FIRST_BOOT=1
else
    log "existing data directory found: skipping initialisation"
    FIRST_BOOT=0
fi

# ---- 3. create database, accounts and grants (first boot only) ------------
if [ "$FIRST_BOOT" -eq 1 ]; then
    log "starting temporary server on the unix socket"
    mysqld --user=mysql --datadir="$DATA_DIR" --socket="$SOCKET" \
           --skip-networking --skip-grant-tables=0 &
    TMP_PID=$!

    # wait for the socket to answer (bounded: 30 x 1s)
    i=0
    while ! mariadb-admin --socket="$SOCKET" ping >/dev/null 2>&1; do
        i=$((i + 1))
        if [ "$i" -gt 30 ]; then
            log "FATAL: temporary server did not come up"
            kill "$TMP_PID" 2>/dev/null || true
            exit 1
        fi
        sleep 1
    done

    log "creating database '$DB_NAME', user '$DB_USER' and root grants"
    mariadb --socket="$SOCKET" -uroot <<SQL
ALTER USER 'root'@'localhost' IDENTIFIED BY '${ROOT_PASSWORD}';
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'%';
CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED BY '${ROOT_PASSWORD}';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
SQL

    log "stopping temporary server"
    mariadb-admin --socket="$SOCKET" -uroot -p"$ROOT_PASSWORD" shutdown
    wait "$TMP_PID" 2>/dev/null || true
fi

# ---- 4. hand PID 1 over to mysqld ----------------------------------------
log "starting mysqld (PID 1)"
exec "$@"
