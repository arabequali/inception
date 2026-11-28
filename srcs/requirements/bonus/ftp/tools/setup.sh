#!/bin/sh
# ---------------------------------------------------------------------------
# FTP entrypoint - Inception bonus
#
#  1. reads the FTP password from Docker secrets
#  2. creates the system user (home = the WordPress volume)
#  3. publishes the container IP for passive mode
#  4. exec's vsftpd as PID 1
# ---------------------------------------------------------------------------
set -eu

SECRETS_DIR="${SECRETS_DIR:-/run/secrets}"
FTP_USER="${FTP_USER:?FTP_USER is not set}"
HOME_DIR="/var/www/html"

log() { printf '[ftp] %s\n' "$*"; }

read_secret() {
    file="$SECRETS_DIR/$1"
    if [ ! -r "$file" ]; then
        log "FATAL: secret '$1' not found at $file"
        exit 1
    fi
    printf '%s' "$(cat "$file")"
}

FTP_PASSWORD="$(read_secret ftp_password)"

# ---- 1/2. the user -------------------------------------------------------
mkdir -p "$HOME_DIR" /var/run/vsftpd/empty
chown -R www-data:www-data "$HOME_DIR" 2>/dev/null || true

if ! id "$FTP_USER" >/dev/null 2>&1; then
    log "creating ftp user '${FTP_USER}' with home ${HOME_DIR}"
    useradd -d "$HOME_DIR" -M -s /usr/sbin/nologin "$FTP_USER"
fi
# Set/refresh the password without it ever appearing in the process list.
printf '%s:%s\n' "$FTP_USER" "$FTP_PASSWORD" | chpasswd
log "password updated for '${FTP_USER}'"

# The user needs write access to the WordPress files (upload over FTP).
usermod -aG www-data "$FTP_USER" || true
chmod -R g+rwX "$HOME_DIR" || true

# ---- 3. passive mode: advertise this container's address -----------------
CONTAINER_IP="$(hostname -i 2>/dev/null | awk '{print $1}')"
if [ -n "${CONTAINER_IP:-}" ]; then
    printf 'pasv_address=%s\n' "$CONTAINER_IP" >> /etc/vsftpd.conf
    log "pasv_address=${CONTAINER_IP}"
fi

# ---- 4. hand PID 1 to vsftpd ---------------------------------------------
log "starting vsftpd on port 21"
exec "$@"
