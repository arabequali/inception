# ---------------------------------------------------------------------------
# BONUS - FTP server (vsftpd) exposing the WordPress volume
# The user's home is the shared website volume: the same files WordPress
# serves, writable over FTP.
# ---------------------------------------------------------------------------
FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends \
        vsftpd \
        db-util \
    && rm -rf /var/lib/apt/lists/*

COPY conf/vsftpd.conf /etc/vsftpd.conf
COPY tools/setup.sh /usr/local/bin/setup.sh
RUN chmod +x /usr/local/bin/setup.sh

EXPOSE 21 30000-30009

# vsftpd stays in the foreground as PID 1.
ENTRYPOINT ["/usr/local/bin/setup.sh"]
CMD ["vsftpd", "/etc/vsftpd.conf"]
