# Inception — Developer documentation

Audience: a developer who must set up, build, debug and maintain the stack.
For the user-facing side, read `USER_DOC.md`.

---

## 1. Prerequisites

| Requirement | Why |
|---|---|
| A virtual machine (Debian 12 recommended) | The subject requires it |
| Docker Engine + Compose plugin (`docker compose version` ≥ 2.x) | Build and run the stack |
| `make`, `git` | Build entry point, versioning |
| Your user in the `docker` group | Run docker without `sudo` |
| Ports 443, 8080, 8081, 21, 30000-30009 free | Published ports |

The simplest way (Debian/Ubuntu): let the Makefile install the official
Docker repository, the Engine and the Compose plugin, and add you to the
`docker` group.

```sh
make install                         # sudo is used internally
newgrp docker                        # or log out and back in
```

By hand, if you prefer:

```sh
sudo apt update && sudo apt install -y docker.io docker-compose-plugin make git
sudo usermod -aG docker "$USER"      # then log out and back in
```

`make install` refuses to run on anything but Debian/Ubuntu, and skips what is
already installed (packages, group membership).

It fetches the Docker GPG key to `/tmp/docker.gpg`, prints its fingerprint and
checks that it is Docker's official one
(`9DC8 5822 9FC7 DD38 854A  E2D8 8D81 803C 0EBF CD88`), then installs the
**dearmored** binary keyring — some apt versions cannot read an armored `.asc`
in `signed-by=`, which shows up as `NO_PUBKEY 7EA0A9C3F273FCD8`.

If apt still reports `NO_PUBKEY` for `download.docker.com`, compare the
architecture: `dpkg --print-architecture` must match the `arch=` field of the
repo line (the target writes none, so apt infers it) and the key is the one for
your architecture.

Add the domain to the host file of the VM (and of the machine you browse from):

```sh
echo "127.0.0.1 avally.42.fr" | sudo tee -a /etc/hosts
```

---

## 2. Set up the environment from scratch

### 2.1 Configuration files

```
srcs/.env              non-confidential variables (domain, DB name, users)
secrets/*.txt          passwords, git-ignored, mounted as Docker secrets
```

**`srcs/.env`** — edit at least `LOGIN`, `DOMAIN_NAME`, `WP_URL` and
`DATA_PATH` (they must all use your login). Current values:

```sh
LOGIN=avally
DOMAIN_NAME=avally.42.fr
WP_URL=https://avally.42.fr
DATA_PATH=/home/avally/data
```

**`secrets/`** — the four files are git-ignored, so a fresh clone has none:
`make secrets` creates the missing ones (random, 32 characters, alphanumeric +
`-`/`_` only, so they are safe inside SQL literals and `chpasswd` lines) and
never overwrites an existing file. `make` and `make up` call it first.

To regenerate one by hand, write a single line, no trailing space, no quotes:

```sh
# random, shell-safe password
python3 -c "import secrets;print(secrets.token_urlsafe(24))" > secrets/db_password.txt

# the two WordPress account passwords live in one file
printf 'WP_ADMIN_PASSWORD=%s\nWP_USER_PASSWORD=%s\n' \
    "$(python3 -c 'import secrets;print(secrets.token_urlsafe(20))')" \
    "$(python3 -c 'import secrets;print(secrets.token_urlsafe(20))')" \
    > secrets/credentials.txt
```

If you change `db_password.txt` after the first boot, the database keeps the
old password: update it too (see §5, *Changing credentials*) or start from a
clean volume with `make fclean && make`.

`secrets/*.txt` is ignored by git (`secrets/.gitignore` + root `.gitignore`).
Verify nothing leaks before pushing:

```sh
git status --short        # secrets/*.txt must never appear
```

### 2.2 How the secrets reach the containers

`docker-compose.yml` declares a top-level `secrets:` section pointing at the
files, and each service lists the ones it needs:

```yaml
secrets:
  db_password:
    file: ../secrets/db_password.txt
services:
  mariadb:
    secrets:
      - db_password
```

Docker mounts them read-only at `/run/secrets/db_password`. The entrypoint
scripts read the value with `cat` and use it; it is never exported to the
environment, so it does not appear in `docker inspect`.

---

## 3. Build and launch

```sh
make            # directories + docker compose up -d --build
make build      # build the images only
make up         # build and start
make ps         # state
make logs       # follow all logs
```

What `make up` does, in order:

1. creates `/home/avally/data/{mariadb,wordpress}` (the named volumes'
   backing directories — Docker cannot create a missing `driver_opts` device);
2. `docker compose -f srcs/docker-compose.yml --env-file srcs/.env up -d --build`.

Startup sequence inside the containers:

| Container | Entrypoint does |
|---|---|
| `mariadb` | reads secrets → initialises an empty volume → starts a temporary socket-only server → creates DB, users, grants → shuts it down → `exec mysqld` |
| `wordpress` | copies WordPress sources into the volume → writes `wp-config.php` → waits for MariaDB (40 × 2 s) → `wp core install` + second user → `exec php-fpm8.2` |
| `nginx` | generates the self-signed certificate → `envsubst` the site template → `nginx -t` → `exec nginx` |
| `redis` / `adminer` / `static` / `ftp` | minimal setup, then `exec` the daemon |

Because every script ends with `exec`, **the daemon is PID 1**: `docker stop`
sends SIGTERM straight to it, which is what the subject requires (no
`tail -f`, `sleep infinity` or `while true`).

---

## 4. Managing containers, images, volumes and networks

```sh
# --- containers ---
docker compose -f srcs/docker-compose.yml --env-file srcs/.env ps
docker compose -f srcs/docker-compose.yml --env-file srcs/.env restart wordpress
docker logs -f nginx
docker exec -it wordpress bash          # shell inside a container
docker exec -it mariadb mariadb -uroot -p"$(cat secrets/db_root_password.txt)"

# --- images ---
docker images                            # nginx:inception, wordpress:inception, ...
docker compose ... build --no-cache nginx

# --- volumes ---
docker volume ls                         # mariadb_data, wordpress_data
docker volume inspect mariadb_data       # shows the /home/avally/data device
docker system df

# --- network ---
docker network ls                        # inception
docker network inspect inception         # which container has which IP
```

### Where the data lives, and how it persists

| Volume | Container path | Host path |
|---|---|---|
| `mariadb_data` | `/var/lib/mysql` | `/home/avally/data/mariadb` |
| `wordpress_data` | `/var/www/html` | `/home/avally/data/wordpress` |

They are **Docker named volumes** (`docker volume ls` lists them) whose local
driver is pointed at a host directory with:

```yaml
volumes:
  mariadb_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: ${DATA_PATH}/mariadb
```

So `docker compose down` (without `-v`) keeps everything, and the data can be
inspected from the host:

```sh
sudo ls -l /home/avally/data/mariadb
sudo ls -l /home/avally/data/wordpress/wp-content
```

Backup / restore:

```sh
# database dump
docker exec mariadb mysqldump -uroot -p"$(cat secrets/db_root_password.txt)" --all-databases \
    > backup-$(date +%F).sql

# files
sudo tar czf wordpress-files-$(date +%F).tar.gz -C /home/avally/data wordpress
```

---

## 5. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `bind source path does not exist` | `DATA_PATH` folder missing | `make directories` (or `sudo mkdir -p /home/avally/data/{mariadb,wordpress}`) |
| `wordpress` restarts in a loop | MariaDB not reachable / wrong secret | `docker logs mariadb`; check `secrets/db_password.txt` matches what the DB was created with |
| Browser: `502 Bad Gateway` | php-fpm not up yet | `docker logs wordpress`, wait for "starting php-fpm" |
| Browser: `403`/`404` on the site | volume not populated | `docker exec wordpress ls /var/www/html` |
| Certificate warning | self-signed certificate (expected) | accept it, or replace `inception.crt/key` in `/etc/nginx/ssl` |
| `Error establishing a database connection` | DB name/user mismatch after an `.env` edit | the DB is only created on the first boot: `make fclean && make` |
| Port 443 already in use | host nginx/apache running | `sudo systemctl stop nginx apache2` |

### Changing credentials

A password change requires the database itself to change, not just the file:

```sh
NEW=$(openssl rand -base64 24); printf '%s' "$NEW" > secrets/db_password.txt
docker exec -i mariadb mariadb -uroot -p"$(cat secrets/db_root_password.txt)" <<SQL
ALTER USER 'wp_user'@'%' IDENTIFIED BY '${NEW}';
FLUSH PRIVILEGES;
SQL
docker compose -f srcs/docker-compose.yml --env-file srcs/.env up -d --force-recreate mariadb wordpress
```

---

## 6. Security notes for the defence

* TLS **1.2 and 1.3 only** (`ssl_protocols`), 443 is the only published port of
  the mandatory part.
* No password in any Dockerfile, no password in `.env`: **Docker secrets** only.
* MariaDB and php-fpm are never published on the host; they are reachable only
  inside the `inception` network, by service name.
* `DISALLOW_FILE_EDIT` is set in `wp-config.php`, and `wp-config.php` is
  written with mode `640`, owned by `www-data`.
* The administrator login contains no `admin`/`administrator` substring.

### Known limitations

* The bonus FTP service uses **plain FTP** (no FTPS): acceptable for the bonus
  in a school VM, not for production. Do not publish port 21 on a real host.
* The TLS certificate is self-signed: no CA chain.
* `adminer` and the `static` site are published on the host (bonus ports).
  They are only reachable from the VM's local network.
