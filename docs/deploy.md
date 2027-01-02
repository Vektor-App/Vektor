# Vektor — Deployment

How the server of `docs/design.md` runs in the maintainer's homelab, and how releases are built. This repository is public: addresses, container ids, VLAN numbers, the domain and account ids are written as `<placeholders>`. Their values live in the private deploy repository. Secret values are written nowhere; only their names are listed.

## 1. Summary

| Item | Value |
|---|---|
| Runtime | One unprivileged OCI-LXC container on Proxmox: 2 cores, 1 GiB RAM, 512 MiB swap, 4 GiB root disk; stateless, starts on boot |
| Address | `<ctid>`, `<app-ip>`, application VLAN, pool `vektor` |
| Public name | `https://<domain>`: Cloudflare (proxied) → nginx → the container, plain HTTP `:3000` |
| Data | Database `vektor` on the shared PostgreSQL 17 in the storage VLAN. No S3, no bind mounts |
| Test and dev data | None in the homelab: CI starts its own PostgreSQL 17 |
| Tests and builds | GitHub Actions, standard hosted runners |
| Image | `ghcr.io/vektor-app/vektor-server`, public, deployed by digest |
| Deploy | Manual job in a private GitLab project, on the homelab runner |
| Migrations | By the server at start |
| Backup | Nightly `pg_dump` to a separate disk of the same machine, 14 days |

Exactly one server instance runs: `RevNotifier` works in-process. A deploy therefore has a short downtime; clients keep working offline (UC-26).

## 2. Physical layout

Diagram: `docs/diagrams/Physical.png`, source `docs/diagrams/src/Physical.json`.

| From | To | Port | Why |
|---|---|---|---|
| Clients | Cloudflare | HTTPS :443 | API and web build |
| Cloudflare | nginx | HTTPS :443 | The router accepts :443 only from Cloudflare |
| nginx | Vektor server | HTTP :3000 | Reverse proxy |
| Vektor server | PostgreSQL | TCP :5432 | Data |
| Vektor server | nginx → Infisical | HTTPS :443 → HTTP :8080 | Secrets at start |
| Runner | GitLab | HTTPS :443 | Takes the deploy job |
| Runner | nginx → Infisical | HTTPS :443 → HTTP :8080 | Deploy secrets |
| Runner | GHCR | HTTPS :443 | Image by digest |
| Runner | Proxmox node | HTTPS :8006 | Recreates the container |
| Runner, Uptime Kuma | Cloudflare | HTTPS :443 | Health by the public address |
| Backup job | Uptime Kuma | HTTP :3001 | "Backup done" signal |
| Maintainer (home network or VPN) | GitLab | HTTPS :443 | Starts the deploy |
| Maintainer (key only) | Proxmox node | SSH :22 | User management, restore |

No public address leads to the Proxmox API, GitLab or PostgreSQL. From outside the home network the node accepts SSH by the maintainer's key only, and VPN peers reach what the router allows them (§11).

## 3. Application shape

### Image

- The server binary and the web build are compiled in the CI job with the Flutter SDK (the pub workspace contains the Flutter app, so a plain Dart image cannot resolve it). The Dockerfile only copies the results.
- Base `debian:trixie-slim`, pinned by digest; packages: CA certificates only. Non-root `USER`, `STOPSIGNAL SIGTERM`.
- Contents: `/app/bin/server` next to `/app/migrations/` (the server looks for `../migrations` from its own file), `vektor-admin`, `web/`, `entrypoint.sh`, Infisical CLI.
- The CLI is pinned to **0.46.1** with a checksum. It needs an Infisical server from v0.150.0.

### Entrypoint

PID 1 is a loop, because Proxmox has no restart policy for these containers: log in to Infisical, run the server through `infisical run`, wait 5 s after an exit, repeat. The loop forwards SIGTERM to the server. The container configuration holds only the machine identity of the application; the client secret is passed to the CLI through the environment, not as an argument, and is removed from the environment of the server process.

`vektor-admin` in the image is a small wrapper that gets `DATABASE_URL` from Infisical in the same way. It reads the machine identity from `/proc/1/environ`, because `pct exec` may not pass the container's environment. It lies in a `PATH` directory.

### Health

`GET /health` checks PostgreSQL with a 2 s timeout and returns only `{"status":"up"}` with 200 or `{"status":"down"}` with 503. The reason goes to the log. The result is cached for 5 s, so public requests do not each reach the database; the answer has `no-store`.

### Logs

The server writes to the container console, which is not saved to a file (`lxc.console.logfile` stays unset): the lines contain user ids and must not outlive account deletion. For a problem the maintainer watches the console live.

### Web build

The server serves `web/` from the same origin; an unknown `GET` path outside `/v1/` returns `index.html`; an unknown `/v1/*` path and any other method return 404. `tool/build_parse_worker.sh` runs before the build: it compiles `parse_worker.dart` to `app/web/parse_worker.js`, which is not in the repository. Built with `--no-web-resources-cdn`; fonts, including the fallback fonts (`fontFallbackBaseUrl`), are served from the same origin.

Fallback fonts are in `app/web/fonts/` (2.9 MB): Noto Color Emoji, Noto Sans Symbols, Noto Sans Symbols 2, and for the signs of currencies Noto Sans and its Arabic, Armenian, Bengali, Khmer and Thai fonts. Characters that neither they nor the fonts of the app have are shown as empty boxes on the web: other scripts (Chinese, Devanagari and so on) and rare signs such as `↳` and `‖`. A missing file under `/fonts/` is 404, not `index.html`. A Flutter update can change the font paths; the `web` job then fails and the files are downloaded again. `drift_worker.js` and `sqlite3.wasm` in `app/web/` are the files of the drift and sqlite3 releases; `app/test/local/web_assets_test.dart` compares them with the locked versions. The same test covers `pdfium.js` and `pdfium.wasm` from the release of `pdfium-binaries` that `pdfium_dart` names (`docs/design.md` §14).

The headers are on every response: pages, scripts, workers, WASM and errors. A worker takes its CSP from its own response.

| Header | Value |
|---|---|
| `Content-Security-Policy` | `default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self' blob:; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self'; connect-src 'self'; manifest-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'` |
| `Cross-Origin-Opener-Policy` | `same-origin` |
| `Cross-Origin-Embedder-Policy` | `require-corp` |
| `Cross-Origin-Resource-Policy` | `same-origin` |
| `Strict-Transport-Security` | `max-age=31536000` |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `no-referrer` |
| `Cache-Control` | `no-store` for `/v1/*`; `no-cache` for `index.html`, the service worker and other files without a hash in the name |

The CSP is a starting value: the `web` job must finish with no CSP violation while it uses the drift worker, template parsing, PDF import, file picking, export and a merchant name with an emoji. A needed exception is added here with its reason.

### Migrations

`Migrator` runs at start (design §5), so the application's database role owns its schema. Rules that keep rollback possible:

1. All pending migrations run in one transaction. A failure leaves the old schema, and the deploy rolls back.
2. A migration only adds. Removing or renaming takes two releases: first the code stops using the column, the next release drops it.
3. The server starts when the database has migrations it does not know. Otherwise the previous image could not start after a rollback.
4. CI job `compat` starts the previous release against the new schema and expects `/health` 200, then an invitation and its acceptance through the API (§5; skipped for the first release). Rollback is therefore promised for one release back only.
5. A rollback promises only that the server starts. `/v1/sync` of a release fails for a user whose change log has an entity it does not know (checked in the code of v0.9.0), so the users who already have rows of a new entity do not synchronize until the newer release is back.
6. Migration 021 (currency of a ledger, design D-21) keeps rules 2–4: v1.0.0 starts on the new schema, synchronizes, invites and accepts. This ends with the first ledger in the second currency of one of its members. `/health` of v1.0.0 is 200 then too, so neither the deploy job nor the monitor sees anything wrong, but:
   - `/v1/sync` of that member is a 500 as soon as the ledger has a record without an own transaction of this member in a period that is counted: neither changes nor the feed arrive, on any device;
   - a new record is checked against the primary currency of the one who sends it, not against that of the ledger, so an amount can be stored in the wrong currency, for both.

   **After the first such ledger a manual rollback to v1.0.0 is forbidden.** An error is fixed by a newer release. The automatic one cannot go there when §6 was followed.

## 4. Reverse proxy

The virtual host is written by hand, because the shared route script does not support the settings below and would overwrite them. The app entry in the infrastructure repository therefore contains only the Uptime Kuma monitor of `/health`.

- Certificate: Let's Encrypt by DNS challenge, renewed by the existing timer; issued with a deploy hook that reloads nginx, otherwise the renewed certificate is not used. Cloudflare mode is Full (strict). Clients see Cloudflare's public certificate, so D-18 holds.
- The Cloudflare real-IP snippet is included. `X-Forwarded-For` is **set** to `$remote_addr`, not appended, so a client cannot put its own value into the sign-in log.
- `/v1/auth/login`, `/v1/auth/password` and `/v1/me`: `limit_req` 10 requests per minute, burst 10, `nodelay`, status 429. The key is the IPv4 address or the /64 network of an IPv6 address. Logout is not limited. Clients treat a 429 without a JSON body like `loginBusy`.
- `client_max_body_size 16m`; read timeout 60 s (long-poll is 25 s).
- `access_log off`, and a separate `error_log` (rejected requests are written there with the address) rotated daily and kept for 7 days.
- The block returns 444 when `$host` is not `<domain>`: nginx may pick this block for unknown names.
- Do not add a `default_server` for :443: it has already taken down every proxied site here.

## 5. CI and releases (GitHub)

Standard hosted runners are [free and unlimited for public repositories](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) and support hardware acceleration for the Android emulator. The homelab runner is never registered in GitHub: a pull request from a stranger must not run code at home.

### `ci.yml` — every pull request and push to `master`

| Job | What |
|---|---|
| `static` | Format, analyze, `tool/code_rules.dart`, semgrep, `tool/check_android_sources.sh`, `tool/check_release_key.dart` (the signing key is read only in `sign`), ARB completeness, fixtures check, gitleaks, `actionlint` and `zizmor` for the workflows |
| `audit` | `osv-scanner` on every lockfile (pub, Gradle, npm of the web check); blocks; an exception needs a comment with the reason |
| `test` | Unit, integration, security, contract, server e2e; PostgreSQL 17 service container, database `vektor_test`. The work is in `test-server` (three parts), `test-app` (two parts) and `test-other` side by side; `test` is the check that a merge requires and is green only when all of them are |
| `e2e-desktop` | Flutter `integration_test` under xvfb, preview benchmark, golden tests |
| `android` | Release APK and its merged manifest, `./gradlew :app:lint`, Kotlin unit tests |
| `e2e-android` | Patrol and the Kotlin tests on the emulator (KVM enabled by a udev rule). When they fail, the artifact `android-failures` has the reports, the log of the device and the output of Gradle for 7 days: Patrol counts only the tests in Dart |
| `web` | Web build, header check and the CSP check (§3) in a browser: Playwright opens the build served by the real server, so the headers are the real ones. It also asks for the four icons of the tab (`/favicon.png`, `/favicon-sea.png`, `/favicon-forest.png`, `/favicon-graphite.png`): 200 and `image/png`, not the page of the app; and with a palette and "Icon follows the theme" saved in the browser the `href` of `link[rel=icon]` is the one of that palette, without the switch `/favicon.png` (S-34d). It lives in `tool/web_check/` with its own `package-lock.json`, installed by `npm ci` |
| `compat` | The previous release works on the new schema (§3); its image is taken by the digest in the text of the release. `/health` is 200; then two made-up users of one primary currency with a session each, written by `psql` (the token is stored as its SHA-256), invite and accept by `curl` with `invitePartner` and `answerInvitation`, and the pair is active with that currency. Ledgers in a second currency are not checked: v1.0.0 cannot have them (§3, rule 6) |
| `macos` | The macOS app by `tool/build_macos.sh`, as in a release: SwiftPM packages such as PDFium are used only there. Only in a pull request that changes `pubspec.lock`, `app/pubspec.yaml`, `app/macos` or the script, else skipped. Not required for a merge: when no macOS runner has come in about 15 minutes, the run is cancelled by hand after the other jobs are done |
| `image` | Builds the binaries, the web build and the image like `release.yml` and runs `tool/check_image.sh`: health, restart, SIGTERM, `vektor-admin`, no credentials in the environment or the arguments of the server. No scan and no push |

Token permission: `contents: read`, not kept after checkout. No secrets are used, so fork pull requests run the same checks; runs of outside contributors need approval, and `pull_request_target` is not used. A new push cancels the older run only in pull requests.

A weekly scheduled run repeats `audit` and scans the image of the latest release (by the digest in its text), because new vulnerabilities appear without code changes.

Golden images are produced only on the Linux runner, because fonts render differently elsewhere. A manual run of `ci.yml` (`workflow_dispatch`, input `update_goldens`) regenerates them in `e2e-desktop` and uploads them as an artifact; the maintainer looks at them and commits them by hand, the workflow writes nothing to the repository.

### `conventions.yml` — every pull request

Checks the title, the branch name and the commit subjects against the project conventions; it also runs when the title is edited. The values reach the script through the environment, not by substitution into its text. Token permission: `contents: read`, no secrets.

### `release.yml` — tag `v*`

1. `verify` — the tag is a version like `v1.2.3` and points to a commit of `master` whose `push` run of `ci.yml` is green.
2. `image` — stops if the tag already has a release, so a second run cannot replace a published image; builds the binary, the web build and the image; Trivy blocks on fixable high and critical findings (an exception has a reason and an expiry date); pushes to GHCR, signs the digest with keyless `cosign`. `packages: write` only here, `id-token: write` only here and in `publish`.
3. `apps` — unsigned release APK for arm64 only and Linux build; `macos` — macOS build from a temporary copy without `patrol` (T-I13), and without the entitlement `get-task-allow`. No secrets. The version name and the `versionCode` come from the tag (`tool/app_version.sh`): `v1.2.3` is 1002003, so the numbers of a tag go up to 999. The APK is built with `flutter build apk --release --target-platform android-arm64` (design D-24), which leaves the `versionCode` as it is. Never with `--split-per-abi`: it adds 2000 to the code, v1.2.3 would have the one of v1.4.3, and a later release could not be installed over it. The job `android` of `ci.yml` builds its release APK with the same command and runs `tool/check_apk_manifest.sh` on it, so a wrong library or a file that is too large is seen in the pull request, not at the release.
4. `sign` — protected environment `release`: tags `v*` only, approval by the maintainer. Takes the APK from `apps`, checks it and signs it with `apksigner`. All checks are in the two steps that are there, because `tool/check_release_key.dart` allows this job only its four. `Merged manifest`: the manifest (design §12, also the four launcher aliases of D-22), the exact list of the native libraries (design D-24), at most 40,000,000 bytes, and, when `GITHUB_REF_NAME` is a tag `v*`, its `versionName` and `versionCode`. `Sign`: the size of the signed file before it is given on (AC-212). The first step is a copy of `tool/check_apk_manifest.sh`, because the job has no checkout. `tool/test/check_apk_manifest_test.dart` runs both on a made-up APK: a real zip with the libraries and the manifest as entries, which the stand-in for `apkanalyzer` prints. No checkout, Gradle, Flutter or pub: a dependency of the build never sees the key. The job runs only when the repository variable `APK_SIGNING` is `on`; the maintainer sets it after the key and the approval are in place. Until then it is skipped and the release comes out without an APK. When the job fails or is rejected, nothing is published; its failed jobs can be run again.
5. `publish` — GitHub Release with the files, `SHA256SUMS` signed by `cosign`, and the image digest. The signature of the checksums is `SHA256SUMS.sigstore.json`. `contents: write` only here.

Files go from job to job by the id of the artifact, not by its name: a dependency in any job of the run could add or replace a named one. `publish` takes exactly the expected file of each job.

Release jobs restore no caches. The APK signing key exists only in the `release` environment and in the maintainer's password manager. **If the key is lost, installed apps cannot be updated.** The SHA-256 fingerprint of the signing certificate is published in the README. The macOS build is not notarized.

The iOS app is not part of a release: the maintainer builds it from the tag in Xcode and installs it on their own device. With a free Apple account the signature has to be renewed often. Everyone else uses the web version on iOS.

Repository rules: `master` accepts changes only with green CI and no force push; only the maintainer creates `v*` tags, and nobody moves or deletes them. All actions are pinned by commit SHA; Renovate proposes updates (actions, pub, Gradle and npm packages) without automerge and with a minimum release age.

## 6. Deploy (private GitLab project `vektor-deploy`)

The project holds `.gitlab-ci.yml`, the deploy script and the real addresses. The maintainer is its only member. One manual job on protected `master`, tag `docker`, `resource_group: deploy`, `interruptible: false`; the job image is pinned by digest. Protected environments are a paid GitLab feature, so the gate is the protected branch, the manual start and the identity bound to that branch (§7). Input: `image_digest` from the release page. Variables cannot be set when a pipeline is started ("No one allowed"), and the script takes the addresses only from its own file: else a prepared link could send the secrets to another server.

1. The whole input must be `sha256:` and 64 hex characters.
2. `cosign verify`: the image was signed by `release.yml` of this repository on a `v*` tag. Anything else stops the job. The digest alone says what the image is, not who built it.
3. Get the deploy secrets from Infisical by OIDC. The script never prints them, nor request bodies of the Proxmox API.
4. `skopeo` copies the image to a tar and uploads it to the node. The certificate of the Proxmox API is verified against the cluster CA stored in the project.
5. Read `last_good` from the container description, print it to the job log, check its signature and copy it to the node again, also when its tar is there: another project can overwrite the tar. A container without `last_good` and without a candidate stops the job. **Nothing is destroyed before both tars are there.**
6. Destroy the container and create it again with the same id, address and pool; write `last_good` and the candidate digest to the description at once; set the environment by a separate `PUT` (Proxmox ignores it on create for OCI images); start.
7. Poll `https://<domain>/health` for up to 100 s.
8. Success: the candidate becomes `last_good`. Any error after the destroy, not only a failed health check: the same steps with `last_good`, and the job fails in any case.

If the job itself is killed after the destroy, the next run takes `last_good` from the description, or from the optional input `previous_digest` with the value printed in the log. The first deploy has no `last_good`: on failure the container stays for inspection. A manual rollback is the same job with the digest of the previous release.

The server is deployed before the apps of the same release are installed: an older one refuses the new values of their commands with 422. With the language `uk`, for example, a new app on a phone in Ukrainian does not pass the first step of the setup until another language is chosen.

Order for the release with the currency of a ledger (design D-21). Steps marked *user* are done by the maintainer by hand:

1. *User:* run the backup job (S-32) and see that the new dump is there. Migration 021 changes rows of two users at once, and the dump of the night can be a day old.
2. *User:* deploy the server. The start runs migration 021 and gives the waiting and declined invitations the primary currency of their sender. Apps of v1.0.0 go on working: what they send and accept is about the primary currency. Until this step a new app is refused with every invitation and every answer that names a currency (`invalidPayload(payload.currency)`).
3. *User:* see that the deploy is finished: the job is green, and `last_good` in the description of the container is the digest of the new release, not that of v1.0.0. Only then does a failed deploy or a killed job not bring v1.0.0 back. There is no check by the code for this and no oldest allowed version in `vektor-deploy`.
4. *User:* update every app of both users, also the iOS app where it is used (built by hand from the tag). The web version comes with the server, after a reload of the page. End the sessions of devices that are not updated, in the list of devices: they would show the amounts of the ledger as if they were in the primary currency. First let them send their records, the end of a session wipes the device.
5. Only now accept the first ledger in a second currency. From here on no rollback to v1.0.0 (§3, rule 6).

Rollback to v1.0.0 before step 5, by hand: first decline every waiting invitation in a second currency, because v1.0.0 does not show its currency and would accept it as one in the primary currency when the two have the same one. Afterwards the new apps can neither invite nor answer, nor record with “From an account in another currency”; records that have this mark already count as “No account” until the newer server is back. Do not link a transaction of an archived account to such a record in that time: v1.0.0 does not refuse it. An invitation that v1.0.0 sends again after a refusal keeps the currency of the former one in the database: after the next deploy the card can show a currency that the sender did not choose, and inviting again with the right one replaces it.

The first APK for arm64 only is installed over v1.0.0 like every update: the same application id and key, a higher `versionCode`. On a phone that runs 32-bit code only Android refuses it and the old version stays. After an update to the release with the launcher aliases (design D-22) the icon on the home screen opens the app as before.

Old tars are removed by the maintainer: the existing CI role may not delete them, and that right would cover the images of other applications too.

## 7. Secrets and identities

| Name | Where | Read by |
|---|---|---|
| `DATABASE_URL`, ending with `?sslmode=disable` (the link is not encrypted, §11) | Infisical `vektor` / prod | Application |
| `PVE_TOKEN_ID`, `PVE_TOKEN_SECRET` | Infisical `vektor-deploy` / prod | Deploy job |
| `APP_INFISICAL_CLIENT_ID`, `APP_INFISICAL_CLIENT_SECRET` | Infisical `vektor-deploy` / prod | Deploy job, which puts them into the container configuration as `INFISICAL_UNIVERSAL_AUTH_CLIENT_ID` and `INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET`: the Infisical CLI reads these names itself |
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` | GitHub environment `release` | APK signing job |
| `KUMA_PUSH_URL` | Root-only file on the node | Backup job |
| Cloudflare DNS token (exists already) | Root-only file on the nginx host | Certificate renewal |

Not secret, set in the container environment: `VEKTOR_HTTP_PORT=3000`, `VEKTOR_TRUSTED_PROXY=<nginx-ip>`, `INFISICAL_API_URL`, `INFISICAL_PROJECT_ID`.

| Identity | Sign-in | Rights |
|---|---|---|
| `vektor-prod` (application) | Universal Auth | Viewer of `vektor` only |
| `vektor-deploy` (deploy job) | OIDC: own `aud`; claims `project_path`, `ref_type=branch`, `ref=master`, `ref_protected=true` | Viewer of `vektor-deploy` only. It holds the application identity's secret, so a compromised deploy job can get `DATABASE_URL` (§11) |
| Proxmox user for this deploy | API token | The existing CI role on this pool, the application VLAN and the two storages (rights on the container id itself disappear when it is destroyed) |
| PostgreSQL role `vektor` | Password | Owner of database `vektor`; no superuser, no `CREATEDB`, no `CREATEROLE`. `pg_hba.conf`: this role only to this database and only from `<app-ip>`; no other role to this database over the network |

## 8. Backup and restore

- A root job on the node, daily at 03:30. It stops if the backup disk is not mounted, then runs `pg_dump -Fc` of `vektor` inside the PostgreSQL container and writes to a temporary name in a root-only directory.
- The dump counts only if `pg_dump` ended with 0 **and** `pg_restore -f /dev/null` read the file to the end (a list of its contents would not notice a cut file). Then it is renamed, files older than 14 days are deleted, and an Uptime Kuma push monitor is called (interval 26 h).
- Data deleted by a user leaves the backups within 15 days while backups succeed. The app says so before account deletion (UC-25). No other job may copy the shared PostgreSQL container or its data disk for longer; this is checked before the first real use and when any backup is added in the homelab.
- No notifications are configured: a missed backup is visible only in Uptime Kuma, so the maintainer looks there (§11).
- Up to 24 h of data can be lost. The disk is in the same machine: loss of the whole machine, theft or fire loses both the data and the backups (accepted, §11).

**Restore**

1. Stop the Vektor container.
2. If the damaged database can be read, write down the accounts that are in the dump but no longer in it, and the accounts whose password changed after the dump (`auth_events`).
3. Rename the damaged database, create an empty `vektor` with the same owner, **revoke `CONNECT` from `PUBLIC` again**, and run `pg_restore --no-owner --role=vektor --exit-on-error`.
4. End every session: `update sessions set ended_at = now(), end_reason = 'terminated' where ended_at is null;`. Without this step devices hold a later sync position than the restored server and would silently miss changes.
5. Keep the public address closed (444 in the virtual host), start the container, check `/health` from inside. Run `reset-password` for the accounts whose password changed, or for all accounts if step 2 was impossible: a dump brings old passwords back.
6. For every account deleted after the dump, delete it again while the public address is still closed. The apps cannot be used here (they accept only `https://`), so the maintainer calls the API from the home network at `http://<app-ip>:3000`: `reset-password`, then `POST /v1/auth/login` with the temporary password, `POST /v1/auth/password`, `DELETE /v1/me`. Passwords are read from standard input, not typed into the command.
7. Open the public address. Every device signs in again and downloads a full copy. Records not sent before the restore and the original notification texts on the phones are lost.
8. Drop the damaged database within 14 days.

A trial restore into `vektor_restore_check` (revoke included) is done before the first real use and then every 6 months: compare row counts per table, then drop it.

## 9. Administration

User management (UC-27) is done from the node: `pct exec <ctid> -- vektor-admin create-user <login>`, `reset-password <login>`, `list-users`. The temporary password is printed once.

## 10. Checks

| Scenario | Check | Expected |
|---|---|---|
| S-30 | Push a `v*` tag | Release has the APK, desktop builds, checksums and the image digest |
| S-30a | `unzip -l vektor-<version>.apk \| grep ' lib/'`, `ls -l`, `aapt2 dump badging` on the released file; install it over the previous release. In CI: an APK without a library, with one more, with another architecture, over the size or with the version of another tag | Only the six libraries of design D-24 in `lib/arm64-v8a/`, at most 40,000,000 bytes, `versionName` and `versionCode` of the tag; the data, the session and the access to the notifications are still there. Each of the wrong ones is refused before the signature |
| S-31 | Run the deploy job with that digest | Job green, `/health` 200, Kuma up |
| S-31a | Stop the PostgreSQL access of the role `vektor` for a moment and deploy | Previous digest is started again, `last_good` in the description is unchanged, job red |
| S-31b | Input that is not a digest, or a digest followed by a second line | Job stops, the container is untouched |
| S-31c | A valid digest of an image that `release.yml` did not sign | Job stops, the container is untouched |
| S-31d | Cancel the job right after the destroy, run it again | `last_good` is known, the new version runs |
| S-32 | Run the backup job by hand | New dump in the directory, Kuma push up |
| S-32a | Trial restore (§8) | Row counts match, `PUBLIC` cannot connect |
| S-32b | No dump for 26 h | The monitor is down |
| S-32c | A dump cut to half its size, checked by the job | Not renamed, nothing deleted, no push |
| S-33 | Stop the container | The monitor is down, and up after the start |
| — | 25 quick requests to `/v1/auth/login`, also from several addresses of one IPv6 /64 | 429 from the proxy; logout still works |
| — | `pct exec <ctid> -- vektor-admin list-users` | Works without typing any secret |
| — | Connect as role `vektor` to another database, and as another role to `vektor` | Both refused |
| — | Search the deploy job log for the secret values | Nothing found |
| — | A job on an unprotected branch of `vektor-deploy` asks for the same `aud` | Infisical refuses the sign-in |
| — | List all backup and snapshot jobs of the homelab | None keeps the shared PostgreSQL longer than 14 days |
| — | Open the web version through the public address | No CSP violation; `/v1/*` and `/health` answer a non-browser client without a challenge |
| — | `apksigner verify --print-certs` on the released APK | The fingerprint from the README |
| — | Sign in with a forged `X-Forwarded-For` | The sign-in log has the real address |
| — | Reboot the node | The container starts by itself, health 200 |

## 11. Residual risks

| Risk | Why accepted |
|---|---|
| Cloudflare terminates TLS and can technically read passwords and amounts | User decision, 2026-12-23: phones sync from any network without a VPN |
| Backups are only in the same machine | User decision, 2026-12-23. A user can also export their data (UC-25) |
| The application role can change its own schema | User decision, 2026-12-23: migrations at start. The role is limited to its own database |
| Backups are not encrypted | Root-only directory; whoever has root on the node can read the live database too |
| Traffic nginx → server and server → PostgreSQL is not encrypted | Internal VLANs with firewall rules between them |
| The application identity's secret is in the container configuration | Needed to start; it opens only the `vektor` project; readable by node administrators |
| A compromised server process can read that secret from `/proc/1/environ`, because it runs as the same user as PID 1 | It already holds `DATABASE_URL`, the only secret this identity opens. After a break-in: revoke the identity `vektor-prod` in Infisical, change the password of the role `vektor`, deploy with a new identity |
| Containers in the application VLAN can reach the server directly and skip the per-IP limit | All of them are the maintainer's; a session is still required, the limit per login still works, `X-Forwarded-For` is trusted only from nginx |
| A missed backup or an outage sends no notification | User decision, 2026-12-23: the maintainer looks at Uptime Kuma |
| A stranger who knows a login can keep its sign-in locked | User decision, 2026-12-23: signed-in devices keep working; the administrator gives logins that are hard to guess |
| A botnet can fill the sign-in log and the attempt counters with made-up logins | The limit per address slows it down; each lock is logged once; rows are deleted after 90 days |
| A compromised deploy job or homelab runner reaches the database | The job chooses the image and holds the application identity's secret; only the maintainer can start it |
| Whoever controls the maintainer's GitHub account can publish a signed malicious release | One maintainer, no second approver; the account has a passkey or a hardware key |
| Images of all applications share one storage on the node, and any CI identity can overwrite them | All identities belong to the maintainer |
| After the first ledger in a second currency v1.0.0 must not run any more (§3, rule 6), and only the order of §6 and the maintainer prevent it: the deploy job takes every signed digest, also that of v1.0.0, and `/health` stays 200 while one user does not synchronize and amounts can be stored in the wrong currency | Decision of the orchestrator, to be confirmed by the user: one maintainer, a few users, one such release. The way out is a deploy of the newer image; records that were stored wrong in between are found in the history of the ledger and corrected by hand |
| Linux and macOS builds have no platform signature | `SHA256SUMS` is signed; learning project |
| If the damaged database cannot be read, an account deleted after the dump comes back | Up to 24 h of deletions with the newest dump, up to 14 days with the oldest; its password is reset, so nobody can sign in |
| SSH of the node is reachable from the internet | Existing homelab setup: keys only, no passwords. Outside this plan |

## 12. Setup

Commands with real values are kept with the private deploy repository.

**Maintainer, once**

1. Proxmox: check that `<ctid>` and `<app-ip>` are free; create the pool, user, token and access rights.
2. PostgreSQL: role and database `vektor`, `CONNECT` revoked from `PUBLIC`, the `pg_hba.conf` lines of §7 above the general ones, reload.
3. Infisical: projects `vektor` and `vektor-deploy`, the two identities, the secrets of §7.
4. GitLab: private project `vektor-deploy` with protected `master`; the Infisical URL, the ids and the cluster CA are in its files, none of them is secret; "Minimum role to use pipeline variables" is "No one allowed".
5. GitHub: environment `release` with approval, rules for `master` and `v*` tags, approval for outside contributors, the signing secrets, then the variable `APK_SIGNING=on`; after the first push make the GHCR package public.
6. Router: check that the rules nginx → `<app-ip>`:3000, `<app-ip>` → PostgreSQL :5432, `<app-ip>` → nginx :443 and node → Uptime Kuma :3001 exist. Add a missing one **before** the general drop between VLANs and check its packet counter.
7. nginx: certificate with the reload hook, the virtual host of §4, reload; then check every other site through Cloudflare.
8. Cloudflare, after step 7: proxied record for `<domain>`; mode Full (strict); no challenge for `/v1/*` and `/health`, because the apps cannot solve one; Rocket Loader, Web Analytics, email obfuscation and other script injection off for this host.
9. Start the first deploy, create the first user.
10. Uptime Kuma: the `/health` monitor by the setup script, the push monitor by hand (the script does not support this type).
11. Backup: directory, script, schedule; first run by hand; trial restore.

**In the repositories (implementation plan)**

- Here: `Dockerfile`, `entrypoint.sh`, the `vektor-admin` wrapper, `.github/workflows/ci.yml` and `release.yml`, `/health`, serving the web build with headers, the `Migrator` rules of §3.
- `vektor-deploy`: `.gitlab-ci.yml`, deploy script, virtual host file, backup script, setup commands.
- Infrastructure repository: monitor entry for Vektor, with the maintainer's consent.
