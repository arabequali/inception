# Project description

Inception is a small web infrastructure, entirely containerised with Docker
Compose: **NGINX** as the single TLS entry point, **WordPress** running on
**php-fpm**, and **MariaDB** as the database, plus a few bonus services. It is
built for the 42 *Inception* subject (version 5.4): every image is written
from scratch in a Dockerfile, on the penultimate stable Debian (`bookworm`).

The goal of the project is to practise system administration by virtualising
several services, wiring them together over a private Docker network, and
persisting their data in Docker named volumes.

## Services

| Service | Role | Port |
|---|---|---|
| `nginx` | TLSv1.2/1.3 termination, static files, FastCGI to php-fpm | 443 |
| `wordpress` | WordPress + php-fpm 8.2, no web server inside | 9000 (internal) |
| `mariadb` | Database server, two WordPress users | 3306 (internal) |
| `redis` *(bonus)* | Object cache for WordPress | 6379 (internal) |
| `adminer` *(bonus)* | Web UI for the database | 8080 |
| `static` *(bonus)* | Plain HTML/CSS showcase site, no PHP | 8081 |
| `ftp` *(bonus)* | vsftpd serving the WordPress volume | 21, 30000-30009 |

## Main design choices

* **One service, one container, one image**, each image named after its
  service (`nginx:inception`, `wordpress:inception`, ...), built from our own
  Dockerfile. No `latest` tag, no ready-made application image pulled.
* **Each process is PID 1.** Every entrypoint script ends with `exec`, so the
  daemon itself (nginx, php-fpm, mysqld, redis-server, vsftpd) receives
  signals and stops cleanly. There is no `tail -f`, `sleep infinity`,
  `while true` or background daemon hack anywhere.
* **Secrets, not environment variables**, for every password. See the
  comparison below.
* **A dedicated bridge network** (`inception`); `network: host` and `links:`
  are not used. Only 443 (and the bonus ports) are published.
* **Two named volumes** for the persistent data, physically stored on the
  host in `/home/avally/data/`.

## Virtual Machines vs Docker

| | Virtual machine | Docker container |
|---|---|---|
| Kernel | Its own full guest kernel | Shares the host kernel |
| Isolation | Hardware-level (hypervisor) | Namespaces + cgroups (process-level) |
| Size / boot | Gigabytes, tens of seconds | Megabytes, under a second |
| Density | A few per host | Dozens to hundreds |
| Persistence | The whole disk is persistent | Only volumes persist |
| Use here | The subject requires the *project* to be developed inside a VM | The application itself is the set of containers |

A container is not a small VM: it is one isolated process tree. That is why
running a full init system inside a container is discouraged, and why each of
our containers runs exactly one foreground daemon.

## Secrets vs Environment Variables

| | Environment variables (`.env`) | Docker secrets |
|---|---|---|
| What we store | Non-confidential settings: domain, DB name, users | Passwords |
| Visible where | `docker inspect`, `/proc/1/environ`, child processes | A file under `/run/secrets/`, mounted read-only |
| Leak risk | High: printed in `docker inspect`, inherited by every child | Low: only the container that declares the secret gets the file |
| Change without rebuild | Yes | Yes (recreate the container) |

We use both: `srcs/.env` holds everything that is safe to read (domain name,
database name, usernames, e-mails), and `secrets/*.txt` — git-ignored — holds
the passwords, mounted at `/run/secrets/<name>`. No password is written in a
Dockerfile, an image layer, or an environment variable.

## Docker Network vs Host Network

| | Host network (`network: host`) | Docker network (bridge) |
|---|---|---|
| Isolation | None: the container shares the host's stack | Private L2/L3 segment, DNS by service name |
| Port conflicts | Everything binds on the host | Only published ports bind on the host |
| Service discovery | Not needed / manual | `wordpress`, `mariadb`, `redis` resolve by name |
| Security | Database reachable from the host network | Database reachable only by the containers |

`network: host` is forbidden by the subject, and rightly so: with it, MariaDB
would be exposed on the host and the containers would stop being isolated.
We use one user-defined bridge network, `inception`, with automatic DNS.

## Docker Volumes vs Bind Mounts

| | Named volume | Bind mount |
|---|---|---|
| Managed by | Docker (`/var/lib/docker/volumes`) | The user (any host path) |
| Portability | Portable, driver-driven | Tied to the host's filesystem layout |
| Permissions | Initialised from the image, owned by Docker | Whatever the host has, source of UID headaches |
| Backup | `docker run --volumes-from` / tar in a container | Copy the host directory |
| Performance | Fast (native on Linux) | Depends on the host filesystem |

The two persistent storages (`mariadb_data`, `wordpress_data`) are **named
volumes**, as the subject requires — bind mounts are forbidden for them. They
are still Docker volumes, but their local driver is configured with
`driver_opts` so their data physically lands in `/home/avally/data/` on the
host, which makes the persistence easy to demonstrate during the defence.

## Sources included in the project

```
.
├── Makefile                     # builds and runs the whole stack
├── README.md / USER_DOC.md / DEV_DOC.md
├── secrets/                     # git-ignored passwords (Docker secrets)
└── srcs/
    ├── .env                     # non-confidential variables
    ├── docker-compose.yml       # services, network, volumes, secrets
    └── requirements/
        ├── mariadb/             # Dockerfile, conf/, tools/
        ├── nginx/               # Dockerfile, conf/, tools/
        ├── wordpress/           # Dockerfile, conf/, tools/
        └── bonus/
            ├── redis/  adminer/  static/  ftp/
```

Every service folder follows the same layout: `Dockerfile`, a `.dockerignore`,
a `conf/` directory with the service configuration, and a `tools/` directory
with the entrypoint script.
