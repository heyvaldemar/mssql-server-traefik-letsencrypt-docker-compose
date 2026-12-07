#!/usr/bin/env bash
# Runs INSIDE the SQL Server container, fed through stdin by update.sh:
#   docker compose exec -T mssql bash -s -- <backup directory> < mssql-pre-update-backup.sh
#
# Backs up master, msdb and every online user database to
# <backup directory>/pre-update-<db>-<stamp>.bak, WITH CHECKSUM, and proves
# each file with RESTORE VERIFYONLY. Any failure stops with a non-zero exit.
# The password is read from the container's own environment, never from a
# command line.
set -eo pipefail
dir="${1:?backup directory}"
sql() { SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b -x "$@"; }   # -x: no $(var) substitution inside a name
stamp="$(date +%Y-%m-%d_%H-%M)"
dbs="$(sql -h -1 -W -Q "SET NOCOUNT ON; SELECT name FROM sys.databases WHERE (name IN ('master','msdb') OR database_id > 4) AND state_desc = 'ONLINE'" | tr -d '\r' | grep -v '^$')"
# One name per line, never word-split: a database may be called anything. The
# file name keeps only safe characters, the name goes into the statement as a
# bracketed identifier with its own closing bracket doubled, and the path as a
# literal with its own single quote doubled.
while IFS= read -r db; do
  [ -n "$db" ] || continue
  # A short hash of the real name keeps two names that sanitize alike (a b and
  # a_b) from sharing one file, which INIT would silently overwrite.
  slug="${db//[^A-Za-z0-9_.-]/_}-$(printf '%s' "$db" | sha256sum | cut -c1-8)"
  ident="${db//]/]]}"
  f="$dir/pre-update-$slug-$stamp.bak"
  lit="${f//\'/\'\'}"
  sql -Q "BACKUP DATABASE [$ident] TO DISK = N'$lit' WITH INIT, FORMAT, CHECKSUM" > /dev/null
  sql -Q "RESTORE VERIFYONLY FROM DISK = N'$lit' WITH CHECKSUM" > /dev/null
  echo "backup OK: $f"
done <<<"$dbs"
