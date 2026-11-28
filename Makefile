# ---------------------------------------------------------------------------
# Inception - top level Makefile
#
#   make          / make up   -> build the images and start the stack
#   make down                 -> stop and remove containers + network
#   make clean                -> down + remove images and volumes (DATA LOSS)
#   make fclean               -> clean + remove the host data directory
#   make re                   -> fclean + up
#   make logs / ps / secrets  -> helpers
#
# The subject requires that this Makefile sets up the whole application,
# i.e. it builds the images through docker-compose.yml.
# ---------------------------------------------------------------------------

COMPOSE = docker compose
SRCS    = ./srcs
ENV     = $(SRCS)/.env

# Default: build everything and run it.
all: up

# ---- host data directory ---------------------------------------------------
# The two named volumes are backed by $(DATA_PATH)/{mariadb,wordpress}.
# Docker refuses to create a missing bind source, so we create it first.
# DATA_PATH is read from srcs/.env (falls back to /home/avally/data).
DATA_PATH := $(shell sed -n 's/^DATA_PATH=//p' $(ENV) 2>/dev/null)

$(info Using data path: $(DATA_PATH))

directories:
	@mkdir -p $(DATA_PATH)/mariadb $(DATA_PATH)/wordpress
	@echo "Data directories ready: $(DATA_PATH)"

up: directories
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) up -d --build
	@echo "--> https://$(shell sed -n 's/^DOMAIN_NAME=//p' $(ENV))"
	@echo "--> bonus: http://localhost:8080 (adminer), http://localhost:8081 (static)"

build: directories
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) build

down:
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) down

stop:
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) stop

start:
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) start

restart:
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) restart

# Removes containers, network, images AND volumes (all data is lost).
clean:
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) down -v --rmi all --remove-orphans

# Also removes the host data directory.
fclean: clean
	@if [ -n "$(DATA_PATH)" ] && [ -d "$(DATA_PATH)" ]; then \
		echo "Removing $(DATA_PATH)"; rm -rf "$(DATA_PATH)"; fi

re: fclean up

# ---- helpers ---------------------------------------------------------------
ps:
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) ps

logs:
	$(COMPOSE) -f $(SRCS)/docker-compose.yml --env-file $(ENV) logs -f

# Show every secret as Docker exposes it to a container (files, not env vars).
secrets:
	@echo "--- secrets/ (git-ignored) ---"
	@ls -l ./secrets
	@echo "--- mounted inside mariadb ---"
	@docker exec mariadb ls -l /run/secrets 2>/dev/null || true

.PHONY: all directories up build down stop start restart clean fclean re ps logs secrets
