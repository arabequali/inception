# ---------------------------------------------------------------------------
# Inception - top level Makefile
#
#   make install              -> install Docker Engine + Compose plugin on the
#                                VM (Debian/Ubuntu, official Docker repository)
#                                and add your user to the docker group
#   make                      / make up   -> build the images and start the stack
#   make down                 -> stop and remove containers + network
#   make clean                -> down + remove images and volumes (DATA LOSS)
#   make fclean               -> clean + remove the host data directory
#   make re                   -> fclean + up
#   make logs / ps / secrets  -> helpers
#
# The subject requires that this Makefile sets up the whole application,
# i.e. it builds the images through docker-compose.yml.
#
# NOTE: every shell command is written as $$( ... ) and every shell variable
# as $$NAME, so that `make` hands it to /bin/sh untouched (it stays portable
# across make implementations).
# ---------------------------------------------------------------------------

# `docker compose` (plugin) when available, else the standalone `docker-compose`
# (this project only uses portable subcommands: up/down/ps/logs/build/stop).
# Detected at recipe time, not with $(shell): the Makefile must stay readable
# by any make implementation.
COMPOSE = docker compose
SRCS    = ./srcs
ENV     = $(SRCS)/.env

# Default: build everything and run it.
all: up

# ---------------------------------------------------------------------------
# Configuration detected from the host
# ---------------------------------------------------------------------------

# Root of the two named volumes, read from srcs/.env.
DATA_PATH := $$(sed -n 's/^DATA_PATH=//p' $(ENV) 2>/dev/null)

# Distribution and architecture, used to pick the right Docker repository.
DOCKER_ID       := $$(. /etc/os-release 2>/dev/null && echo $$ID)
DOCKER_CODENAME := $$(. /etc/os-release 2>/dev/null && echo $$VERSION_CODENAME)
DOCKER_ARCH     := $$(uname -m | sed 's/x86_64/amd64/; s/aarch64/arm64/; s/armv7l/armhf/')

# `make install` uses sudo: the Docker repository and packages need root.
# Running as root already works too (sudo is then a no-op passthrough).
SUDO = sudo


# ---------------------------------------------------------------------------
# install - Docker Engine + Compose plugin on the VM
#
# Uses the official Docker repository, because it is the only place that ships
# the `docker compose` plugin (the Debian `docker-compose` package is the old
# v1 python binary, which cannot read this project's compose file).
# Requires sudo. Safe to re-run: already-installed parts are skipped.
# ---------------------------------------------------------------------------

install:
	@echo "==> Checking the distribution"
	@if [ ! -r /etc/os-release ]; then \
		echo "ERROR: /etc/os-release not found, cannot detect the distribution"; exit 1; fi
	@if [ "$(DOCKER_ID)" != "debian" ] && [ "$(DOCKER_ID)" != "ubuntu" ]; then \
		echo "ERROR: this target supports Debian/Ubuntu (detected: '$(DOCKER_ID)')"; \
		echo "       install Docker manually, then run 'make'"; exit 1; fi
	@echo "==> Installing Docker Engine + Compose plugin ($(DOCKER_ID) $(DOCKER_CODENAME), $(DOCKER_ARCH))"
	@echo "==> Installing the tools needed to add the Docker repository"
	-$(SUDO) apt-get update
	$(SUDO) apt-get install -y --no-install-recommends ca-certificates curl gnupg make git
	@echo "==> Adding the Docker GPG key"
	@$(SUDO) install -m 0755 -d /etc/apt/keyrings
	@# The key is written to a temp file first: `cmd | gpg --dearmor -o file`
	@# hides gpg's real error (the exit status is the last command's).
	@$(SUDO) rm -f /etc/apt/keyrings/docker.asc /etc/apt/keyrings/docker.gpg /tmp/docker.gpg
	@if $(SUDO) curl -fsSL https://download.docker.com/linux/$(DOCKER_ID)/gpg -o /tmp/docker.gpg; then \
		echo "   key downloaded ($(DOCKER_ARCH), $(DOCKER_ID))"; \
	else \
		echo "ERROR: could not download the Docker GPG key"; exit 1; fi
	@echo "   fingerprint:"
	@$(SUDO) gpg --show-keys --with-fingerprint /tmp/docker.gpg 2>&1 | sed -n '1,3p'
	@if $(SUDO) gpg --show-keys --with-fingerprint /tmp/docker.gpg 2>&1 \
			| grep -q "9DC8 5822 9FC7 DD38 854A  E2D8 8D81 803C 0EBF CD88"; then \
		echo "   keyring OK (Docker official key)"; \
		$(SUDO) cp /tmp/docker.gpg /etc/apt/keyrings/docker.asc; \
	else \
		echo "ERROR: /tmp/docker.gpg does not contain Docker's official key."; \
		echo "       The download is being altered (proxy, mirror, captive portal)."; \
		exit 1; fi
	@$(SUDO) chmod a+r /etc/apt/keyrings/docker.asc
	@# Older apt (<= 2.4, e.g. Ubuntu 22.04) cannot read an ASCII-armored key
	@# in signed-by: it must be the dearmored binary keyring.
	@if ! $(SUDO) gpg --dearmor --yes -o /etc/apt/keyrings/docker.asc.tmp /etc/apt/keyrings/docker.asc 2>/dev/null; then \
		echo "ERROR: could not dearmor the keyring"; exit 1; fi
	@$(SUDO) mv /etc/apt/keyrings/docker.asc.tmp /etc/apt/keyrings/docker.asc
	@$(SUDO) chmod a+r /etc/apt/keyrings/docker.asc
	@echo "   keyring written to /etc/apt/keyrings/docker.asc"
	@echo "Adding the Docker apt repository"
	@$(SUDO) rm -f /etc/apt/sources.list.d/docker.list
	@echo "deb [signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$(DOCKER_ID) $(DOCKER_CODENAME) stable" \
		| $(SUDO) tee /etc/apt/sources.list.d/docker.list > /dev/null
	@$(SUDO) cat /etc/apt/sources.list.d/docker.list
	@echo "==> Refreshing the package lists"
	@$(SUDO) apt-get update 2>&1 | tee /tmp/inception-apt.log | tail -3 || true
	@if ! grep -q "NO_PUBKEY\|not signed\|unsupported filetype" /tmp/inception-apt.log; then \
		echo "Docker repository signature verified"; \
	else \
		echo "WARNING: apt still cannot verify the Docker repository."; \
		echo "         Cleaning the apt lists and the keyring, then retrying once..."; \
		$(SUDO) rm -rf /var/lib/apt/lists/download.docker.com* \
			/var/lib/apt/lists/partial/download.docker.com*; \
		$(SUDO) rm -f /etc/apt/keyrings/docker.asc /etc/apt/keyrings/docker.gpg; \
		$(SUDO) curl -fsSL https://download.docker.com/linux/$(DOCKER_ID)/gpg \
			| $(SUDO) gpg --dearmor --yes -o /etc/apt/keyrings/docker.asc; \
		$(SUDO) chmod a+r /etc/apt/keyrings/docker.asc; \
		$(SUDO) apt-get update 2>&1 | tee /tmp/inception-apt.log | tail -3 || true; \
		if ! grep -q "NO_PUBKEY\|not signed\|unsupported filetype" /tmp/inception-apt.log; then \
			echo "Docker repository signature verified (after retry)"; \
		else \
			echo "WARNING: apt still rejects the Docker repository."; \
			echo "         Using the Ubuntu/Debian Docker packages instead."; \
			echo "1" > /tmp/inception-no-docker-repo; \
		fi; \
	fi
	@echo "==> Installing the packages"
	@if [ -f /tmp/inception-no-docker-repo ]; then \
		echo "   using the distribution's docker.io (the Docker repo is unusable here)"; \
		$(SUDO) apt-get install -y --no-install-recommends docker.io; \
	else \
		$(SUDO) apt-get install -y --no-install-recommends \
			docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin; \
	fi
	@# The compose *plugin* package is not in every Ubuntu release: install it
	@# only if it is available, otherwise `make` falls back to `docker-compose`.
	@if apt-cache show docker-compose-plugin > /dev/null 2>&1; then \
		$(SUDO) apt-get install -y --no-install-recommends docker-compose-plugin; \
	elif apt-cache show docker-compose-v2 > /dev/null 2>&1; then \
		$(SUDO) apt-get install -y --no-install-recommends docker-compose-v2; \
	else \
		echo "   docker compose plugin not in the apt repositories: using docker-compose"; \
		$(SUDO) apt-get install -y --no-install-recommends docker-compose; \
	fi
	@if apt-cache show docker-buildx-plugin > /dev/null 2>&1; then \
		$(SUDO) apt-get install -y --no-install-recommends docker-buildx-plugin; fi
	@echo "==> Enabling the docker service"
	@$(SUDO) systemctl enable --now docker
	@echo "==> Adding $(USER) to the docker group"
	@if id -nG "$(USER)" 2>/dev/null | grep -qw docker; then \
		echo "already a member of the docker group"; \
	else \
		$(SUDO) usermod -aG docker "$(USER)" && echo "added: log out and back in to use docker without sudo"; \
	fi
	@echo
	@echo "==> Installed:"
	@docker --version
	@(docker compose version 2>/dev/null || docker-compose version 2>/dev/null \
		|| echo "WARNING: no compose command found")
	@echo
	@echo "Next: log out and back in (or run 'newgrp docker'), then 'make'."

# ---------------------------------------------------------------------------
# Build / run
# ---------------------------------------------------------------------------

# The two named volumes are backed by $(DATA_PATH)/{mariadb,wordpress}.
# Docker refuses to create a missing bind source, so we create it first.
# Every docker compose call goes through COMPOSE_CMD: the plugin
# (`docker compose`) when available, the standalone `docker-compose` binary
# otherwise. Only portable subcommands are used (up/down/ps/logs/build/stop/
# start/restart), so both work. Resolved once, when the target runs.
COMPOSE_CMD = $$(if docker compose version >/dev/null 2>&1; then echo docker compose; \
	elif command -v docker-compose >/dev/null 2>&1; then echo docker-compose; \
	else echo docker compose; fi)

# The four secret files are git-ignored (a password in the repository fails the
# project), so a fresh clone has none. This target creates the missing ones
# with random passwords and leaves the existing ones untouched.
# No secret is ever written into a Dockerfile, an image or an env variable:
# docker-compose mounts each file at /run/secrets/<name>.
secrets:
	@mkdir -p ./secrets
	@gen() { \
		if command -v openssl >/dev/null 2>&1; then \
			openssl rand -hex 24; \
		elif command -v python3 >/dev/null 2>&1; then \
			python3 -c "import secrets;print(secrets.token_urlsafe(24))"; \
		else \
			head -c 32 /dev/urandom | base64 | tr -d '\n=+/'; echo; \
		fi; \
	}; \
	for f in db_password db_root_password ftp_password; do \
		if [ -s "./secrets/$$f.txt" ]; then \
			echo "   secrets/$$f.txt exists, kept"; \
		else \
			gen > "./secrets/$$f.txt"; \
			echo "   secrets/$$f.txt generated"; \
		fi; \
	done; \
	if [ -s ./secrets/credentials.txt ]; then \
		echo "   secrets/credentials.txt exists, kept"; \
	else \
		printf 'WP_ADMIN_PASSWORD=%s\nWP_USER_PASSWORD=%s\n' "$$(gen)" "$$(gen)" \
			> ./secrets/credentials.txt; \
		echo "   secrets/credentials.txt generated"; \
	fi
	@chmod 600 ./secrets/*.txt
	@echo "Secrets ready in ./secrets (git-ignored). Passwords: ./secrets/credentials.txt"

directories:
	@echo "Using data path: $(DATA_PATH)"
	@mkdir -p "$(DATA_PATH)/mariadb" "$(DATA_PATH)/wordpress"
	@echo "Data directories ready: $(DATA_PATH)"

up: secrets directories
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) up -d --build
	@echo "--> https://$$(sed -n 's/^DOMAIN_NAME=//p' $(ENV))"
	@echo "--> bonus: http://localhost:8080 (adminer), http://localhost:8081 (static)"

build: secrets directories
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) build

down:
	@echo "Stopping and removing the containers and the network"
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) down

stop:
	@echo "Stopping the containers (data is kept)"
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) stop

start:
	@echo "Starting the containers"
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) start

restart:
	@echo "Restarting the containers"
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) restart

# Removes containers, network, images AND volumes (all data is lost).
clean:
	@echo "Removing containers, network, images and volumes (DATA LOSS)"
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) down -v --rmi all --remove-orphans

# Also removes the host data directory.
fclean: clean
	@if [ -n "$(DATA_PATH)" ] && [ -d "$(DATA_PATH)" ]; then \
		echo "Removing $(DATA_PATH)"; rm -rf "$(DATA_PATH)"; fi

re: fclean up

# ---- helpers ---------------------------------------------------------------
ps:
	@echo "State of the services"
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) ps

logs:
	@echo "Following the logs of every service (Ctrl-C to quit)"
	$(COMPOSE_CMD) -f $(SRCS)/docker-compose.yml --env-file $(ENV) logs -f

# Show every secret as Docker exposes it to a container (files, not env vars).
show-secrets:
	@echo "--- secrets/ (git-ignored) ---"
	@ls -l ./secrets
	@echo "--- mounted inside mariadb ---"
	@docker exec mariadb ls -l /run/secrets 2>/dev/null || true

.PHONY: all install secrets directories up build down stop start restart clean fclean re ps logs show-secrets
