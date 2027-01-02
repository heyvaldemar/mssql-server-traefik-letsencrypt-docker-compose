# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- **`mcr.microsoft.com/mssql/server:2022-CU27-GDR2-ubuntu-22.04` moved to `mcr.microsoft.com/mssql/server:2022-CU28-GDR1-ubuntu-22.04`.** The freshness check reported the lag; the deploy job booted the stack on the new image before this landed.

## [1.7.21] - 2026-12-18

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:941d9c397e4e…` to `sha256:a1e9a176df27…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.20] - 2026-12-16

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:dfa0119fead6…` to `sha256:941d9c397e4e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.19] - 2026-12-11

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:e7db1d52872c…` to `sha256:dfa0119fead6…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.18] - 2026-12-09

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:00c9734983e7…` to `sha256:e7db1d52872c…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.17] - 2026-12-06

### Changed

- **The SQL Server image moves back from CU28 to `2022-CU27-GDR2`, because
  Microsoft no longer publishes CU28 for Linux.** The KB article for CU28
  (KB5125472, [support.microsoft.com/help/5125472](https://support.microsoft.com/help/5125472))
  now says CU28 for SQL Server 2022 on Linux "is no longer available" and that
  the latest Linux package is CU27. The Microsoft Container Registry agrees:
  every `2022-CU28` tag and the digest v1.7.15 pinned answer `MANIFEST_UNKNOWN`
  since 5 December 2026, so v1.7.15 could not be pulled onto a new host and
  this template's CI went red. The article does not say why it was withdrawn.
  The new pin is `2022-CU27-GDR2-ubuntu-22.04`, build 16.0.4315.2 (KB5129300,
  10 November 2026), the same security update v1.7.15 named as the reason to
  leave the base CU27 build, so the template is no less patched than before
  CU28. A rollback inside one major version (here, 2022) is the one Microsoft
  supports ([Roll back SQL Server](https://learn.microsoft.com/en-us/sql/linux/sql-server-linux-setup)).

  **If you are already on v1.7.15,** take a backup before updating (the
  `update.sh` you are running does not do it yet; from this release on it does),
  and, if you would rather stay on the CU28 image your host still has, keep it
  with one line before `docker compose up -d`:

  ```
  echo 'MSSQL_IMAGE_VERSION=2022-CU28-ubuntu-22.04@sha256:4525e3efac9f3e241cb003bb2ff2a82818b502f37e12049d788b1a9fa7e13b7f' >> .env
  ```

  That image can only be started from your host's own copy
  (`docker image ls mcr.microsoft.com/mssql/server`), because the registry no
  longer serves it.

- **Traefik 3.7 moved to 3.8.** Traefik 3.7 left support on 2026-11-23; 3.8.0 is the supported line. The pin moved from `3.7` to `3.8@sha256:00c9734983e7…` (the multi-arch index digest, checked against Docker Hub). Nothing in this template's Traefik configuration is on the 3.8 migration list: the changes are to the Kubernetes Gateway API and Ingress-NGINX providers, wildcard ACME hosts, BasicAuth passwords over 1024 bytes and path-sanitising edge cases. Deployment Verification runs the stack on it.

### Added

- **`update.sh` backs up every database before it recreates the container on a
  different SQL Server build.** It compares the image the new tag resolves to
  (your `.env` overrides included) with the one the running container was
  created from. If they differ it runs `mssql-pre-update-backup.sh` inside the
  container: `BACKUP DATABASE ... WITH CHECKSUM` for `master`, `msdb` and every
  online user database to `pre-update-<db>-<hash>-<time>.bak` in the backup volume,
  each proved with `RESTORE VERIFYONLY`. A failed backup, or a tag without the
  script, stops the update before anything has moved (exit 5). The same image,
  or no running database, changes nothing. CI tests the order and the refusal
  without Docker (`tests/update-backup-first.sh`) and runs the script itself on
  the real engine.

### Fixed

- **The upgrade drill starts from the newest release whose images can still be
  pulled.** It always started from the newest tag, which after Microsoft
  withdrew CU28 was a release nobody could boot, so the drill failed for a
  reason no change here could fix. It now skips such a release with a warning
  that names the missing image, and upgrades from the one before it.
- **ShellCheck 0.12.0 no longer fails this template's CI.** The test scripts had `grep -q` at the end of a pipe under `pipefail`. `grep -q` quits at the first match, the producer can then die of SIGPIPE, and the pipeline's exit code becomes a race: a check could fail or pass by timing. They now read the whole stream (`grep PATTERN >/dev/null`), which keeps the same meaning without the race (ShellCheck SC2337).

## [1.7.16] - 2026-11-24

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:b7b1b31e6440…` to `sha256:649c6476d4c4…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.15] - 2026-11-15

### Security

- **This template ran SQL Server 2022 CU27 without two security updates, and
  CU28 covers them.** Microsoft shipped KB5126934 on 13 October 2026 (build
  16.0.4305.5) and KB5129300 on 10 November 2026 (build 16.0.4315.2) as
  security updates on CU27, tagged `2022-CU27-GDR1-ubuntu-22.04` and
  `2022-CU27-GDR2-ubuntu-22.04`. Their advisories include remote code
  execution and elevation of privilege. The template stayed on the base CU27
  build because its freshness check did not count GDR tags as newer. From this
  release the check orders tags by CU, then by GDR, so the next security update
  raises the same alarm a new CU does (see Fixed).

  CU28 is build 16.0.4325.4, KB5125472, released 12 November 2026, and the
  image's own `com.microsoft.version` label reads the same build. It is a later
  build than both security updates, and its own fix list covers the same ground
  under new bug numbers: the out-of-bounds write and read in backup and restore
  through the Virtual Device Interface, the out-of-bounds read on client
  connection requests, corrupted row-compressed records that returned memory
  content, and a run of replication fixes.

  Of CU28's 91 fixes, 37 apply on Linux and 54 are Windows only. Its one known
  issue is `SESSION_CONTEXT` in parallel plans, which can return wrong results
  or write access-violation dumps; nothing in this template calls it. The
  container user, entrypoint and command are the same as CU27's, no variable
  this template sets changes, and the line stays 2022.

  A database engine update is still a database engine update: take a backup
  before pulling it on a live deployment.

### Fixed

- **The freshness check sees Microsoft's security updates.** It compared the
  pin only with `<line>-CU<n>-ubuntu-<u>` tags, so a security update shipped on
  the current CU as `<line>-CU<n>-GDR<m>-ubuntu-<u>` never counted as newer,
  and the pin stayed on the base CU27 build for a month while two of them came
  out. Tags are now ordered by CU and then by GDR, with no GDR counted as 0, so
  the next security update raises the same alarm a new CU does.

## [1.7.14] - 2026-11-14

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:c1ea95f3b3ea…` to `sha256:b7b1b31e6440…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.13] - 2026-11-12

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:f4bb143d1135…` to `sha256:c1ea95f3b3ea…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

### Fixed

- **An index pushed again over the same build is no longer reported as drift.** The daily pin check compared each pin with the digest the tag's index has now and failed on any difference, so a publisher re-pushing the index over the very same images (a platform added, an attestation rewritten) turned it red for an image nobody rebuilt, and no pin would ever move to turn it green. It now also compares the linux/amd64 build under both digests, the one CI runs and proves: the same build passes with a notice naming both digests, a new build fails as drift exactly as before, and a build that cannot be read still fails.

## [1.7.12] - 2026-11-08

### Security

- **The SA password is no longer on any command line.** `sqlcmd` took it as `-P "$MSSQL_SA_PASSWORD"` in the backup loop, in `mssql-restore-database.sh`, and in the `mssql` health check, which runs every few seconds for as long as the server is up. A process's arguments are readable by every user on the host with `ps` (`/proc/<pid>/cmdline` is world-readable, and the host sees every container's processes). `sqlcmd` now reads `SQLCMDPASSWORD` from its environment, set inside the container; the README's query example does the same. Verified on the pinned `mcr.microsoft.com/mssql/server:2022-CU27-ubuntu-22.04`: the bundled `/opt/mssql-tools18/bin/sqlcmd` reads the variable (a wrong value is refused with "Login failed for user 'sa'"). CI proves it on every run: the backup of a database big enough to take seconds is read while it runs, on the runner and in the backups container, and a sampler reads every command line on the runner for the whole suite; neither may contain the password, compared through a file so the value is never printed.

## [1.7.11] - 2026-11-06

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:68ae5fe5b64c…` to `sha256:f4bb143d1135…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.10] - 2026-11-04

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:e9338a01a433…` to `sha256:68ae5fe5b64c…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.9] - 2026-10-31

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:1336e85aaed2…` to `sha256:e9338a01a433…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.8] - 2026-10-27

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:c8a121e4bb13…` to `sha256:1336e85aaed2…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.7] - 2026-10-23

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:22a759fb803a…` to `sha256:c8a121e4bb13…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.6] - 2026-10-22

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:6d3e069ee484…` to `sha256:22a759fb803a…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.5] - 2026-10-21

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:0f6150202bc1…` to `sha256:6d3e069ee484…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.4] - 2026-10-20

### Fixed

- **A database backup takes its final name only once SQL Server has verified it.** `BACKUP DATABASE` wrote straight to the `.bak` name, so until `RESTORE VERIFYONLY` finished, an unverified file sat under the name a restore and the pruning read. It now writes `.bak.partial`, verifies that, and renames it; a file that fails is kept as `.failed`, as before. Found when the fleet's conformance check, which had not been reading this repository's backup loop, was widened to see `sqlcmd`.

## [1.7.3] - 2026-10-16

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:575fa15b1350…` to `sha256:0f6150202bc1…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

### Added

- **CI fails on an anonymous volume.** A `VOLUME` an image declares and no mount covers becomes an anonymous volume: never backed up, and replaced by an empty one on `down`/`up`. The deployment verification now inspects every container it starts and fails on one, unless `.github/anonymous-volumes` lists it with the reason. GLPI's data lived in exactly such a volume from 2026-08-31 to 2026-10-11.

## [1.7.2] - 2026-10-09

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:b588cb566045…` to `sha256:575fa15b1350…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.1] - 2026-10-07

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:24841fe2de73…` to `sha256:b588cb566045…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

### Fixed

- **`update.sh` no longer stops without a word when a release adds a variable and no compose file requires one.** The search for `${VAR:?}` came back empty, and under `pipefail` that empty result ended the script with status 1 right after it listed the new variables.
- **`update.sh` stops on a `.env` it cannot read, before the checkout.** It used to fall through: every new required variable read as "not set", or, with none, the tree moved to the new tag and `docker compose up` failed on the permission. Now it names the file, its owner and mode, and changes nothing.

## [1.7.0] - 2026-09-26

### Added

- **Traefik's timeouts on the HTTPS entry point can be set from `.env`.**
  `TRAEFIK_READ_TIMEOUT`, `TRAEFIK_WRITE_TIMEOUT` and `TRAEFIK_IDLE_TIMEOUT`
  default to Traefik's own values (60s, 0s, 180s), so nothing changes unless
  you set them. Traefik reads its static configuration from one source, here
  the command in the compose file, and an override file can only replace that
  command whole; a variable is the way to tune it and keep taking updates.
  The same change was asked for in the [Keycloak template](https://github.com/heyvaldemar/keycloak-traefik-letsencrypt-docker-compose), and every template in the fleet gets it at once.

## [1.6.2] - 2026-09-23

### Fixed

- **CI had never run the restore script.** The test restored with its own
  copy of the commands. The script carried the backup directory and name
  prefix as literals, found its container with a name filter that misses it
  under any `-p` but `mssql`, and could only be run by hand. It now reads both
  from the running backups container, finds the container by its compose
  labels, accepts the file name as an argument, and CI runs it: a row added
  after a backup must be gone once that backup is restored.

### Changed

- **The README's Testing section describes the workflows as they are.** It still listed the freshness check inside Deployment Verification after that check moved to its own workflow.
- **The freshness check has its own workflow, Pin Freshness.** It ran inside Deployment Verification, whose badge is the one at the top of this README. Across the fleet, nine red runs in ten were a pin one version behind - which the fleet's triage moves within the day - and a reader cannot tell that from a stack that does not boot. The badge now says whether the stack boots. The job itself is unchanged.
- **Checked daily, as the security policy already said.** This template's schedule was weekly while its SECURITY.md said the pins are re-resolved daily, and nothing recorded a reason for the difference. It now runs daily like the rest of the fleet.

## [1.6.1] - 2026-09-21

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:f86a2cab1b5c…` to `sha256:24841fe2de73…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.6.0] - 2026-09-18

### Changed

- **SQL Server 2022 CU27.** A cumulative update, build 16.0.4295.3, KB5104824,
  released 15 September 2026. It replaces CU26 from 16 July.

  Cumulative updates carry every fix from the ones before them, so this is one
  hop from CU26 and not a chain. The upstream review could not read notes for
  the range and said so rather than guessing; the build number and date above
  come from Microsoft's own version-history page, and the deploy job started
  the engine on this image and answered before it landed.

  A database engine update is still a database engine update: take a backup
  before pulling it on a live deployment.

## [1.5.1] - 2026-09-07

### Changed

- **`update.sh` names any new required variable before it moves.** An update can add a required variable; `docker compose up` used to stop on it after the checkout, with the tree already on the new tag. The script now lists the variables that appeared in `.env.example` since your version and refuses, before anything has moved, when a required one is not in your `.env`. Names only, never values.

 as before. A deployment that sets neither is unchanged. The
  freshness job, the Trivy matrix and the fleet digest automation resolve
  the nested default before reading a pin. Needs Docker Compose v2.5 or
  newer (2022): v2.0 to v2.4 leave the inner `${...}` unexpanded and
  `docker compose up` fails with an invalid reference instead of
  deploying something unexpected.

## [1.4.0] - 2026-09-02

### Security

- **Container hardening.** Every service runs with
  `security_opt: no-new-privileges:true` (no privilege escalation via
  setuid binaries even if a process escapes its initial capability
  set). Infrastructure containers (the reverse proxy, databases,
  caches, backups) drop every Linux capability and add back only what
  their entrypoints need (bind :80/:443, chown a data directory, drop to
  the service user). Application containers keep the default capability
  set: upstream images assume it, and a wrong guess there is a boot loop
  in production, not a hardening win. CI boots the stack under these
  settings on every push.

### Added

- **`tests/e2e-backup-restore.sh`**: six scenarios against the live
  stack, run by CI on every push, on a database the tests create
  themselves: the required-variable guard fires, a backup of that
  database is produced, `RESTORE VERIFYONLY` passes on it, a SQL Server
 outage is reported as `FAILED`, **restore replaces database
  state** (`RESTORE ... WITH REPLACE` of the baseline removes a table
  created after it), and pruning removes only old files.

## [1.3.0] - 2026-09-02

### Added

- **A `backups` service**: this template persisted `/var/opt/mssql` and
  called that a day; now a sidecar from the same image runs `BACKUP
  DATABASE ... WITH CHECKSUM` for `master`, `msdb`, and every online
  user database on a loop, verifies each file with `RESTORE VERIFYONLY`,
  logs `Database backup OK: <file> (<bytes> bytes)` or `FAILED` per
  database (a failed file is kept as `<file>.failed`), and prunes only
  its own files. Backups land in the `mssql-server-backups` volume,
  shared with the server. Schedule knobs (`MSSQL_BACKUP_INIT_SLEEP`,
  `MSSQL_BACKUP_INTERVAL`, `MSSQL_BACKUP_PRUNE_DAYS`, path and name)
  have defaults listed in `.env.example`. No `COMPRESSION`, which
  Express does not support.
- **`mssql-restore-database.sh`**: interactive restore of a user
  database from a selected `.bak` (single-user mode, `RESTORE ... WITH
  REPLACE`, back to multi-user). System databases are refused with a
  pointer to Microsoft's procedure.
- CI waits for the first backup cycle and runs `RESTORE VERIFYONLY`
  itself on the newest file.

## [1.2.0] - 2026-09-02

### Added

- **Resource limits on every service, as `.env`-overridable defaults.**
  Each service now carries memory and CPU limits plus reservations
  (`<SERVICE>_MEMORY_LIMIT`, `_CPU_LIMIT`, `_MEMORY_RESERVATION`,
  `_CPU_RESERVATION`, defaults listed in `.env.example`). Set any of
  them in `.env` and the override survives every `git pull`. The
  defaults are what CI boots the stack under, so they are known to be
  enough for a fresh install; raise a limit if a service is OOM-killed
  under your real load (`docker inspect` shows `OOMKilled=true`).

## [1.1.0] - 2026-09-02

### Added

- **`update.sh`**: unattended updates to the newest tagged release,
  and nothing else: a tag is cut only after CI has booted the pinned
  images and passed the smoke tests, so "update to the latest tag" means
  "update to a combination a machine has already run". It refuses to
  cross a major version on its own (`--allow-major` after reading the
  notes), refuses a checkout with local modifications, and supports
  `--dry-run`. Put it on a cron timer for hands-off minor/patch updates.

## [1.0.0] - 2026-09-02

First semver release. Brings this template to the fleet standard established
in [keycloak-traefik-letsencrypt-docker-compose](https://github.com/heyvaldemar/keycloak-traefik-letsencrypt-docker-compose).

### Fixed (the shipped configuration could not work as promised)

- **The Traefik TCP router pointed at port 11434**: SQL Server listens
  on 1433, so every connection through the published entrypoint went
  nowhere. The router now targets 1433, and CI proves the routed path by
  running a query through Traefik.
- **The healthcheck could never succeed**: it referenced
  `SQLSERVER_SA_PASSWORD`, a variable that exists nowhere (the real one
  is `MSSQL_SA_PASSWORD`), and called `/opt/mssql-tools/bin/sqlcmd`, a
  path current images do not ship (`mssql-tools18` is the location, and
  its sqlcmd needs `-C` to trust the instance's self-signed
  certificate). The password is now read from the container environment
  at runtime instead of being interpolated into the config.

### Security

- **`.env` is no longer tracked in git.** The previous tracked file
  carried a literal `MSSQL_SA_PASSWORD` value, which remains in git
  history. If you deployed with it, rotate: `ALTER LOGIN sa WITH
  PASSWORD = '<new strong password>'`, update `.env`, recreate.

### Changed

- **SQL Server updated to 2022-CU26** (was 2022-CU10) and **Traefik to
  v3.7** (was 3.2), both pinned by `tag@sha256:digest` in the compose
  `x-images` block. The freshness gate tracks CUs within the 2022 line
  only: moving to SQL Server 2025 upgrades data files one-way, so that
  jump is reserved for a major release with explicit upgrade notes.
- Required variables now fail fast with `${VAR:?…}` guards;
  `TRAEFIK_LOG_LEVEL` and `MSSQL_PID` have defaults.
- `platform: linux/amd64` declared explicitly: the upstream image
  publishes no other architecture.

### Added

- **Deployment Verification workflow**: shellcheck + actionlint; a Trivy
  scan of each pinned image; daily `check-pin-freshness` (digest drift +
  same-line CU lag + Traefik release lag); and a deploy-and-test job
  that boots the full stack with an ephemeral `.env`, waits for the
  engine healthcheck, and queries through the Traefik TCP entrypoint.
- `.env.example` with generation commands; `.gitignore` for `.env`.

[Unreleased]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.21...HEAD
[1.7.21]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.20...v1.7.21
[1.7.20]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.19...v1.7.20
[1.7.19]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.18...v1.7.19
[1.7.18]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.17...v1.7.18
[1.7.17]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.16...v1.7.17
[1.7.16]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.15...v1.7.16
[1.7.15]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.14...v1.7.15
[1.7.14]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.13...v1.7.14
[1.7.13]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.12...v1.7.13
[1.7.12]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.11...v1.7.12
[1.7.11]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.10...v1.7.11
[1.7.10]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.9...v1.7.10
[1.7.9]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.8...v1.7.9
[1.7.8]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.7...v1.7.8
[1.7.7]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.6...v1.7.7
[1.7.6]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.5...v1.7.6
[1.7.5]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.4...v1.7.5
[1.7.4]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.3...v1.7.4
[1.7.3]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.2...v1.7.3
[1.7.2]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.1...v1.7.2
[1.7.1]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.7.0...v1.7.1
[1.7.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.6.2...v1.7.0
[1.6.1]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.6.0...v1.6.1
[1.6.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.5.1...v1.6.0
[1.5.1]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.5.0...v1.5.1
[1.5.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.4.0...v1.5.0
[1.4.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.3.0...v1.4.0
[1.3.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/heyvaldemar/mssql-server-traefik-letsencrypt-docker-compose/releases/tag/v1.0.0
