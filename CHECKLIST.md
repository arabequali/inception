# Inception — subject compliance checklist

Cross-check of every requirement in the subject (v5.4) against this
repository. Use it as the last pass before `make re` and before the defence.

## General guidelines

| Requirement | Where |
|---|---|
| Project done in a virtual machine | Run everything inside the VM (`DEV_DOC.md` §1) |
| All configuration files inside `srcs/` | `srcs/` (except the `secrets/` folder, required at root by the subject) |
| `Makefile` at the root, sets up the whole app through `docker-compose.yml` | `Makefile` |
| `README.md` at the root, in English | `README.md` |

## Mandatory part

| Requirement | Status | Where |
|---|---|---|
| `docker compose` used | ✅ | `srcs/docker-compose.yml` |
| Each image named after its service | ✅ | `image: nginx:inception`, `wordpress:inception`, `mariadb:inception` |
| Each service in a dedicated container | ✅ | one `container_name` per service |
| Built from the penultimate stable of Debian (or Alpine) | ✅ | `FROM debian:bookworm` (bookworm = penultimate before trixie) |
| Own Dockerfile per service | ✅ | `srcs/requirements/*/Dockerfile` |
| Dockerfiles called from `docker-compose.yml` | ✅ | `build: ./requirements/<service>` |
| No ready-made image pulled (except Debian) | ✅ | only `debian:bookworm` as base; WP-CLI is a downloaded phar, Adminer comes from the Debian package |
| NGINX with TLSv1.2 or TLSv1.3 only | ✅ | `nginx/conf/nginx.conf.template` (`ssl_protocols TLSv1.2 TLSv1.3`) |
| WordPress + php-fpm installed and configured, **no nginx** inside | ✅ | `wordpress/Dockerfile` (no nginx package), `conf/www.conf` |
| MariaDB only, **no nginx** | ✅ | `mariadb/Dockerfile` |
| Volume with the WordPress database | ✅ | named volume `mariadb_data` |
| Second volume with the website files | ✅ | named volume `wordpress_data` |
| Named volumes only (no bind mount) for those two | ✅ | `volumes:` with `driver: local` + `driver_opts` (a named volume whose data is stored in `/home/avally/data`) |
| Data ends up in `/home/avally/data` on the host | ✅ | `driver_opts.device: ${DATA_PATH}/...`, `DATA_PATH=/home/avally/data` |
| A docker network between the containers | ✅ | `networks: inception` (bridge) |
| Containers restart on crash | ✅ | `restart: on-failure:5` |
| No `tail -f`, `sleep infinity`, `while true` | ✅ | every entrypoint ends with `exec`; the daemons are PID 1 |
| No `network: host`, no `--link` / `links:` | ✅ | only the `inception` bridge |
| `network` line present in `docker-compose.yml` | ✅ | each service has `networks: [inception]` |
| Two DB users, one administrator, no `admin`/`administrator` in the admin name | ✅ | `wp_user` (DB) + `WP_ADMIN_USER=chief` (no forbidden substring) |
| Domain `avally.42.fr` → local IP | ✅ | `DOMAIN_NAME=avally.42.fr`, `server_name ${DOMAIN_NAME}` |
| No `latest` tag | ✅ | `debian:bookworm`, `image: *:inception` |
| No password in Dockerfiles | ✅ | all passwords come from `/run/secrets/*` |
| Environment variables used | ✅ | `srcs/.env` |
| `.env` file used to store environment variables | ✅ | `srcs/.env`, loaded with `--env-file` |
| Docker secrets recommended / no credentials in git | ✅ | `secrets/` + `secrets/.gitignore` (`*.txt` ignored, verified with `git check-ignore`) |
| NGINX the only entry point, port 443 only | ✅ | `ports: ["443:443"]` on nginx only; nothing published for wordpress/mariadb |
| Directory structure as in the subject | ✅ | `Makefile`, `secrets/`, `srcs/{docker-compose.yml,.env,requirements/{mariadb,nginx,wordpress,bonus}}` |
| `conf/`, `tools/`, `.dockerignore` per service | ✅ | present in each service folder |

## README requirements

| Requirement | Where |
|---|---|
| First line italicised, `This project has been created as part of the 42 curriculum by avally.` | `README.md` line 1 |
| "Description" section (goal + overview) | `README.md` |
| "Instructions" section (build, install, run) | `README.md` |
| "Resources" section: references + how AI was used | `README.md` |
| Project description: Docker + sources, design choices | `README.md` + `PROJECT_DESCRIPTION.md` |
| Comparison VM vs Docker | `README.md`, `PROJECT_DESCRIPTION.md` |
| Comparison secrets vs env variables | idem |
| Comparison Docker network vs host network | idem |
| Comparison Docker volumes vs bind mounts | idem |
| README written in English | ✅ |

## Prerequisites for validation

| Requirement | Where |
|---|---|
| `USER_DOC.md` at the root, Markdown | `USER_DOC.md` — services, start/stop, website + admin panel, credentials, health checks |
| `DEV_DOC.md` at the root, Markdown | `DEV_DOC.md` — setup from scratch, build/launch with Makefile + Compose, container/volume commands, where the data lives |

## Bonus part

| Bonus | Status | Where |
|---|---|---|
| Redis cache for WordPress | ✅ | `srcs/requirements/bonus/redis` + `WP_REDIS_HOST` in the WordPress container |
| FTP server pointing at the WordPress volume | ✅ | `srcs/requirements/bonus/ftp` (vsftpd, home = `/var/www/html`) |
| Static site in a non-PHP language | ✅ | `srcs/requirements/bonus/static` (HTML + CSS, port 8081) |
| Adminer | ✅ | `srcs/requirements/bonus/adminer` (port 8080) |
| Extra service of your choice, justified | ✅ | Redis + Adminer + FTP + static above; justify each one at the defence |

Extra ports are allowed for the bonus only: `8080` (Adminer), `8081` (static
site), `21` + `30000-30009` (FTP passive). The mandatory part still exposes
**443 only**.

## Before submitting

1. ~~Replace the `CHANGEME` placeholders and set the login~~ — **done**: login
   `avally` is set in `srcs/.env` (`LOGIN`, `DOMAIN_NAME`, `WP_URL`,
   `DATA_PATH`) and `secrets/` holds generated passwords.
2. `make re` on a clean VM, then `make ps`: all services `running`,
   `mariadb` `healthy`.
3. `git status --short`: no `secrets/*.txt` in the list.
4. Open `https://avally.42.fr`, log in with `WP_ADMIN_USER` (`avally`) /
   `WP_ADMIN_PASSWORD` (`secrets/credentials.txt`).
