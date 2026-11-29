# Inception — User documentation

Audience: anyone who wants to **use** the stack (visitor, editor, administrator)
without touching its internals. For the developer side, read `DEV_DOC.md`.

---

## 1. What services does the stack provide?

The project runs a complete WordPress website and the services around it, each
in its own container:

| Service | What you get | Where |
|---|---|---|
| **nginx** | The website, over HTTPS with a TLS certificate | `https://avally.42.fr` |
| **wordpress** | The site itself (pages, posts, media, admin panel) | behind nginx |
| **mariadb** | The database storing the site's content | not reachable from outside |
| **redis** (bonus) | Cache that makes pages load faster | internal |
| **adminer** (bonus) | A web interface to browse the database | `http://localhost:8080` |
| **static** (bonus) | A plain static showcase page | `http://localhost:8081` |
| **ftp** (bonus) | File transfer access to the website's files | `ftp://localhost:21` |

Two WordPress accounts exist:

* **administrator** — username defined by `WP_ADMIN_USER` in `srcs/.env`
  (default `chief`), role *Administrator*.
* **second user** — username defined by `WP_USER` (default `editor`), role
  *Editor*.

The subject forbids an administrator name containing `admin` or
`administrator` in any case: keep the personal name set in `.env`.

---

## 2. Start and stop the project

All commands are run **from the root of the repository**, inside the virtual
machine, with your user in the `docker` group.

```sh
make            # or: make up   -> builds the images and starts everything
make ps         # see the state of the containers
make logs       # follow the logs of all services (Ctrl-C to quit)
make stop       # stop the containers (data is kept)
make start      # start them again
make down       # stop and remove the containers and the network
make re         # full rebuild: destroy everything, then build and start
```

First start takes a few minutes (image builds + WordPress installation).
The site is ready when `docker compose ps` shows every service as `running`
and `mariadb` as `healthy`.

---

## 3. Access the website and the administration panel

* Website: **https://avally.42.fr**
* Admin panel: **https://avally.42.fr/wp-admin**

The certificate is self-signed, so the browser warns once: accept the
exception (*Advanced → Proceed*) — this is expected, no certificate authority
issued it.

Log in with the administrator account and the password stored in
`secrets/credentials.txt` (`WP_ADMIN_PASSWORD`).

> The domain must resolve to the VM: add a line to `/etc/hosts` on the machine
> you browse from:
> `127.0.0.1 avally.42.fr` (or the VM's IP address instead of `127.0.0.1`).

---

## 4. Locate and manage credentials

Every password lives in `secrets/`, **never** in the repository's tracked files:

| File | Contains | Used by |
|---|---|---|
| `secrets/db_password.txt` | MariaDB password of the WordPress user | `mariadb`, `wordpress` |
| `secrets/db_root_password.txt` | MariaDB root password | `mariadb` |
| `secrets/credentials.txt` | `WP_ADMIN_PASSWORD=` and `WP_USER_PASSWORD=` | `wordpress` |
| `secrets/ftp_password.txt` | FTP user password | `ftp` |

These files are not stored in git: `make secrets` creates any that are
missing (with a random password) and keeps the existing ones, so a fresh clone
still builds. Docker mounts each file read-only inside the container at
`/run/secrets/<name>`. To see them as the containers see them:

```sh
make show-secrets                 # lists secrets/ and /run/secrets inside mariadb
docker exec mariadb cat /run/secrets/db_password
```

To **change a password**:

1. edit the file in `secrets/` (no spaces, no quotes, one value per line);
2. recreate the container so the new file is mounted:
   ```sh
   docker compose -f srcs/docker-compose.yml --env-file srcs/.env up -d --force-recreate mariadb
   ```
3. for a database password already written into the volume, update the
   database too (see `DEV_DOC.md`, section "Changing credentials").

Other settings (domain, usernames, e-mails, site title) are **not** secret:
they live in `srcs/.env`.

---

## 5. Check that the services are running correctly

```sh
# 1. containers are up and healthy
make ps

# 2. the site answers over HTTPS with TLS 1.2/1.3 only
curl -kIv https://avally.42.fr 2>&1 | grep -E "subject:|TLSv|HTTP/"

# 3. TLS 1.0 and 1.1 must be refused
curl -k --tls-max 1.0 https://avally.42.fr ; echo "exit=$?"   # expected: error

# 4. the database is up and contains WordPress tables
docker exec mariadb mysqladmin -uroot -p"$(cat secrets/db_root_password.txt)" status
docker exec mariadb mysql -uroot -p"$(cat secrets/db_root_password.txt)" \
       -e "SHOW DATABASES; USE wordpress; SHOW TABLES;" 2>/dev/null | head

# 5. WordPress files are in the shared volume
docker exec wordpress ls /var/www/html | head

# 6. bonus services
docker exec redis redis-cli ping                     # PONG
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8081   # 200
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8080   # 200
```

Logs, when something looks wrong:

```sh
docker logs nginx
docker logs wordpress
docker logs mariadb
```

A healthy first start ends with `[wordpress] starting php-fpm` and
`[mariadb] starting mysqld (PID 1)` in the logs.

---

## 6. Everyday operations

| I want to… | Command |
|---|---|
| Update a plugin/theme from the admin panel | works out of the box (`FS_METHOD=direct`) |
| Upload files over FTP | `ftp localhost 21`, user `FTP_USER`, password from `secrets/ftp_password.txt` |
| Browse the database | `http://localhost:8080`, server `mariadb`, user `wp_user` |
| Back up the site | copy `/home/avally/data/` (see `DEV_DOC.md`) |
| Stop everything without losing data | `make down` |
| Start over from scratch | `make fclean && make` — **deletes all site data** |
