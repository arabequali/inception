secrets/
=======

This folder holds the confidential values used by the stack through
Docker secrets (see `srcs/docker-compose.yml`, section `secrets:`).

Files required
--------------
db_password.txt        password of the WordPress MariaDB user (MYSQL_USER)
db_root_password.txt   password of the MariaDB root account
credentials.txt        WordPress account passwords, one `KEY=value` per line:
                         WP_ADMIN_PASSWORD=...
                         WP_USER_PASSWORD=...
ftp_password.txt       password of the bonus FTP user (only if the bonus FTP
                       service is enabled)

Rules
-----
* Every *.txt file here is ignored by git (see .gitignore). Only this
  README is tracked. NEVER commit a real password: the subject fails the
  project if credentials are found in the repository.
* `make secrets` creates any missing file with a random password and leaves
  the existing ones untouched, so a fresh clone can build straight away.
  Run it once after cloning; `make` / `make up` also call it.
* The four files currently hold randomly generated passwords (login
  `avally`), safe to use as-is. To rotate one, overwrite the file with a
  single line, then recreate the container that reads it.
* No trailing spaces, no quotes: the value is read byte for byte.
* Docker mounts each file at /run/secrets/<name> inside the container with
  mode 0444 (see `secrets:` + `target:` in the compose file), so the
  password never appears in a Dockerfile, in an image layer, or in
  `docker inspect` environment output.
