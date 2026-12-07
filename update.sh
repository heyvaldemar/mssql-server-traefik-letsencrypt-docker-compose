#!/bin/bash
# Unattended update to the latest RELEASED state of this template.
#
# Design, in one paragraph: releases are the update channel. A tag is cut
# only after CI has built the pinned images, booted the full stack, and
# passed the smoke tests — so "update to the
# newest tag" means "update to a combination a machine has already run",
# which is the guarantee a floating `latest` can never give. The script
# refuses to cross a MAJOR template version on its own: majors are
# breaking by definition (an application platform jump, a changed variable
# contract) and their release notes exist to be read by a person.
#
# Run it from cron or a systemd timer for unattended minor/patch updates:
#   17 5 * * *  /opt/mssql-server-traefik-letsencrypt-docker-compose/update.sh >> /var/log/mssql-server-update.log 2>&1
#
# Flags:
#   --dry-run      show what would happen, change nothing
#   --allow-major  permit crossing a major version (you read the notes)

set -euo pipefail
cd "$(dirname "$0")"

COMPOSE_FILE="mssql-server-traefik-letsencrypt-docker-compose.yml"
PROJECT="${COMPOSE_PROJECT_NAME:-mssql}"
DRY_RUN=false
ALLOW_MAJOR=false
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --allow-major) ALLOW_MAJOR=true ;;
    *) echo "unknown flag: $arg" >&2; exit 2 ;;
  esac
done

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "local changes present — commit or stash them first, nothing updated" >&2
  exit 1
fi

# docker compose reads .env last, after the checkout. A .env this user
# cannot read (a copy restored without -p comes back root:root 0600) would
# stop it there, with the tree already on the new tag, and would make every
# required variable below read as "not set". Name the file and stop first.
if [ -e .env ] && [ ! -r .env ]; then
  echo ".env is not readable by $(id -un) ($(stat -c '%A %U:%G' .env 2>/dev/null || stat -f '%Sp %Su:%Sg' .env)) — fix its ownership, nothing updated" >&2
  exit 1
fi

git fetch --tags --quiet origin

latest="$(git tag -l 'v*' --sort=-v:refname | head -1)"
if [ -z "$latest" ]; then
  echo "no release tags found — nothing to update to" >&2
  exit 1
fi

current="$(git describe --tags --abbrev=0 2>/dev/null || echo 'v0.0.0')"
if [ "$(git rev-parse HEAD)" = "$(git rev-parse "$latest^{commit}")" ]; then
  echo "already on $latest"
  exit 0
fi

cur_major="${current#v}"; cur_major="${cur_major%%.*}"
new_major="${latest#v}";  new_major="${new_major%%.*}"
if [ "$new_major" != "$cur_major" ] && [ "$ALLOW_MAJOR" != "true" ]; then
  echo "refusing to cross a major version unattended: $current -> $latest" >&2
  echo "read the release notes, then re-run with --allow-major:" >&2
  echo "  https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/releases/tag/$latest" >&2
  exit 3
fi

# NEW VARIABLES SINCE YOUR VERSION. An update can add a required variable,
# and `docker compose up` would then stop with a message naming it - after
# the checkout, with the tree already on the new tag. Better to say so here,
# before anything has moved. Names only, never values.
if [ -n "${COMPOSE_FILES+x}" ]; then _files=("${COMPOSE_FILES[@]}"); else _files=("$COMPOSE_FILE"); fi
_new="$(comm -13 <(git show "HEAD:.env.example" 2>/dev/null | grep -oE '^[A-Z0-9_]+=' | tr -d '=' | sort -u) \
               <(git show "$latest:.env.example" 2>/dev/null | grep -oE '^[A-Z0-9_]+=' | tr -d '=' | sort -u))"
if [ -n "$_new" ]; then
  echo "new variables in .env.example since $current:"
  while IFS= read -r _k; do echo "  $_k"; done <<<"$_new"
  _required=""
  for _f in "${_files[@]}"; do
    _required="$_required $(git show "$latest:$_f" 2>/dev/null | grep -oE '\$\{[A-Z0-9_]+:\?' | sed -E 's/^\$\{//; s/:\?$//' | tr '\n' ' ' || true)"
  done
  _missing=""
  for _k in $_new; do
    case " $_required " in *" $_k "*) grep -qE "^${_k}=." .env 2>/dev/null || _missing="$_missing $_k" ;; esac
  done
  if [ -n "$_missing" ]; then
    echo "required in $latest and not set in .env:$_missing" >&2
    echo "see .env.example at $latest for what each one is; nothing was changed" >&2
    [ "$DRY_RUN" = "true" ] || exit 4
  fi
fi

echo "updating $current -> $latest"
if [ "$DRY_RUN" = "true" ]; then
  git log --oneline "HEAD..$latest^{commit}" | sed 's/^/  would apply: /'
  echo "dry run — nothing changed"
  exit 0
fi

# A DIFFERENT SQL SERVER BUILD GETS A BACKUP FIRST. The engine rewrites its
# system databases when it starts on another build, and Microsoft supports a
# rollback only inside one major version, so a host that is about to recreate
# the container on a different image keeps a verified backup of every database
# from before the change. The image the new tag resolves to (your .env
# overrides included) is compared with the one the running container was
# created from. No running database, or the same image, and nothing is done.
# A backup that fails stops the update before anything has moved.
_new_img="$(git show "$latest:$COMPOSE_FILE" \
  | docker compose -f - --project-directory . -p "$PROJECT" config --images 2>/dev/null \
  | grep 'mssql/server' | head -1 || true)"
_cid="$(docker compose -f "$COMPOSE_FILE" -p "$PROJECT" ps -q mssql 2>/dev/null | head -1 || true)"
_run_img=""
[ -n "$_cid" ] && _run_img="$(docker inspect -f '{{.Config.Image}}' "$_cid" 2>/dev/null || true)"
if [ -n "$_cid" ] && [ -n "$_new_img" ] && [ "$_new_img" != "$_run_img" ]; then
  echo "SQL Server changes build ($_run_img -> $_new_img): backing up every database first"
  _bk_path="$(grep -E '^MSSQL_BACKUPS_PATH=.' .env 2>/dev/null | tail -1 | cut -d= -f2- || true)"
  _bk_path="${_bk_path:-/var/opt/mssql/backup}"
  # The script comes from the new tag and runs inside the container, which
  # reads the password from its own environment: it is on no command line.
  if ! git cat-file -e "$latest:mssql-pre-update-backup.sh" 2>/dev/null; then
    echo "$latest has no mssql-pre-update-backup.sh - not updating a database engine build without a backup" >&2
    exit 5
  fi
  if ! git show "$latest:mssql-pre-update-backup.sh" 2>/dev/null \
       | docker compose -f "$COMPOSE_FILE" -p "$PROJECT" exec -T mssql bash -s -- "$_bk_path"; then
    echo "the backup before the update failed - nothing was updated, the stack is as it was" >&2
    exit 5
  fi
fi

git checkout -q "$latest"
docker compose -f "$COMPOSE_FILE" -p "$PROJECT" up -d --remove-orphans
echo "now on $latest"
