#!/usr/bin/env bash
# update.sh takes a backup before it recreates the SQL Server container on a
# different build of the image.
#
# Microsoft supports a rollback only inside one major version, and the
# database engine rewrites system databases when it starts on a newer build.
# A host that updates to a tag with another SQL Server build must have a
# verified backup taken first, and must keep its running stack if the backup
# fails.
#
# No Docker is needed: a stub `docker` in PATH answers the few commands
# update.sh asks and writes every call to a log, so the test reads the order.
#
# Run from the repository root:  ./tests/update-backup-first.sh
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
ok()  { pass=$((pass + 1)); echo "  ok    $1"; }
bad() { fail=$((fail + 1)); echo "  FAIL  $1"; }
check() { # check <label> <command...>
  local label="$1"; shift
  if "$@"; then ok "$label"; else bad "$label"; fi
}

COMPOSE=mssql-server-traefik-letsencrypt-docker-compose.yml
OLD_IMG="mcr.microsoft.com/mssql/server:2022-CU28-ubuntu-22.04@sha256:aaaa"
NEW_IMG="mcr.microsoft.com/mssql/server:2022-CU27-GDR2-ubuntu-22.04@sha256:bbbb"

# A stub docker. STUB_RUNNING_IMAGE is what the running container was
# created from, STUB_NEW_IMAGE what the new compose file resolves to,
# STUB_BACKUP_RC what the backup exec returns, STUB_RUNNING=0 means no
# container is up.
mkdir -p "$WORK/bin"
cat > "$WORK/bin/docker" <<'STUB'
#!/usr/bin/env bash
echo "docker $*" >> "$STUB_LOG"
case "$*" in
  *" config --images"*)            printf '%s\n' "traefik:3.8@sha256:cccc" "$STUB_NEW_IMAGE" ;;
  *" ps -q mssql"*)                [ "${STUB_RUNNING:-1}" = 1 ] && echo cid123 ;;
  "inspect -f {{.Config.Image}} cid123") echo "$STUB_RUNNING_IMAGE" ;;
  *" exec -T mssql"*)              cat >> "$STUB_LOG"; exit "${STUB_BACKUP_RC:-0}" ;;
  *" up -d"*)                      : ;;
esac
exit 0
STUB
chmod +x "$WORK/bin/docker"

# An origin with two release tags, and a host clone sitting on the first.
make_host() {
  rm -rf "$WORK/origin" "$WORK/host"
  git init -q "$WORK/origin"
  (
    cd "$WORK/origin" || exit 1
    git config user.email t@example.com; git config user.name t
    cp "$REPO_ROOT/update.sh" update.sh
    cp "$REPO_ROOT/mssql-pre-update-backup.sh" mssql-pre-update-backup.sh
    echo "services: {}" > "$COMPOSE"
    printf 'MSSQL_SA_PASSWORD=\n' > .env.example
    git add -A; git commit -q -m one; git tag v1.0.0
    echo "# next" >> "$COMPOSE"
    git add -A; git commit -q -m two; git tag v1.0.1
  )
  git clone -q "$WORK/origin" "$WORK/host"
  (cd "$WORK/host" && git checkout -q v1.0.0)
}

run_update() { # run_update <running image> <new image> <running 0|1> <backup rc>
  : > "$WORK/log"
  (
    cd "$WORK/host" || exit 1
    PATH="$WORK/bin:$PATH" STUB_LOG="$WORK/log" STUB_RUNNING_IMAGE="$1" \
      STUB_NEW_IMAGE="$2" STUB_RUNNING="$3" STUB_BACKUP_RC="$4" \
      ./update.sh > "$WORK/out" 2>&1
  )
}

line_of() { grep -n -m1 -- "$1" "$WORK/log" | cut -d: -f1; }
host_tag() { git -C "$WORK/host" describe --tags --abbrev=0 2>/dev/null; }

echo "== a different SQL Server build is backed up before the container is recreated"
make_host
run_update "$OLD_IMG" "$NEW_IMG" 1 0
rc=$?
check "the update succeeds" test "$rc" -eq 0
check "a backup was taken" grep -q " exec -T mssql" "$WORK/log"
check "the stack was recreated" grep -q " up -d" "$WORK/log"
b="$(line_of ' exec -T mssql')"; u="$(line_of ' up -d')"
check "the backup came before the recreate" test -n "$b" -a -n "$u" -a "${b:-0}" -lt "${u:-0}"
check "the host is on the new tag" test "$(host_tag)" = v1.0.1
check "the backup is verified, not only written" grep -q "RESTORE VERIFYONLY" "$WORK/log"
check "the password is never on a command line" bash -c '! grep -qE "MSSQL_SA_PASSWORD=[^ ]|-P " "$1"' _ "$WORK/log"

echo "== a failed backup stops the update and leaves the stack alone"
make_host
run_update "$OLD_IMG" "$NEW_IMG" 1 1
rc=$?
check "the update refuses" test "$rc" -ne 0
check "the stack was not recreated" bash -c '! grep -q " up -d" "$1"' _ "$WORK/log"
check "the host stays on the old tag" test "$(host_tag)" = v1.0.0
check "the message says why" grep -qi "backup" "$WORK/out"

echo "== a tag without the backup script is not updated onto a new build"
make_host
(cd "$WORK/origin" && git rm -q mssql-pre-update-backup.sh && echo "# three" >> "$COMPOSE" && git add -A && git commit -q -m three && git tag v1.0.2)
run_update "$OLD_IMG" "$NEW_IMG" 1 0
rc=$?
check "the update refuses" test "$rc" -ne 0
check "the stack was not recreated" bash -c '! grep -q " up -d" "$1"' _ "$WORK/log"

echo "== the same build needs no backup"
make_host
run_update "$NEW_IMG" "$NEW_IMG" 1 0
rc=$?
check "the update succeeds" test "$rc" -eq 0
check "no backup was taken" bash -c '! grep -q " exec -T mssql" "$1"' _ "$WORK/log"

echo "== no running database, nothing to back up"
make_host
run_update "$OLD_IMG" "$NEW_IMG" 0 0
rc=$?
check "the update succeeds" test "$rc" -eq 0
check "no backup was attempted" bash -c '! grep -q " exec -T mssql" "$1"' _ "$WORK/log"

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
