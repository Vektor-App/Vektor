# Vektor — Implementation plan

Behaviour: `docs/spec.md`. Names and contracts: `docs/design.md` (§ numbers below refer to it). Tests: `docs/scenarios.json`. Deployment: `docs/deploy.md`. Screens: `docs/ui.md`, `docs/ui/tokens.json`, `docs/ui/screens/`.

One phase is one work session (0.5–1 day). How far the product gets:

- The first APK (phase 24, installed for real use at the end of phase 25) is a manual balance tracker: sign-in, setup, balances, "can spend", entry, edit and delete of manual transactions, review of large items, offline. It knows nothing of payments, events and savings, so "can spend" is higher than it will be, and there is no forecast.
- Income and the forecast arrive with phase 28. "Can spend" ignores mandatory payments until phase 30, events, the "people and unexpected" line and the reserve until phase 32, and savings contributions until phase 35, so until then it is higher than it will be.
- Between phase 28 and phase 41 there is no way to confirm a payout: once the expected date passes, the feed shows "payout delayed" and no "per day".
- Confirming a payout arrives with phase 41. Manual use is complete from phase 43 (periods close, the review queue for manual entries).
- Bank notifications work from phase 53, with the unrecognized and duplicate cards already there; statement import from phase 57.
- Optional modules (UC-19…UC-23) start at phase 62 and end with phase 69.

## Rules for every phase

- Tests are written in the same phase as the code; a new test is first red, then green. A phase is closed only when its tests are green.
- Code rules (D-16): no `flutter_hooks`; `initState`, `didChangeDependencies`, `build` have no side effects. Data comes from streams of services in `AppScope` through `StreamBuilder`; one-off async work starts in the event handler, the `Future` is stored with `setState` and shown with `FutureBuilder`; navigation and snackbars happen in the same handler after `await`, guarded by `context.mounted` (§4.6 table).
- Minimum code: only what the phase lists. No configuration or abstractions beyond design §4 and §9.
- Commits and pushes are made only with the user's consent. Steps marked `👤 user` are done by the user.
- Branches, commit and PR titles follow the convention checks added in phase 1.
- Secrets never enter a repository; only `server/.env.example` with names.
- Each test of a scenario is named after it: `test('S-9a: …')`. Security tests of §12 keep their §12 names.
- A test that needs rows in the past seeds them in the database (§13 Determinism); time comes only from `Clock`, randomness only from `RandomSource`.
- Every online-only action shows "server connection needed" without sending (AC-69, AC-195), with the shared refusal block of phase 17.
- A phase that adds or changes any `LocalDb` table raises the schema version (§4.6); a local-only table is created by the migration. A `FeedView` field missing in the JSON decodes to its empty value (§4.1).
- A phase that adds a table of user data adds it to account deletion and export once phase 61 exists.
- From phase 25 on, a release may be made after any phase that leaves the app complete for the user. Order: deploy the server, then install the APK (an older server rejects unknown commands, and a rejected offline record becomes "not sent").

### Verify commands

All commands run from the repository root unless they start with `cd`. Database tests need a local PostgreSQL 17:

```
docker run -d --name vektor-test-pg -e POSTGRES_HOST_AUTH_METHOD=trust -e POSTGRES_DB=vektor_test -p 127.0.0.1:5433:5432 postgres:17
export TEST_DATABASE_URL='postgres://postgres@127.0.0.1:5433/vektor_test?sslmode=disable'
```

- `lefthook run pre-commit --all-files` — format, analyze, static checks, unit tests.
- `(cd app && flutter test --exclude-tags harness,golden test)` — app unit and widget tests; the capture harness (tag `harness`) needs the server, goldens (tag `golden`) are produced on Linux only.
- `tool/with_server.sh <command>` — builds and starts the `server` binary on `TEST_DATABASE_URL`, runs the command with the server URL passed as `--dart-define`, stops the server (added in phase 2).
- `scenarios.py tests app server packages --only <ids>` — every listed e2e / integration ID has a test. The script is a local tool, not part of this repository.

CI runs the same test commands on every PR; desktop e2e uses `-d linux` under `xvfb-run` there and `-d macos` locally.

---

## Phase 1 — Repository skeleton, conventions, static checks

**Goal:** an empty workspace passes all static checks locally and in CI.
**Covers:** D-1, D-16 and D-17 static rules, T-E3, §12 CI security checks (without the release APK manifest).
**Depends on:** —

**Files / modules:**
- `pubspec.yaml` — pub workspace `packages/*`, `server`, `app`; dev dependencies for `tool/`
- `packages/vektor_core/`, `packages/vektor_sync/`, `server/`, `app/` — empty libraries and the folder tree of design §10; `app` created for android, ios, macos, linux, web
- `analysis_options.yaml` — `lints/recommended`, `strict-casts`, `strict-inference`, `strict-raw-types`
- `tool/code_rules.dart` (package `analyzer`), `tool/check_fixtures.dart`, `tool/test/`
- `tool/semgrep/vektor.yml`, `.config/lefthook.yml`, `.github/renovate.json`, `server/.env.example` (§9)
- `.github/pull_request_template.md` (from the kit MR template), `.github/workflows/conventions.yml`, `.github/workflows/ci.yml`

**Steps:**
1. Install locally: `lefthook`, `gitleaks`, `semgrep`, `osv-scanner`, `actionlint`, `zizmor`.
2. Create the workspace; `environment.sdk` `^3.14.0`; exact dependency versions, lockfiles committed. Application id on Android, iOS and macOS `app.vektor` (§4.6); Kotlin sources in `app/android/app/src/main/kotlin/app/vektor/`. Add no CLAUDE.md or similar files.
3. `tool/code_rules.dart`: fails on a `flutter_hooks` dependency; on an `initState` / `didChangeDependencies` body with anything but `super.…()` calls and assignments of constructor calls; on `scoped_db_query_outside_store` (D-17); on an import of a `testing.dart` from `server/lib`, `server/bin`, `app/lib`, `packages/*/lib` (other than `testing.dart` files).
4. `ci.yml` jobs `static` (format, analyze, code rules, semgrep, grep of §12 "Forbidden code", Android manifest grep, fixtures check, gitleaks, actionlint, zizmor) and `audit` (`osv-scanner` on every lockfile, Gradle dependency locking on). Actions pinned by SHA, Flutter 3.50.0, `permissions: contents: read`, `persist-credentials: false`, cancel-in-progress only for PRs, weekly scheduled `audit`.
5. `conventions.yml` on `pull_request` (also `edited`): PR title, branch name, commit subjects with the regexes of the kit's `gitlab-ci-conventions.yml`, values taken from `env`, not interpolated into the script.
6. Android manifest: `allowBackup="false"`.
7. `.config/lefthook.yml` pre-commit: format, analyze, code rules, unit tests of changed packages (app: `--exclude-tags harness,golden`). No pre-push.
8. `👤 user` Enable Renovate for the repository.

**Tests that must go green:**
- Unit: `tool/test/code_rules_test.dart` — each rule fails on a violating sample and passes on a clean one.

**Verify:** `dart pub get` (or `flutter pub get`), `lefthook run pre-commit --all-files` → green; `dart test tool/test`; `semgrep --config tool/semgrep --error`; `actionlint`; `zizmor .github/workflows`; `gitleaks dir .`. `👤 user` opens a PR: `conventions`, `static`, `audit` green.

**Not in this phase:** any server or UI behaviour.

## Phase 2 — Walking skeleton: server health and first e2e

**Goal:** the server binary migrates and answers `/health`; the app starts and reaches it.
**Covers:** S-29d, design §4.4 `/health`, §5 `Migrator`, T-I6 (logs).
**Depends on:** 1.

**Files / modules:**
- `packages/vektor_core/lib/src/time/` — `Clock`, `SystemClock`; `lib/testing.dart` — `FakeClock`
- `server/bin/server.dart`; `server/lib/src/store/` — `Db`, `Migrator`; `server/lib/src/http/` — `HttpApi`
- `app/lib/main.dart` — one screen calling `/health` (replaced in phase 13); `app/macos/Runner/*.entitlements`
- `tool/with_server.sh`; `server/dart_test.yaml` (`concurrency: 1` for database suites)

**Steps:**
1. `Migrator`: `schema_migrations`, all pending `server/migrations/NNN_name.sql` in one transaction, unknown applied migrations ignored; wait for the database 3 attempts, 2 s apart.
2. `HttpApi` (shelf): `GET /health` (PostgreSQL check with 2 s timeout, result cached 5 s, `no-store`, reason only in the log).
3. Logging: method, path, status, ms, user id; never bodies or `Authorization`; errors log type and code; `DATABASE_URL` redacted. Handle SIGTERM.
4. macOS entitlement `com.apple.security.network.client` in debug and release (§4.6).
5. `ci.yml`: `test` (PostgreSQL 17 service, database `vektor_test`: unit, integration, security, contract, server e2e), `e2e-desktop` (xvfb).

**Tests that must go green:**
- E2E: `S-29d` server starts while the database is down → 200 — `server/test/e2e/startup_test.dart`
- E2E: app starts and shows "server is up" — `app/integration_test/desktop/smoke_test.dart`
- Integration: migrations applied once; an unknown applied migration does not stop the start
- Security: `test_request_log_has_no_body`, `test_error_log_redacts_db_url`

**Verify:** `lefthook run pre-commit --all-files`; `(cd server && dart test -j 1 test/integration test/security test/e2e)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/smoke_test.dart -d macos)`; `scenarios.py tests app server packages --only S-29d`.

**Not in this phase:** web build (3), auth, any domain code, the image.

## Phase 3 — Web build, security headers, browser check

**Goal:** the server serves the web build with the security headers and no CSP violation.
**Covers:** deploy §3 (web build, headers), §5 job `web`.
**Depends on:** 2.

**Files / modules:** `server/lib/src/http/` (static files), `tool/web_check/` (Playwright, own `package.json` and `package-lock.json`)

**Steps:**
1. Static `web/`: unknown `GET` outside `/v1/` → `index.html`, unknown `/v1/*` and other methods → 404; every header of deploy §3 on every response, errors included.
2. Web build with `--no-web-resources-cdn`, fallback fonts served from the same origin.
3. `tool/web_check/`: Playwright opens the build served by the real server and fails on any CSP violation (deploy §5); later phases add their flows to it.
4. `ci.yml` job `web` (`npm ci`); `osv-scanner` and Renovate cover its lockfile.

**Tests that must go green:**
- Integration: headers on success and error responses; 404 rules
- E2E (web): the page loads with no CSP violation

**Verify:** `(cd server && dart test -j 1 test/integration)`; `(cd app && flutter build web --release --no-web-resources-cdn)`; `(cd tool/web_check && npm ci && npx playwright test)`.

**Not in this phase:** drift worker (13), PDF (55).

## Phase 4 — Android toolchain, Patrol smoke, merged manifest check

**Goal:** a Patrol test runs on an emulator locally and in CI; the release APK manifest is checked.
**Covers:** T-I10, T-I9 (manifest, extraction rules), §13 Android runner.
**Depends on:** 2.

**Files / modules:**
- `app/android/app/src/main/AndroidManifest.xml`, `res/xml/data_extraction_rules.xml`, debug and profile network config for `http://localhost` (§9)
- `app/integration_test/android/smoke_test.dart`, `tool/e2e_android.sh`, `tool/check_apk_manifest.sh`

**Steps:**
1. Install locally: Android SDK `platform-tools` (adb on PATH), emulator and a system image; `dart pub global activate patrol_cli` with the version matching the `patrol` dependency.
2. `tool/e2e_android.sh`: `adb reverse` for the server port, then `patrol test` of the given file (run under `tool/with_server.sh`).
3. `INTERNET` in the main manifest (the Flutter template has it only for debug and profile); `allowBackup="false"`, `dataExtractionRules` and `fullBackupContent` exclude everything, every component `exported="false"` except the launcher activity.
4. `ci.yml`: `e2e-android` (`./gradlew :app:lint`, then KVM udev rule and emulator); the merged-manifest check on the release APK (`apkanalyzer manifest print` against the T-I10 allowlist; `INTERNET`, `allowBackup="false"` and the extraction rules required; `QUERY_ALL_PACKAGES`, any allowed cleartext traffic and any patrol/test component fail).

**Tests that must go green:**
- E2E: app starts on the emulator and shows "server is up"
- Security: source manifest grep and merged-manifest check (T-I10) — fails when a test component is added by hand

**Verify:** `tool/with_server.sh tool/e2e_android.sh integration_test/android/smoke_test.dart`; `(cd app && flutter build apk --release) && tool/check_apk_manifest.sh`; CI job `e2e-android` green.

**Not in this phase:** the notification listener.

## Phase 5 — Server image and `release.yml`

**Goal:** a `v*` tag publishes a signed server image and its digest.
**Covers:** deploy §3 (image, entrypoint, rollback rules), §5 (`verify`, `image`, `publish`, `compat`), T-S5.
**Depends on:** 3.

**Files / modules:** `Dockerfile`, `entrypoint.sh`, `vektor-admin` wrapper, `.github/workflows/release.yml`, job `compat` in `ci.yml`, `server/bin/admin.dart` (stub, filled in phase 8)

**Steps:**
1. `Dockerfile` copies prebuilt `server` to `/app/bin/server`, `migrations/` to `/app/migrations/`, `vektor-admin`, `web/`, `entrypoint.sh`, Infisical CLI 0.46.1 with checksum; base `debian:trixie-slim` by digest; CA certificates only; non-root `USER`; `STOPSIGNAL SIGTERM`.
2. `entrypoint.sh`: loop — Infisical login, `infisical run` the server, wait 5 s after exit; forward SIGTERM; client secret through the environment, not as an argument, removed from the server's environment.
3. Wrapper `vektor-admin`: machine identity from `/proc/1/environ`, `DATABASE_URL` from Infisical.
4. `release.yml`: `verify` (tag on a `master` commit with a green `push` run of `ci.yml`), `image` (build, Trivy blocks fixable high/critical, push to GHCR, keyless `cosign` signature), `publish` (GitHub Release with the digest). No caches restored; permissions per job as in deploy §5.
5. `compat`: previous release against the new schema → `/health` 200; skipped while there is no release. Weekly Trivy scan of the latest release image.

**Tests that must go green:**
- Ops: the built image starts locally against the test database (with `infisical run` bypassed by overriding the entrypoint) and `/health` is 200.

**Verify:** `actionlint && zizmor .github/workflows`; `(cd app && flutter build web --release --no-web-resources-cdn)`; `dart compile exe --target-os linux --target-arch x64` for `server/bin/server.dart` and `server/bin/admin.dart`; `docker build --platform linux/amd64 -t vektor-server .`; `docker run --rm --platform linux/amd64 --entrypoint /app/bin/server -p 3000:3000 -e VEKTOR_HTTP_PORT=3000 -e DATABASE_URL='postgres://postgres@host.docker.internal:5433/vektor_test?sslmode=disable' vektor-server`; `curl -fsS localhost:3000/health` → `{"status":"up"}`.

**Not in this phase:** APK and desktop artifacts (phase 24).

## Phase 6 — First deploy of the "hello" server

**Goal:** the public address answers `/health` 200 from the container recreated by digest.
**Covers:** S-31, S-31a, S-31b, S-31c, S-31d, S-33, T-S5, T-E4, T-D4, T-S6.
**Depends on:** 5.

Already prepared (not repeated here): Proxmox pool, user and access rights; PostgreSQL role, database and `pg_hba` lines; Infisical projects, identities and the secrets of deploy §7; the empty `vektor-deploy` project and its CI variables; nginx virtual host, certificate and error log; backup script, schedule and push monitor; GitHub environment `release` and the `master` ruleset.

**Files / modules (private `vektor-deploy`):** `.gitlab-ci.yml`, deploy script, `nginx/vektor.conf` and `backup/vektor-backup.sh` (exist in the local clone), setup commands, `.gitlab/merge_request_templates/Default.md`, convention jobs.

**Steps:**
1. `vektor-deploy`: one manual job on protected `master`, tag `docker`, `resource_group: deploy`, `interruptible: false`, image pinned by digest; convention jobs limited to merge requests by job-level `rules` so they do not block the deploy job.
2. Deploy script: steps 1–8 of deploy §6 exactly, including the digest format check, `cosign verify`, both tars on the node before the destroy, `last_good`, optional `PREVIOUS_DIGEST`; secrets and Proxmox request bodies never printed.
3. `👤 user` GitHub: ruleset for `v*` tags (maintainer creates, nobody moves or deletes), required CI checks on `master`, approval for outside contributors.
4. `👤 user` Cloudflare: proxied record for `<domain>`, mode Full (strict), no challenge for `/v1/*` and `/health`, script injection features off.
5. `👤 user` Check that the router rule nginx → `<app-ip>`:3000 covers the new container (packet counter), and the other rules of deploy §12 step 6.
6. `👤 user` Push the first `v*` tag; make the GHCR package public.
7. `👤 user` Run the deploy job with the digest (`vektor-deploy`). The OIDC sign-in is proven here for the first time.
8. `👤 user` Uptime Kuma `/health` monitor by the setup script (entry in the infrastructure repository, with the user's consent).
9. `👤 user` Push a second `v*` tag, so that a previous release exists for `S-31a` and `compat`.

**Tests that must go green (ops, deploy §10):**
- `S-31` job green, `/health` 200 by the public address; `S-31a` PostgreSQL access of `vektor` stopped → previous digest runs, job red (needs a second release); `S-31b` wrong input → untouched; `S-31c` unsigned digest → untouched; `S-31d` job cancelled after destroy, rerun succeeds; `S-33` monitor down when the container is stopped, up again.
- Ops: deploy §10 rows — 25 quick logins → 429 (repeat in phase 9), search of the job log for secrets, unprotected-branch `aud` refusal, node reboot, database role isolation.

**Verify:** `👤 user` `curl -fsS https://<domain>/health` → `{"status":"up"}`; deploy job log; Kuma up.

**Not in this phase:** creating users (phase 8), backup checks (phase 25).

## Phase 7 — Core values, commands, plan data

**Goal:** `vektor_core` holds money, dates, errors, the command codec base and validated plan item data.
**Covers:** S-4f, S-4h; design §4.1, §9 limits; D-4, D-8.
**Depends on:** 1.

**Files / modules (`packages/vektor_core/lib/src/`):** `money/` (`Money`, `Currency`, `currencies`), `time/` (`LocalDate`, `SnapshotMoment`), `random/` (`RandomSource`, `SecureRandomSource`; `SeededRandomSource` in `testing.dart`), `DeviceId`, `errors/` (`DomainError` with all codes of §8), `limits.dart`, `commands/` (`Command`, `CommandId`, `CommandCodec` with `UpdateSettings`, `CreateAccount`), `assignment/` (`Assignment`), `plan/` (`PlanItemData` and all variants of §4.1, `validate()`, `PriorityRef`, `ItemRef`, `DeviationChange`, `ClosingMark`)

**Steps:**
1. `Money`: `+`, `-`, `*(int)`, `divCeil`, `divFloor`, `isNegative`; `CurrencyMismatch`.
2. `IncomeValue.amount()` rounds `rate × hours` half-even to the minor unit; `ExpectedIncome.validate` → `cautiousAboveUsual`.
3. `CommandCodec.decode`: known type, no unknown fields, enums, limits of §4.1 → `invalidPayload(field)`. Wire `type` = class name in lowerCamelCase, also for the other sealed types of §4.1 (§4.3). Later phases add their command types here, with validation and a codec test.

**Tests that must go green:**
- Unit: `S-4f` half-even; `S-4h` cautious above usual; `Money` division and currency mismatch; `SnapshotMoment` ordering; `test_codec_rejects_unknown_fields_and_limits`

**Verify:** `lefthook run pre-commit --all-files`; `(cd packages/vektor_core && dart test)`.

**Not in this phase:** `Shares` (66), `StatementKey` and `ImportLine` (54), templates (46), `ProvisionalFeed` (20).

## Phase 8 — Sign-in core and `vektor-admin`

**Goal:** the administrator creates users; a user signs in, must replace the temporary password, signs out.
**Covers:** UC-27, UC-1 (server); S-29, S-29a, S-29b, S-29c, S-29e, S-2e, S-2h; D-6, D-15; T-S3, T-I4.
**Depends on:** 2, 7.

**Files / modules:**
- `server/migrations/` — `users`, `sessions`, `auth_events`, `login_throttle`
- `server/lib/src/auth/` — `AuthService` (`login`, `authenticate`, `changePassword`, `logout`, `createUser`, `resetPassword`, `listUsers`), `PasswordHasher`, `PasswordPolicy`
- `server/lib/src/admin/` — `AdminCli`; `server/bin/admin.dart`
- `server/lib/src/http/` — auth middleware, `TempPasswordGate`, `/v1/auth/login|password|logout`

**Steps:**
1. `PasswordHasher`: argon2id (pointycastle) m = 19 MiB, t = 2, p = 1, in `Isolate.run`, 2 concurrent, wait ≤ 2 s else 429 `loginBusy`.
2. Tokens 32 bytes and temporary passwords 16 characters (rejection sampling) from `RandomSource`; only SHA-256 of a token is stored; 72 h expiry; session of a temporary password ends at `temp_password_expires_at`.
3. `changePassword` checks `PasswordPolicy` and ends the other sessions; `authenticate` throws `SessionExpired` / `SessionTerminated` by end reason (V1).
4. `AdminCli`: `create-user`, `reset-password`, `list-users` through `AuthService` only; no password arguments; errors "login already exists", "user not found" with exit code 1.
5. Body limit 1 MiB for every route → 413, with a place for a limit per path (phase 54); passwords over 1,000 characters are not hashed. Routes that need a session are registered only in `SessionRouter`, which passes them the `AuthContext`.
6. `AuthLog` writes `auth_events` (`user_created`, login ok/failed/busy, password changed, session ended, reset); no passwords or tokens.

**Tests that must go green:**
- E2E: `S-29` printed once, first sign-in demands a change, reset ends sessions, list has logins and dates only — `server/test/e2e/admin_test.dart`; `S-29a`, `S-29b`
- Integration: `S-29c`, `S-2e`, `S-2h`
- Security: `S-29e` no sign-up or admin routes, `test_no_signup_or_admin_routes`, `test_raw_token_never_stored`, `test_hash_semaphore_returns_login_busy`, `test_auth_log_has_no_secrets`, `test_body_limit_413`
- Contract: `SeededRandomSource` and `SecureRandomSource` satisfy the same length and format checks

**Verify:** `(cd server && dart test -j 1 test/integration test/security test/e2e)`; `scenarios.py tests app server packages --only S-29,S-29a,S-29b,S-29c,S-2e,S-2h`. `👤 user` after the next deploy: `pct exec <ctid> -- vektor-admin create-user <login>` and `list-users` work without typing a secret.

**Not in this phase:** throttling, app screens.

## Phase 9 — Sign-in limits, time edges, sign-in log

**Goal:** brute force is throttled and every time limit of UC-1 holds at its edge.
**Covers:** S-2a, S-2c, S-2f, S-2i; T-S1, T-S2, T-D3, T-S6, T-R1.
**Depends on:** 8.

**Files / modules:** `server/lib/src/auth/` (throttle in `AuthService`, `AuthLog`), `server/lib/src/limits.dart`

**Steps:**
1. Throttle per login string (existing or not): 5 fails → 15 min, shared with current-password checks; reset on success and when the lock ends; `loginBusy` not counted. Order: throttle → `verify` (dummy hash for unknown logins) → temporary-password expiry.
2. Purge at server start and then every 24 h by a timer in `bin/server.dart`: `auth_events` older than 90 days, `login_throttle` rows with `locked_until` older than 1 day or without a new failure for 90 days, ended sessions other than `idle` after 180 days. The idle expiry, `last_seen_at` and the purge query of sessions come from phase 10, which was built first.
3. Client IP = `X-Forwarded-For` only from `VEKTOR_TRUSTED_PROXY`.
4. `resetPassword` deletes the `login_throttle` row of the login: the new temporary password works at once.
5. `👤 user` After the next deploy: deploy §10 checks of the proxy limit and of a forged `X-Forwarded-For`.

**Tests that must go green:**
- Integration: `S-2a`, `S-2c`, `S-2f`, `S-2i`; `test_wrong_current_password_locks_sign_in`, `test_reset_password_lifts_lock`, `test_failed_count_resets` (password change only; `S-2d` and `S-2n` also need account deletion, phase 61)
- Security: `test_unknown_login_same_response`, `test_session_end_reasons` (password changed, reset, temporary expired, unknown token, idle incl. 400 days; other rows added in phase 10 and phase 61), `test_xff_ignored_from_untrusted_peer`, `test_auth_events_purged_after_90_days`

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-2a,S-2c,S-2f,S-2i`.

**Not in this phase:** device list termination (phase 10).

## Phase 10 — Command pipeline

**Goal:** `POST /v1/commands` executes idempotent commands under a user lock.
**Covers:** S-2g, S-28f; D-4, D-5, D-17; T-T2, T-T4, T-T5.
**Depends on:** 8.

**Files / modules:**
- `server/migrations/` — `applied_commands`, `change_log`
- `server/lib/src/store/` — `ScopedDb`, `ChangeLog`, `RevNotifier.bump`, SQL per area
- `server/lib/src/commands/` — `CommandService`, `HandlerRegistry`, `CommandHandler<C>`, `handlers/settings.dart`, `handlers/sessions.dart`
- `packages/vektor_core/lib/src/commands/` — `TerminateSession`

**Steps:**
1. `CommandService.execute`: one transaction — `pg_advisory_xact_lock` (pair commands: both users in id order) → `applied_commands` → handler → `ChangeLog.record` (compacting) → rev → insert → commit → `RevNotifier.bump`. PG error → 503.
2. `ScopedDb.query` parameters only, called only from store functions; upserts have `user_id` in the conflict target.
3. Wire `AuthService` to the change log: every start or end of a session runs under the user's lock and records `sessions` with a rev bump; `last_seen_at` does not bump the rev (§4.5).

**Tests that must go green:**
- Integration: `S-2g`, `S-28f`
- Security: `test_session_end_reasons` (logout, terminated, 180-day purge)

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `semgrep --config tool/semgrep --error`; `scenarios.py tests app server packages --only S-2g,S-28f`.

**Not in this phase:** `/v1/sync` (11), the 16 MiB import limit (54).

## Phase 11 — Sync endpoint

**Goal:** `GET /v1/sync` returns a user's own changes with long-poll.
**Covers:** S-2l; D-3, D-17; T-T1, T-D2, T-I7.
**Depends on:** 10.

**Files / modules:** `server/lib/src/store/` (`ReplicaCodec`, `ChangeLog.since`, `RevNotifier.wait`), `server/lib/src/http/`, `packages/vektor_core/lib/src/sync/` (`SyncBatch`, `Change`)

**Steps:**
1. `/v1/sync`: ≤ 1,000 changes per batch, `hasMore`, `since=0` full replica, wait ≤ 25 s, one long-poll per session. `RevNotifier.wait` is called, and so listens, before `rev` is read from the database: a commit between the two is not missed.
2. `ReplicaCodec` column whitelist (`users`: login and settings; `sessions` without `token_hash`).
3. S-2l test builds its command list from the sealed `Command` type and fails for a type without a foreign-id fixture; each later command adds its fixture.

**Tests that must go green:**
- Security: `S-2l`
- Integration: paging, compaction, empty answer after the wait; a command committed after `wait` is called and before `rev` is read is answered at once

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`.

**Not in this phase:** `FeedView` (16), export (61).

## Phase 12 — `vektor_sync`

**Goal:** a pure Dart client signs in, sends commands, keeps a replica and long-polls.
**Covers:** S-28g; design §4.2; D-3.
**Depends on:** 11.

**Files / modules (`packages/vektor_sync/lib/`):** `ApiClient` (`login`, `changePassword`, `logout`, `command`, `sync`; other methods in phase 54 and phase 61), `ReplicaStore`, `MemoryReplicaStore` (`testing.dart`), `SyncEngine` (`submit`, `record`, `flush`, `run`, `stop`, `status`, `onWipe`)

**Steps:**
1. `submit` online only, throws `ConnectionNeeded` offline; `record` enqueues then `flush` in creation order, one at a time; network error → backoff 2 s ×2 up to 60 s; 401 → stop; 422 → `markFailed`.
2. `run`: long-poll; collects pages until `hasMore` is false, then applies them with one `applyBatch` in one transaction, so half a command is never shown; restarts at once after a batch and after an empty answer at the end of `wait`; an empty answer (no changes, `hasMore` false) that came before `wait` was over is followed by a pause of 2 s, so two browser tabs with one session do not end each other's wait in a tight loop; `SessionTerminated` → `onWipe`. A 429 without a JSON body is treated as `loginBusy`.
3. Contract suite for `ReplicaStore` run against `MemoryReplicaStore` (`LocalDb` joins in phase 13).

**Tests that must go green:**
- Integration: `S-28g` — `server/test/e2e/sync_test.dart`
- Contract: `ReplicaStore` suite, incl. `applyBatch` applies all or nothing
- Unit: backoff sequence and flush stop conditions; after an empty answer before the end of `wait` the next request comes 2 s later, after one at the end of `wait` and after a batch at once (`FakeClock`, held timers, no real waiting); pages with `hasMore` change nothing in the store before the last one, and a failed page leaves the old data and `rev`

**Verify:** `(cd packages/vektor_sync && dart test)`; `(cd server && dart test -j 1 test/e2e/sync_test.dart)`; `scenarios.py tests app server packages --only S-28g`.

**Not in this phase:** offline scenarios with records (21).

## Phase 13 — App foundation

**Goal:** the app has the theme, both languages, the local database and secure preferences.
**Covers:** S-3f, AC-176; D-11, D-16, D-18; T-I6, T-I9.
**Depends on:** 12.

**Files / modules (`app/lib/`):** `src/ui/` (`AppScope`, theme, shared widgets of `ui.md` "Components": `AppCard`, `SunBlock`, `WarningBlock`, `LabeledField`, `AmountField`, `Chip`, `Pill`, `EmptyState`), `src/local/` (`LocalDb`, `SessionPrefs`), `l10n/app_en.arb`, `app_ru.arb`; `assets/fonts/` Nunito with its licence; web assets for drift WASM

**Steps:**
1. Theme from `tokens.json`: `ColorScheme` and `TextTheme` light and dark, `ThemeExtension` for `sun`, `rail`, `ok`, `warn` and their soft pairs; radii, spacing, touch target 44.
2. `l10n.yaml` with `untranslated-messages-file`; the `static` job and lefthook fail if it is not empty.
3. `LocalDb` (drift, `build_runner`): replica tables, `feed_cache`, `outbox`; a replica row keeps its raw JSON, a row that cannot be read is skipped (§4.3); one file per `sha256(serverUrl + "\n" + login)`; `watchFeed()` cached; `wipe()`. iOS: excluded from backup.
4. `SessionPrefs`: token in secure storage, memory only without a keyring; `serverUrl`, `login`, `deviceId` in a plain file. `https://` required except `http://localhost` in debug and profile (§9). An address with a path, a query or a user name is refused here: the assert in `ApiClient` does not work in a release build.
5. `AppScope` owns services and an `AppLifecycleListener`, both created in `main()` before `runApp`.
6. `LocalDb` upgrade (§4.6): unknown entities in a batch are skipped; a higher schema version recreates replica tables and `feed_cache` and sets `rev` to 0; `outbox` (and later `original_notifications` and `template_samples`) are migrated, never dropped; a new local-only table is created by the migration. The web build has the drift worker and SQLite as files of their releases; a test compares them with the locked versions.
7. The macOS release build has no platform signature: check that `flutter_secure_storage` works in it (Keychain access); if not, the "no keyring" rule of `SessionPrefs` applies.
8. `app/dart_test.yaml` declares the tags `harness` and `golden`.
9. Fonts: check that the sign of every currency in `currency.dart` is drawn on the web (`₴` is in neither Roboto nor the fallback fonts of phase 3); if Nunito lacks one, add a Noto Sans file. The browser check fails on a 404 under `/fonts/` while all the signs are on screen.

**Tests that must go green:**
- Static: `S-3f` — removing one RU key fails the check (AC-176)
- Unit: a schema upgrade keeps the outbox and resets `rev`; an unknown entity is skipped; a row with an unknown `type` or enum value is kept in the replica and skipped by the streams, the other rows are shown
- Contract: `ReplicaStore` suite on `LocalDb`
- Security: `test_no_keyring_keeps_token_in_memory_only`, `test_token_not_in_localdb`, `test_client_rejects_http_url`

**Verify:** `(cd app && flutter gen-l10n && dart run build_runner build && flutter test --exclude-tags harness,golden test)`; `lefthook run pre-commit --all-files`; `(cd app && flutter build macos --release)`, then sign-in token survives a restart or stays in memory; `(cd tool/web_check && npx playwright test)` → no CSP violation with the drift worker.

**Not in this phase:** screens with data.

## Phase 14 — UC-1: sign-in, new password, devices

**Goal:** a user signs in from the app, sets a password, sees and terminates devices, signs out.
**Covers:** S-2, S-2b; AC-70; screens 1, 2, 39, 36 (skeleton), 40 (sign out with unsent records).
**Depends on:** 9, 11, 13.

**Files / modules:** `app/lib/src/ui/auth/` (sign in, new password, devices), `ui/more/`, `app/lib/src/local/sign_out.dart` (`SignOut.run`, `wipeAfterTermination`), `server/test/support/seed_server.dart`

**Steps:**
0. Decided by the orchestrator, to be confirmed by the user: a second sign-in from the same device keeps both sessions. The list shows one row for each `deviceId` with the latest `last_seen_at`; terminating the row ends all sessions of that device. A device unused for 90 days stays in the list with its date.
1. Screens and every state of `ui.md` rows 1, 2, 39; actions start in `onPressed`, result shown with `FutureBuilder`; address and login prefilled from `SessionPrefs`; `deviceId` created at install; on iOS the plain preferences are excluded from the backup, so a second phone restored from it does not get the same `deviceId`. The sign-in handler opens the database, so it catches `NoStorage` and shows the same text as the start error screen (`startErrorNoStorage`).
2. `SignOut`: warning with the number of unsent records (entries that this version cannot read count too: `pending()` leaves them out) → `SyncEngine.stop()` → `logout` → `wipe` → clear token; `stop` comes before `logout`, so that the end of the session does not start a second wipe through `onWipe`. Between `stop` and the end of `wipe`, `SignOut` lets nothing start `record`, `flush` or `run`, the background capture and the lifecycle listener included. An error of the store goes to the log only as its type: the text of a drift error can hold the parameters of the query. `onWipe` → `wipeAfterTermination`. `SessionExpired` keeps data. `SyncEngine.stop` waits for a command that is already being sent, up to 30 s: sign-out shows progress and does not look frozen. `run` ends with `SessionExpired` or `PasswordChangeRequired`, the app opens the matching screen.
   The start error screen of phase 13 (`StartErrorScreen`: the preferences or the database could not be opened, nothing is deleted) gets its actions here: try again, and sign out with deletion of the local data after the same warning about unsent records.
3. After sign-in an empty main screen with `BottomBar` / `SideBar` placeholders opens (setup: phase 17, feed: phase 19). "More" lists Devices and Sign out; later phases add their entries.
4. Sync: `main()` flushes the outbox and starts `SyncEngine.run` when a token exists, the sign-in handler starts it after login, the lifecycle listener stops and restarts it (§4.6).
5. `seed_server.dart` (§13): listens on 127.0.0.1 only, creates users through `AuthService`, writes rows through store functions with `ChangeLog.record` and a rev bump; started by `tool/with_server.sh`; not in the image. `tool/e2e_android.sh` also `adb reverse`s its port.

**Tests that must go green:**
- E2E: `S-2` temporary password → change → main screen → device in the list; `S-2b` wrong address — `app/integration_test/desktop/sign_in_test.dart`
- Unit (widget): state texts of rows 1 and 2

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/sign_in_test.dart -d macos)`; `scenarios.py tests app server packages --only S-2,S-2b`.

**Not in this phase:** S-2j (21), S-2k (49), S-2m (52).

## Phase 15 — Accounts and settings on the server

**Goal:** accounts with a first balance and the account settings exist and sync.
**Covers:** UC-2 (server); S-3a, S-3c, S-3d.
**Depends on:** 11, 12.

**Files / modules:** `server/migrations/` (`accounts`, `balance_snapshots`, `transactions`, `transaction_history`, `transfers`, `review_items`), `commands/handlers/accounts.dart` (`CreateAccount`, `DeleteAccount`), `handlers/settings.dart`

**Steps:**
1. `CreateAccount(name, type, currencyRole, balance)` records a manual snapshot; second currency without the module → `secondCurrencyModuleOff`; `balance` in another currency than the account's → `invalidPayload`.
2. `UpdateSettings`: language, time zone, currencies (rules in §4.3, the pair rule comes in phase 65), thresholds in these currencies, a new threshold together with a changed currency, modules, `setupStep`.
3. `DeleteAccount` only without transactions → `accountHasTransactions`.
4. `import_id` columns are not created here: the migration that creates `imports` adds them (§5).

**Tests that must go green:**
- Integration: `S-3a`, `S-3c`, `S-3d`; the currency rules of `UpdateSettings` (with accounts, archived included; equal currencies; a changed currency without its new threshold) and `CreateAccount`

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-3a,S-3c,S-3d`.

**Not in this phase:** archive and restore (60).

## Phase 16 — Engine: balances, periods, "can spend"

**Goal:** the server computes a `FeedView` with balances and "can spend" and sends it through sync.
**Covers:** UC-8 (engine); S-1f, S-4e, S-5b, S-9a, S-9b, S-9f, S-9g; AC-78; D-7.
**Depends on:** 15.

**Files / modules:** `server/lib/src/engine/` (`StateLoader`, `UserState`, `PlanResolver`, `PeriodCalendar`, `BalanceCalculator`, `EverydaySpending`, `CanSpendCalculator`, `FeedBuilder`), `server/migrations/` (`periods`, `plan_items`, `plan_versions`, `payouts`, `item_marks`, `deviations`), `packages/vektor_core/lib/src/feed_view/` (`FeedView`, `CanSpendView` with `perDay`, `Warning`, `Suggestion`, `HintsView`)

**Steps:**
1. `BalanceCalculator.current`: spec "Account balance" items 1–7, holds included.
2. `PeriodCalendar`: `expectedDates`, `periodOf`, `occurrences`, `belongsToNew`; day 29–31 → last day of month.
3. `CanSpendCalculator`: terms of UC-8 that exist now; each later phase adds its term. `perDay` floor, null on the expected date and when delayed.
4. `FeedBuilder.feedFor` / `build` (pure), cache `(userId, rev, today)` 64 entries; `UpdateSettings(setupStep: done)` opens the initial period; `/v1/sync` sends `feed` on the last page and when `feedFor` changed.
5. View types as in §4.1; the client skips fields and types it does not know. Later phases fill the lists.
6. `PlanResolver.planAt(state, date)` → `Plan` (§4.5); `EverydaySpending.actual` by the UC-4 item 6 formula.

**Tests that must go green:**
- Unit: `S-1f`, `S-4e`, `S-5b`, `S-9a`, `S-9b`, `S-9f`, `S-9g` — `server/test/engine/`
- Unit: a `FeedView` JSON without a list or block added later decodes to its empty value

**Verify:** `(cd server && dart test test/engine)`; `(cd packages/vektor_core && dart test)`.

**Not in this phase:** forecast of 12 payouts (27), plan commands (26), the hint (30).

## Phase 17 — UC-2: initial setup and accounts screen

**Goal:** a new user completes setup and lands in the initial period.
**Covers:** S-3; screens 3, 37, 38 (list, form, delete).
**Depends on:** 14, 16.

**Files / modules:** `app/lib/src/ui/setup/`, `ui/accounts/`, `ui/settings/`, shared refusal block in `ui/`

**Steps:**
1. Setup steps with `StepBar`: language, currency, time zone (device defaults); accounts with balances; threshold; income step is a "later" action until phase 28; notifications offer appears in phase 51. No module switch is shown before its module exists: each is added by its own module (phase 62, phase 64, phase 65, phase 69), which extends the `S-3` test. Each step saves through `SyncEngine.submit` with `setupStep`; sign-in resumes at it.
2. Settings (language, time zone, thresholds, change of the password with the screen of phase 14) and accounts list, form, delete; entries in "More".
3. The app locale follows the replicated account language.
4. "Server connection needed" block, used by every online-only action, also the devices screen.
5. Feed placeholder shows the empty state "add an account and the current balance"; with accounts, and in "Review", "Plan" and "Savings", a line says what will be there, until phases 19, 23, 30 and 35.
6. An old time zone name of the device (`Europe/Kiev`, `Asia/Calcutta`) is changed to its current name before `UpdateSettings`: the server knows only the current ones. Unit test.
7. "Back" between the steps (arrow, back button of the system, Esc) and "Sign out" on the first one, the same as in "More". Going back sends nothing; an earlier step is saved without `setupStep`, so an interrupted setup goes on at the last step that was reached. The server decides what can still be changed.

**Tests that must go green:**
- E2E: `S-3` — `app/integration_test/desktop/setup_test.dart`
- Unit (widget): a language change in the replica changes the app texts (AC-51, app side); offline, an online action shows the refusal and sends nothing; back in the setup: saved values, no step twice, not during saving

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/setup_test.dart -d macos)`; `scenarios.py tests app server packages --only S-3`.

**Not in this phase:** archive states of row 38 (60), the real feed (19).

## Phase 18 — Manual ledger on the server

**Goal:** transactions and balances entered by hand change balances; large ones and discrepancies wait in the queue.
**Covers:** UC-15 (server); S-16a, S-16c, S-16d.
**Depends on:** 16.

**Files / modules:** `server/lib/src/ledger/` (`Ingestor` steps 1, 6, 7; `DiscrepancyResolver.compare`, `lateArrival`), `commands/handlers/ledger.dart` (`RecordTransaction`, `RecordBalance`)

**Steps:**
1. `Ingestor.recordTransaction`: dedupe by `sourceRef`; an entry by hand has the kind the user chose (`review` → review item "large" whatever the amount), any other transaction by the threshold (≥ → review item "large", else everyday); a moment later than the clock of the server becomes the current one; `lateArrival`; the late transaction keeps its own kind. `recordSnapshot`: a freshest snapshot → `compare`.
2. `RecordTransaction` errors `futureDate`, `zeroAmount`; `replacesReviewItemId` accepted; `assignment` is added in phase 34.
3. While a currency has no threshold, its differences and the transactions not entered by hand are everyday; the screen that asks for the threshold comes with the screens of settings. Integration test.

**Tests that must go green:**
- Integration: `S-16a`, `S-16c`, `S-16d`; field limits and amount above 10¹⁵ → `invalidPayload` (`S-16g` is complete in phase 34)
- Security: `test_sql_metacharacters_stored_verbatim` (account name; extended with merchant in phase 44 and statement line in phase 54)

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-16a,S-16c,S-16d`.

**Not in this phase:** S-16b (39), S-16e (45), matchers (29), transfers (34).

## Phase 19 — Feed and "can spend" breakdown

**Goal:** the main screen shows balances and "can spend" with its breakdown.
**Covers:** UC-7 (current period), UC-8 (breakdown screen); S-3b; AC-4; screens 4 (current block), 5.
**Depends on:** 17, 18.

**Files / modules:** `app/lib/src/ui/feed/` (`AccountRow`, breakdown), `app/lib/src/local/local_db.dart` (`applyBatch` writes `feed_cache`)

**Steps:**
1. Feed: `StreamBuilder` on `LocalDb.watchFeed()`; `perDay(today)` computed in `build`; "per day" large, "until payout" under it, delayed / payout-day rules of UC-8.
2. Current period: dates, balances (available and posted) with source and update time, holds shown separately, number of items in review; loading, stale, offline and "data as of" states.
3. Empty states of UC-2: no accounts; no income ("set up payouts"). `AccountRow` of phase 17 gets the source and the time of the balance (`BalanceView.source`, `asOf`), also in the setup: "everyday, today 09:10" as in the mock-up `UC-2_Setup_accounts`. Day and time are those of the time zone of the account (`Settings.timeZone`), not of the device; the app has no zone rules yet, so this phase chooses where they come from.
4. `applyBatch` keeps `feed_cache` as in §4.5: the feed of the batch replaces the row, a batch without `feed` deletes it. Then the feed screen shows no number of the old feed: neither "can spend" nor balances, also not after a restart. When a sync has ended without a feed and the replica has accounts, it says that the numbers cannot be calculated and the amounts must be checked, not "loading" and not "add an account"; the accounts stay reachable.
5. Breakdown screen from `CanSpendView.terms`. Its end-to-end test `S-9` is in phase 42: it needs savings, payments and the line (from phase 30 to phase 35).
6. The placeholder "The feed will be here soon" of phase 17 is removed (`feedSoon`, `feedSoonText`).

**Tests that must go green:**
- Unit (widget + engine): `S-3b`
- Unit: a batch with a feed of 700, then one without a feed: `watchFeed()` gives 700, then null, and `rev` is that of the second; a batch older than the file leaves the feed (`app/test/local/local_db_test.dart`)
- Unit (widget): after a batch without a feed the 700 is not on the screen, the message is
- Unit (widget): negative number shown; no "per day" when delayed; holds, posted balance, source and time shown

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd server && dart test test/engine)`.

**Not in this phase:** quick entry (20), payout road and chart (28).

## Phase 20 — Quick entry and provisional numbers

**Goal:** an expense or balance is entered in ≤ 3 taps and works provisionally offline.
**Covers:** UC-15; S-16, S-1a, S-1b; AC-49; screens 12, 13; D-2.
**Depends on:** 19.

**Files / modules:** `packages/vektor_core/lib/src/provisional/` (`ProvisionalFeed`), `app/lib/src/ui/entry/`

**Steps:**
1. `ProvisionalFeed.apply` exactly as §4.1; the feed combines `watchFeed()` with `outbox`.
2. Add button on the feed; quick entry (transaction: defaults last account, now, everyday; balance): `SyncEngine.record`; errors in the field.
3. Web check: a name with an emoji.

**Tests that must go green:**
- E2E: `S-16` — `app/integration_test/desktop/quick_entry_test.dart`
- Unit: `S-1a`, `S-1b` — `packages/vektor_core/test/provisional_test.dart`

**Verify:** `(cd packages/vektor_core && dart test)`; `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/quick_entry_test.dart -d macos)`; `(cd tool/web_check && npx playwright test)`; `scenarios.py tests app server packages --only S-16`.

**Not in this phase:** assignments in entry (35).

## Phase 21 — Offline and several devices (UC-26, sign-out edges)

**Goal:** offline records reach the server exactly once; rejected ones are shown; sign-out rules hold.
**Covers:** S-28, S-28a, S-28b, S-28d, S-28e, S-2j; AC-48, AC-135, AC-143, AC-144, AC-167.
**Depends on:** 20.

**Files / modules:** `server/lib/src/auth/`, `server/test/e2e/`, `app/lib/src/ui/` (not-sent list with "discard", "N records sent")

**Steps:**
1. `FlushReport.wasLongOffline` when `now − lastSyncAt > 30 d`; feed message "N records sent".
2. Failed outbox entries: "not sent: <reason>" with discard. `alreadyReviewed` for a `RecordTransaction` with `replacesReviewItemId` is such a failure, not a success: nothing was recorded, so the entry stays visible to the user.
3. The server puts a device into the change log when its `last_seen_at` moves to another day, not on every request, so the device list shows the last day of use. Integration test: two requests of one day are one change.

**Tests that must go green:**
- E2E: `S-28` (dropped response, 5 transactions, B within 1 min), `S-28d`, `S-28e` (two clients, `MemoryReplicaStore`); `S-28b`, `S-2j` (desktop) — `app/integration_test/desktop/offline_test.dart`
- E2E: session ended elsewhere wipes local data and outbox, idle expiry keeps them (`S-2k` is complete in phase 49, with the originals)
- Integration: `S-28a`

**Verify:** `(cd server && dart test -j 1 test/e2e)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/offline_test.dart -d macos)`; `scenarios.py tests app server packages --only S-28,S-28a,S-28b,S-28d,S-28e,S-2j`.

**Not in this phase:** S-28c, S-28h (57).

## Phase 22 — Edit and delete manual transactions

**Goal:** a mistyped entry can be corrected or removed.
**Covers:** UC-25 step 5 (manual transactions); screens 14 (list), 15 (normal, edit, delete confirmation).
**Depends on:** 21.

**Files / modules:** `commands/handlers/ledger.dart` (`EditTransaction`, `DeleteTransaction`), `app/lib/src/ui/history/`

**Steps:**
1. `EditTransaction(id, amount?, date?, time?, accountId?)`, `DeleteTransaction(id)`: balance unchanged when the transaction is in the freshest snapshot; "was → became" in `transaction_history`; a waiting review item follows the transaction.
2. Account history list and transaction screen; delete is confirmed. Edit and delete are offered for manual transactions that are everyday, waiting or "other large", and not merged; the other rows of the UC-25 table come in phase 58.

**Tests that must go green:**
- E2E: edit and delete from the history change the balance — `app/integration_test/desktop/history_test.dart`
- Integration: edit of amount, date and account; delete; a transaction in the freshest snapshot leaves the balance; deleting a waiting transaction removes its review item

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/history_test.dart -d macos)`.

**Not in this phase:** transfers, holds, merged and assigned transactions (58, 59).

## Phase 23 — Simple review of large items

**Goal:** a queued large item is marked everyday or kept as large (an expense or an inflow).
**Covers:** UC-14 (large and discrepancy items); S-15a, S-15b, S-15e; AC-189; screen 10 (large, unknown discrepancy, empty).
**Depends on:** 22.

**Files / modules:** `commands/handlers/review.dart` (`MarkEveryday`, `Assign` with `expectStatus` for `LargeOther` and `OtherIncome`), `server/lib/src/ledger/` (`AssignmentService.assign`, extended in phase 34), `app/lib/src/ui/review/` (`ReviewCard`)

**Steps:**
1. "Keep as large" sends `Assign(txId, LargeOther, expectStatus: waiting)` for an expense and `OtherIncome` for an inflow; second tap → `alreadyReviewed`, treated as success.
2. Review screen with `watchReview()`, badge in navigation, the refusal block offline; the card opens the edit screen to correct amount, date or account (UC-14.4). A discrepancy card offers no edit.
3. "Undo" of a decision: `Unassign` only for what was decided in the review (taken from phases 34 and 59).
4. The placeholder "The review will be here soon" of phase 17 is removed (`reviewSoon`, `reviewSoonText`).

**Tests that must go green:**
- Integration: `S-15b`, `S-15e`; "keep as large" on an inflow makes it other income, not a large expense
- Unit: `S-15a` (widget)
- Unit (widget): each card action sends its command (`MarkEveryday`, `Assign(LargeOther)`, `Assign(OtherIncome)`); a discrepancy card has no edit

The e2e `S-15` comes in phase 43.

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `(cd app && flutter test --exclude-tags harness,golden test)`; `scenarios.py tests app server packages --only S-15b,S-15e`.

**Not in this phase:** every other assignment (34, 43), unrecognized (49) and duplicate (50) cards.

## Phase 24 — App release: signed APK and desktop builds

**Goal:** a tag produces an installable signed APK, Linux and macOS builds with signed checksums.
**Covers:** S-30; deploy §5 (`apps`, `sign`, `publish`), T-I11, T-I13, T-S5.
**Depends on:** 5, 23.

**Files / modules:** `.github/workflows/release.yml`, `ci.yml` (`static` checks that `ANDROID_*` appear only in `sign`), `README.md` (certificate fingerprint)

**Steps:**
1. `apps`: unsigned release APK, Linux and macOS builds, no secrets; the version name and an increasing `versionCode` come from the tag. Before the macOS build remove `patrol` from `app/pubspec.yaml` in a temporary copy and run `flutter pub get`; after it check that no binary of the app contains `Patrol` symbols (T-I13).
2. `sign`: environment `release`, no checkout or build tools; the merged-manifest check written inline in `release.yml` (no script from the repository there; cleartext traffic rejected), `apksigner`.
3. `publish`: files, `SHA256SUMS` signed by `cosign`, image digest.
4. `👤 user` Create the signing key, keep it in the password manager, add the three `ANDROID_*` secrets to environment `release`.
5. `👤 user` Push a tag, approve `sign`, deploy the digest. Creating the real user and installing the APK waits for phase 25.

**Tests that must go green:**
- Ops: `S-30`; `apksigner verify --print-certs` matches the README fingerprint; a later tag gives a higher `versionCode`

**Verify:** `actionlint && zizmor .github/workflows`; `👤 user` release page has APK, desktop builds, checksums, digest.

**Not in this phase:** iOS in releases (built by hand from Xcode, deploy §5).

## Phase 25 — Operations checks before first real use

**Goal:** backups are proven restorable.
**Covers:** S-32, S-32b, S-32c; T-T6, T-I12.
**Depends on:** 6, 24.

**Files / modules (private `vektor-deploy`):** backup script (exists), restore commands of deploy §8

**Steps:**
1. Keep `backup/vektor-backup.sh` in `vektor-deploy` identical to the script on the node.
2. `👤 user` Run the backup by hand; trial restore into `vektor_restore_check` with the revoke, compare row counts, drop it; record the 6-month repeat.
3. `👤 user` Check that no other homelab backup keeps the shared PostgreSQL longer than 14 days.
4. `👤 user` Cut a dump in half and run the check of the script on it.
5. `👤 user` Only after 2 and 3: create the real user and install the APK (deploy §8).

**Tests that must go green (ops):** `S-32`, `S-32b` (monitor down after 26 h without a push), `S-32c`; the trial restore matches row counts. Deleting accounts again after a restore needs `DELETE /v1/me`, so `S-32a` is complete in phase 61.

**Verify:** `👤 user` rows of deploy §10 for S-32, S-32b, S-32c and the trial restore.

**Not in this phase:** notifications (none, deploy §8).

## Phase 26 — Plan items and versions (server)

**Goal:** plan items are created, revised, deleted and undone as versions.
**Covers:** UC-10 (server); S-11a, S-11c, S-11e, S-11f; D-8.
**Depends on:** 16.

**Files / modules:** `commands/handlers/plan.dart` (`AddPlanItem`, `RevisePlanItem`, `DeletePlanItem`, `UndoPlanVersion(itemId, versionId)`), `commands/handlers/accounts.dart` (`DeleteAccount`)

**Steps:**
1. The version in force on D as in design §5 (latest `effective_from ≤ D`, then seq; a deletion is final); `was` stored at the event.
2. Errors `reasonRequired`, `closedPeriodsNotRewritten`, `undoUnavailable`, `itemNotDeletable`; `PlanItemData.validate`; an amount not in the primary currency → `invalidPayload`.
3. The first payout schedule sets `next_expected_date` at once; a later change applies from the payout after the next one.
4. `DeleteAccount` refuses an account that the plan uses: `accountHasSavings(list)` (pots, cushion, reserve), `accountInUse(list)` (payout schedule, mandatory payments), rules in design §4.3 (UC-25.1).

**Tests that must go green:**
- Integration: `S-11a`, `S-11e`, `S-11f`; `DeleteAccount` with items in force, planned for later, moved to another account, deleted and archived; an undo that needs a deleted account
- Unit: `S-11c`

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration)`; `scenarios.py tests app server packages --only S-11a,S-11e,S-11f`.

**Not in this phase:** `MoveTo` for goals (34), `SetDeviation` (39), S-11b (38), `ArchiveAccount` and transfer rules in `accountInUse` (60).

## Phase 27 — Forecaster

**Goal:** the feed carries 12 payouts with corridor, deductions and F in two variants.
**Covers:** UC-7 (engine); S-4b, S-4g, S-8a, S-8b, S-8c.
**Depends on:** 26.

**Files / modules:** `server/lib/src/engine/` (`Forecaster`), `FeedView.payouts` (`PayoutView`)

**Steps:**
1. F₀…F₁₂ by UC-7 item 3; delayed payout is k = 1; marks "short by N" on the first shortfall.
2. Balance older than 72 h → "updated N days ago" data and `balanceAsOf`.

**Tests that must go green:**
- Unit: `S-4b`, `S-4g`, `S-8a`, `S-8b`, `S-8c`

**Verify:** `(cd server && dart test test/engine)`.

**Not in this phase:** debts (62), goal dates and goal marks (33).

## Phase 28 — UC-3 and UC-7: income screens and the payout road

**Goal:** the user sets the payout schedule and income and sees 12 future payouts.
**Covers:** S-4, S-4c, S-8; AC-6, AC-8, AC-156; screens 4 (road, chart), 6 (future), 17 (payout day, income).
**Depends on:** 20, 27.

**Files / modules:** `app/lib/src/ui/feed/` (`PayoutRoad`, `ForecastChart`), `ui/payout/` (details), `ui/plan/` (income and schedule forms), `ui/setup/` (income step), `ui/accounts/` (refusals of the deletion)

**Steps:**
1. Forms validate with `PlanItemData.validate`; reason field on revision.
   The account deletion screen (`ui/accounts/delete_account_screen.dart`) explains `accountInUse` and `accountHasSavings`, until now shown as "The server has refused the request": en "This account is used in the plan" / "First choose another account for: {items}.", ru «Счёт используется в плане» / «Сначала выберите другой счёт для: {items}.»; `{items}` are the names of the plan items of `params.list` from the replica, for the schedule "payout schedule" / «график выплат». Widget test of both codes.
2. Road: one line per payout, first shortfall red; chart under the main number (usual, cautious, zero line).
3. `👤 user` Release: push a tag, deploy the server, then install the APK (Rules).

**Tests that must go green:**
- E2E: `S-4`, `S-8` — `app/integration_test/desktop/forecast_test.dart`
- Integration: `S-4c`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd server && dart test -j 1 test/integration)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/forecast_test.dart -d macos)`; `scenarios.py tests app server packages --only S-4,S-4c,S-8`.

**Not in this phase:** closed periods (41), scenario layer (69).

## Phase 29 — Matchers

**Goal:** pure matching windows for transfers, duplicates and payments.
**Covers:** S-5a, S-19c; AC-79, AC-103, AC-123, AC-164.
**Depends on:** 18.

**Files / modules:** `server/lib/src/ledger/` (`TransferMatcher`, `TransferRules`, `DuplicateMatcher`), payment suggestion in `engine/`

**Steps:**
1. `TransferMatcher.pair`: opposite side, same amount, ± 3 d. `TransferRules.match`: exact amount, source optional.
2. `DuplicateMatcher.candidate` / `holdFor` as §4.5, bounds inclusive, dates in the account's time zone, skips `dismissed_pairs`.
3. Payment match: same account, within 5 % and ± 3 d → `suggestions`.

**Tests that must go green:**
- Unit: `S-5a`, `S-19c`; `TransferRules.match`

**Verify:** `(cd server && dart test test/engine)`.

**Not in this phase:** wiring into `Ingestor` (34, 45).

## Phase 30 — UC-4: mandatory payments and everyday spending

**Goal:** payments reduce "can spend" until marked paid or skipped; actual everyday spending and its hint are shown.
**Covers:** S-5, S-5c; AC-54, AC-140, AC-192; screens 17 (payment), 41.
**Depends on:** 28, 29.

**Files / modules:** `engine/` (`Hints`), `handlers/payout.dart` (`MarkPayment`), `app/lib/src/ui/plan/`, `ui/payment/`

**Steps:**
1. `MarkPayment(paid/skipped/outside/unpaid)` keyed by (item, occurrence) (D-14); `unpaid` only in the current period. The mark is found with `PeriodCalendar.isSameOccurrence`, not by an equal date (D-20): a mark of the same occurrence is changed or deleted, never joined by a second one.
2. Everyday hint = average of up to 6 closed regular periods, half-even, "not enough data".
3. Plan screen with the payment and everyday-spending forms (the other item kinds come in phase 32); payment screen with the suggested transaction, confirmed with one tap.
4. The placeholder "The plan will be here soon" of phase 17 is removed (`planSoon`, `planSoonText`).

**Tests that must go green:**
- E2E: `S-5` — `app/integration_test/desktop/payments_test.dart`
- E2E: `S-8` extended with the mandatory deduction group — `app/integration_test/desktop/forecast_test.dart`
- Integration: a payment paid for December 8, then its day moved to the 20th: `unpaid` for December 20 deletes the mark of the 8th and "can spend" is less by the payment again; `skipped` for the 20th leaves one mark
- Unit: `S-5c`

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration test/security)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/payments_test.dart -d macos && ../tool/with_server.sh flutter test integration_test/desktop/forecast_test.dart -d macos)`; `scenarios.py tests app server packages --only S-5`.

**Not in this phase:** S-5d, S-5e (39).

## Phase 31 — UC-5 engine: events, "people and unexpected" line, reserve

**Goal:** yearly events, the line and the reserve are part of "can spend" and the forecast.
**Covers:** S-6a, S-6b, S-6c, S-6e, S-6g, S-9d; AC-10, AC-11, AC-12, AC-61, AC-131, AC-188.
**Depends on:** 30.

**Files / modules:** `server/migrations/` (`reserve_entries`), `engine/` (`SavingsLedger` reserve part, `Hints`, `CanSpendCalculator`, `Forecaster`)

**Steps:**
1. Event by date or month (1st of month), repeating; remainder "expected − spent" ≥ 0.
2. Line absent in the initial period; line first, then reserve; uncovered reduces "can spend"; warning when the line is not set; line hint.
3. `ReserveAccount` only an everyday primary account; reserve subtracted from "can spend".

**Tests that must go green:**
- Unit: `S-6a`, `S-6b`, `S-6c`, `S-6e`, `S-6g`, `S-9d`

**Verify:** `(cd server && dart test test/engine)`.

**Not in this phase:** replenishment at closing (38), S-6 screens (32).

## Phase 32 — UC-10 and UC-5: plan screens and history

**Goal:** the user sees the plan, sets events, the line and the reserve account, revises items with a reason and sees version history.
**Covers:** S-11, S-6; AC-23, AC-90; screens 16, 17, 19, 23.
**Depends on:** 31.

**Files / modules:** `app/lib/src/ui/plan/` (plan, item form, history with `HistoryRoad`), `ui/reserve/`

**Steps:**
1. All states of rows 16, 17, 19, 23 except priorities (phase 36) and the one-off deviation (phase 42).
2. Yearly event, line with reserve account choice, everyday amount, accept a hint as a new version.
3. History: undo sends `UndoPlanVersion(itemId, versionId)` with the id of the last version that is not cancelled (`planVersions` of the replica); `undoUnavailable` when another device was faster.

**Tests that must go green:**
- E2E: `S-11`, `S-6` (the reserve amount is seeded as a `reserve_entries` row) — `app/integration_test/desktop/plan_test.dart`
- Unit (widget): reason required; empty and "line not set" states
- E2E: `S-8` extended with the events, line and everyday deduction groups — `app/integration_test/desktop/forecast_test.dart`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/plan_test.dart -d macos && ../tool/with_server.sh flutter test integration_test/desktop/forecast_test.dart -d macos)`; `scenarios.py tests app server packages --only S-11,S-6`.

**Not in this phase:** savings items.

## Phase 33 — UC-6 engine: savings pots and cushion

**Goal:** contributions, statuses and goal dates are computed.
**Covers:** S-7b, S-7c, S-7e, S-7f, S-7i; AC-27, AC-30, AC-62, AC-84, AC-89, AC-130, AC-146.
**Depends on:** 27, 31.

**Files / modules:** `server/migrations/` (`savings_events`, `transfer_rules`), `engine/` (`ContributionPolicy`, `SavingsLedger`, `FeedView.savings` / `SavingsView`), `handlers/plan.dart` (`goal_dates`)

**Steps:**
1. `ContributionPolicy.byDate` (`divCeil`, clamp), `asap`; priorities; "not on track" in the cautious forecast; "not earlier than in 12 payouts".
2. Undeposited contributions in "can spend"; "set aside more than is in the account: N"; cushion size hint.
3. Payout marks "savings pot X reached" and "cushion full" (UC-7.4).
4. Plan versions of goals record `goal_dates` before → after (UC-10.4).

**Tests that must go green:**
- Unit: `S-7b`, `S-7c`, `S-7e`, `S-7f`, `S-7i`; the two payout marks; `goal_dates` of a revision
- Integration: a goal revision stores `goal_dates` before → after in its plan version

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration)`.

**Not in this phase:** transfers (34).

## Phase 34 — Transfers, assignment and savings commands

**Goal:** transfers merge into one event, can be assigned or unassigned, and rules assign them.
**Covers:** S-7a, S-7g, S-7h, S-7j, S-16g; AC-82, AC-113, AC-114, AC-126, AC-134.
**Depends on:** 29, 33.

**Files / modules:** `server/lib/src/ledger/` (`AssignmentService`, `Ingestor` steps 4–6), `handlers/review.dart` (`Assign`, `Unassign`), `handlers/savings.dart` (`SaveTransferRule`, `DeleteTransferRule`, `ArchiveGoal`), `handlers/plan.dart` (`MoveTo`)

**Steps:**
1. Merge sides, then rules, then threshold on the merged event; assignment on `transfers` when the transaction is part of one; `transaction_history`.
2. `assign` reverts the old side records first; the rest of the `unassign` rules of §4.5 (a decision of the review is undone since phase 23); `splitMismatch`; spend above accumulated stores `covered`.
3. `needsSavingsAccount`, `goalDateInPast`, `moveToRequired`; `RecordTransaction` with `assignment` applied atomically.
4. Edge rules: a rule with source B also fires on a single debit from B (UC-6.5); a second side arriving after the assignment attaches without changing the accumulated amount; a one-sided own transfer takes the other account from the user (UC-14.3).
5. `SetAsideByRule` warning from the rule's assignment until the period of that moment closes, or until `Unassign` (§4.1).

**Tests that must go green:**
- Integration: `S-7a`, `S-7g`, `S-7h`, `S-7j`; the three edge rules
- Security: `S-16g` (field too long, 21 splits, amount above 10¹⁵)
- Unit: the warning is gone after `Unassign` and in the next period

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-7a,S-7g,S-7h,S-7j`.

**Not in this phase:** review items resolution UI (43).

## Phase 35 — UC-6: pots, cushion and deposit

**Goal:** the user creates pots and the cushion and deposits a contribution.
**Covers:** S-7; AC-81; screens 20, 21, 22 (building, full), 24.
**Depends on:** 32, 34.

**Files / modules:** `app/lib/src/ui/savings/`, `ui/entry/` (transfer with assignment)

**Steps:**
1. States of rows 20–22 and 24; withdrawal, spend, archive and delete states come with phase 37 and phase 60.
2. Quick entry gets transfer and savings assignments (online only).
3. Feed: undeposited and "not on track" warnings. Plan history shows a goal's date before → after.
4. The placeholder "The savings will be here soon" of phase 17 is removed (`savingsSoon`, `savingsSoonText`), with `_soon` in `main_screen.dart`.

**Tests that must go green:**
- E2E: `S-7` — `app/integration_test/desktop/savings_test.dart` (seeds a regular period with its allocation: the initial period has no contribution)
- E2E: `S-8` extended with the contributions deduction group — `app/integration_test/desktop/forecast_test.dart`
- Unit (widget): no savings account, no pots; plan history shows a goal's date before → after

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/savings_test.dart -d macos && ../tool/with_server.sh flutter test integration_test/desktop/forecast_test.dart -d macos)`; `scenarios.py tests app server packages --only S-7`.

**Not in this phase:** priorities and transfer rules (36).

## Phase 36 — UC-6: priorities and transfer rules

**Goal:** the user orders priorities and manages transfer rules.
**Covers:** UC-6 steps 5 and 6; screens 18, 25.
**Depends on:** 35.

**Files / modules:** `app/lib/src/ui/savings/`, `ui/feed/`

**Steps:**
1. All states of rows 18 and 25.
2. Feed: "set aside by rule" with "cancel assignment", shown until the current period closes (UC-6.5).

**Tests that must go green:**
- Unit (widget): priorities order is saved; rule form; "cancel assignment" sends `Unassign`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`.

**Not in this phase:** rule logic (34).

## Phase 37 — UC-11: spending from a pot and cushion withdrawal

**Goal:** pots are spent and the cushion withdrawn with reason, "was → became" and recovery date.
**Covers:** S-12, S-12a, S-12b, S-12c, S-12d; AC-28, AC-29, AC-86, AC-88.
**Depends on:** 36.

**Files / modules:** `AssignmentService` (`FromGoal`, `FromCushion`), `handlers/review.dart` (`CancelWithdrawal`), `app/lib/src/ui/savings/`, `ui/assign/`

**Steps:**
1. Warning before confirmation when above the accumulated amount; reason required for the cushion: the handler answers a blank one with `reasonRequired`.
2. Cancel returns the transaction to the queue and writes history.

**Tests that must go green:**
- E2E: `S-12` — `app/integration_test/desktop/cushion_test.dart`
- Integration: `S-12a`, `S-12b`, `S-12c`, `S-12d`
- Unit (widget): "the savings pot will go to 0, N will become a large expense" is shown before confirmation (AC-86)

**Verify:** `(cd server && dart test -j 1 test/integration)`; `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/cushion_test.dart -d macos)`; `scenarios.py tests app server packages --only S-12,S-12a,S-12b,S-12c,S-12d`.

**Not in this phase:** archive and delete of pots (60).

## Phase 38 — UC-9 server: close and open a period

**Goal:** `ConfirmPayout` closes the period with marks and opens the next with a frozen allocation.
**Covers:** S-4d, S-6d, S-7d, S-10b, S-10c, S-10h, S-10i, S-10j, S-11b; D-5.
**Depends on:** 22, 34.

**Files / modules:** `handlers/payout.dart` (`ConfirmPayout`), `engine/` (`FeedBuilder` for F₁, `ContributionPolicy`; for carried payments `CanSpendCalculator`, `ItemMark.carriedTo` in `user_state.dart`, `state_loader.dart`), `store/state_store.dart` (`carried_to`)

**Steps:**
1. One transaction: existing payout for `expectedDate` is returned; else close marks (`not_marked` for the rest), reserve entries unless initial, deadline-passed marks, payout with `expected_at_confirm` and `forecast_at_prev_open`, open period with fixed by-date contributions and `next_forecast`.
2. Closing marks: `outside` (shown as "paid / happened outside the records"), `skipped`, `carried` (once); undeposited: skip / carry (asap and cushion only).
   **A carried payment is subtracted:** `CanSpendCalculator` adds to the payments of the open period those with the mark `carried` and `carried_to` = this period, with the amount of the version in force on their occurrence, until they are marked again. Until this step a carried payment is in no "can spend".
3. First payout: no list. `UndoPlanVersion(itemId, versionId)` is `undoUnavailable` after the next period opens.
4. The period snapshot freezes `goal_dates` before → after (UC-9.5).
5. `PayoutToConfirm` suggestion from an inflow on the payout account (its amount and date) or on payday (UC-9).
6. `EditTransaction` / `DeleteTransaction` reject a transaction linked to a confirmed payout → `payoutLinked`.

**Tests that must go green:**
- Integration: `S-4d`, `S-6d`, `S-7d`, `S-10b` (two parallel calls), `S-10c`, `S-10h`, `S-10i`, `S-10j`, `S-11b`; `goal_dates` in the snapshot; `payoutLinked`; in `S-10c` "can spend" of N+1 is less by the carried payment, that of N+2 is not
- Integration (`server/test/integration/state_loader_test.dart`, rows in the database): a payout expected on December 15 with `actual_date` December 13 and a payment of 300 on the 14th: with a balance of 1,000 "can spend" of the new period is 700; a payment of the closed period with the mark `not_marked` is not subtracted in the new one
- Unit: the suggestion from an inflow and on payday; a carried payment of 300 is subtracted in the period of `carried_to` only, next to the planned one of the same item, and no longer after `paid` (`server/test/engine/feed_builder_test.dart`)

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-4d,S-6d,S-7d,S-10b,S-10c,S-10h,S-10i,S-10j,S-11b`.

**Not in this phase:** shortfall and surplus (39), no payout and corrections (40).

## Phase 39 — UC-9/UC-10 server: shortfall, surplus, deviations, closed periods

**Goal:** the allocation handles more or less money, one-off deviations and records around the period boundary.
**Covers:** S-3e, S-4a, S-5d, S-5e, S-10d, S-10e, S-11d, S-16b.
**Depends on:** 38.

**Files / modules:** `handlers/plan.dart` (`SetDeviation`), `handlers/payout.dart` (`deviations`, `surplusTo`), `engine/`

**Steps:**
1. Short by N with cuts offered from the end of priorities; surplus "not allocated", `surplusTo` adds a planned contribution.
2. Deviations: skip, change amount, move an event, extra contribution; no plan version. The deviation of a payment is found with `PeriodCalendar.isSameOccurrence` (D-20): a new one replaces that of the same occurrence, also after a change of the day.
3. Payments of the next period paid in advance; a closed-period date recomputes that period's actual spending only.

**Tests that must go green:**
- Integration: `S-3e`, `S-4a`, `S-5d`, `S-5e`, `S-10d`, `S-10e`, `S-11d`, `S-16b`; a payment of December 8 skipped, its day moved to the 20th, then an amount set for the 20th: one deviation is left and it counts

**Verify:** `(cd server && dart test -j 1 test/integration)`; `scenarios.py tests app server packages --only S-3e,S-4a,S-5d,S-5e,S-10d,S-10e,S-11d,S-16b`.

**Not in this phase:** deviation screens (41, 42).

## Phase 40 — UC-9 server: no payout, delayed payout, correction, replacement

**Goal:** a missing or delayed payout and later corrections work.
**Covers:** S-9c, S-10f, S-10g; AC-55, AC-91, AC-93, AC-116, AC-117, AC-129, AC-137.
**Depends on:** 39.

**Files / modules:** `handlers/payout.dart` (`CorrectPayout`, `ReplacePayoutTransaction`, `AnswerDelayedPayout`), `engine/`

**Steps:**
1. `noPayout`: amount 0 at the expected date; it closes the period with the same marks as phase 38, a carried payment is subtracted in the new period; "is this the delayed payout?" suggestion only for a large non-transfer inflow to the payout account.
2. Correction needs a reason; history "was → became"; allocation not recalculated.

**Tests that must go green:**
- Integration: `S-10f` (incl. "can spend" less by a payment carried at `noPayout`), `S-10g` (incl. the replaced transaction can then be deleted, AC-117)
- Unit: `S-9c`

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration)`; `scenarios.py tests app server packages --only S-10f,S-10g`.

**Not in this phase:** payout screens (41).

## Phase 41 — UC-9: payout screens

**Goal:** the user confirms a payout in the app and sees closed periods "forecast → fact".
**Covers:** S-10, S-10a; AC-92; screens 4 (awaiting, delayed, payout today), 6 (closed), 7, 8, 9, 42.
**Depends on:** 35, 40.

**Files / modules:** `app/lib/src/ui/payout/` (confirm dialog with `StepBar`, correction, closed periods)

**Steps:**
1. The dialog keeps its state locally and sends one `ConfirmPayout`; cancel sends nothing; deviations and `surplusTo` included.
2. "Transfer happened" leads to quick entry of the transfer. The feed offers confirmation from the `PayoutToConfirm` suggestion.
3. Entry and edit with a date in a closed period warn "period closed, only its fact will change, the plan does not change" (UC-15, row 12).
4. `👤 user` Release: push a tag, deploy the server, then install the APK (Rules).

**Tests that must go green:**
- E2E: `S-10`, `S-10a` — `app/integration_test/desktop/payout_test.dart`
- Unit (widget): states of rows 7, 8, 9, 42; the closed-period warning (AC-97, app side)

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/payout_test.dart -d macos)`; `scenarios.py tests app server packages --only S-10,S-10a`.

**Not in this phase:** deviation in the middle of a period (42).

## Phase 42 — UC-8 end to end, one-off deviation, history data

**Goal:** the "can spend" breakdown with all terms is proven on a regular period; a plan item can be changed for this period only; years of made-up data can be created.
**Covers:** S-9; AC-13; screens 5 (all states), 17 (one-off deviation); NFR load.
**Depends on:** 41.

**Files / modules:** `app/lib/src/ui/feed/`, `ui/plan/`, `tool/generate_history.dart`

**Steps:**
1. Finish breakdown states (negative, initial, delayed) and warnings block.
2. E2e seeds a regular period with savings, payment and line.
3. One-off deviation states of row 17 (skip or change a contribution, move an event), `SetDeviation`, outside the payout dialog.
4. `tool/generate_history.dart`: a made-up 5-year account with closed periods (NFR load), written through the server's store functions into the database of `DATABASE_URL`, like `seed_server.dart`; only for a throwaway database, never the real one; time the feed with it (a dry run of M-2.1, no CI budget).

**Tests that must go green:**
- E2E: `S-9` — `app/integration_test/desktop/can_spend_test.dart`
- Unit (widget): each deviation sends `SetDeviation`
- Unit (widget): each warning type that exists by now is shown (`NotOnTrack`, `SetAsideMoreThanBalance`, `Undeposited`, `LineNotSet`, `SetAsideByRule`)

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/can_spend_test.dart -d macos)`; `DATABASE_URL="$TEST_DATABASE_URL" tool/with_server.sh dart run tool/generate_history.dart` → completes; `scenarios.py tests app server packages --only S-9`.

**Not in this phase:** measurements on the reference phone (71).

## Phase 43 — UC-14: review queue

**Goal:** large items are reviewed on any device, once.
**Covers:** S-15, S-15c, S-15f; AC-121, AC-191; screens 10, 11.
**Depends on:** 23, 41.

**Files / modules:** `handlers/review.dart` (`DismissUnrecognized`), `app/lib/src/ui/review/`, `ui/assign/`

**Steps:**
1. All assignments of UC-14 for core features (module options stay hidden until their phases), including the other account of a one-sided own transfer (row 11); the review screen of phase 23 gets them.
2. `👤 user` Release: push a tag, deploy the server, then install the APK (Rules).

**Tests that must go green:**
- E2E: `S-15` — `app/integration_test/desktop/review_test.dart`
- Integration: `S-15c`; assignment from the queue to an event, a payment, the line, other income and a payout
- Unit: `S-15f`

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration)`; `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/review_test.dart -d macos)`; `scenarios.py tests app server packages --only S-15,S-15c`.

**Not in this phase:** unrecognized (49) and duplicate (50) cards.

## Phase 44 — Notifications and templates on the server

**Goal:** the server records parsed or unrecognized notifications and stores templates and sources.
**Covers:** S-1c, S-13b, S-14b, S-15d; AC-32, AC-118, AC-163, AC-184; T-I1, T-S4.
**Depends on:** 34, 43.

**Files / modules:** `server/migrations/` (`templates`, `notification_sources`), `handlers/ledger.dart` (`RecordNotification`), `handlers/templates.dart` (`SaveTemplate`, `DeleteTemplate`, `SaveNotificationSource`, `DeleteNotificationSource`), `packages/vektor_core/lib/src/template/` (`Template`, `NotificationTemplate`, `StatementTemplate`, `TemplateValidator`)

**Steps:**
1. `RecordNotification`: `parsed == null` → unrecognized `notParsed`; source without account → `unbound`; an unrecognized item keeps `postedAt` in `review_items.posted_at` (the column exists since phase 15); device from the session; balance → snapshot including its transaction; hold flag.
2. `TemplateValidator` rejects unknown keys (no sample texts server side); source unique per (user, device, package); a new notification clears `warning_hidden`.

**Tests that must go green:**
- Integration: `S-1c`, `S-13b`, `S-14b`, `S-15d`; snapshot discrepancy from a notification balance (the notification half of `S-1m`, complete in phase 54); deleting a template keeps its transactions (`S-18c` in phase 49)
- Security: `test_server_rejects_template_body_with_unknown_keys`, `test_sql_metacharacters_stored_verbatim` (merchant)

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-1c,S-13b,S-14b,S-15d`.

**Not in this phase:** phone side (48, 49).

## Phase 45 — UC-18: duplicates and holds (server)

**Goal:** duplicate candidates and "hold → posting" are offered, merged, dismissed and undone.
**Covers:** S-16e, S-19b, S-19d; AC-75, AC-102, AC-165, AC-194.
**Depends on:** 29, 44.

**Files / modules:** `Ingestor` steps 2–3, `handlers/review.dart` (`ResolveDuplicate`, `Unmerge`, `ResolveHold`), `server/migrations/` (`dismissed_pairs`), `engine/` (`DuplicatesWaiting` warning)

**Steps:**
1. A match creates a review item and supersedes the large check; only the first is counted.
2. Merge keeps the review assignment; "different" never offered again; then the remaining rules run.
3. Hold older than 14 days marked from day 15 while `hold_kept_at` is null; `ResolveHold(keep)` sets it (§5, §8; the column exists since phase 15): no balance changes, the hold can still be merged or deleted. Reviewed unknown + late arrival → merge offer.

**Tests that must go green:**
- Integration: `S-16e`, `S-19d`; posting notification after a hold, and merge / different / unmerge between notification and manual (`S-1l` and `S-19a` are complete in phase 54, with statement lines)
- Unit: `S-19b`; `DuplicatesWaiting` lists the waiting duplicate items and is empty after they are resolved
- Integration: `ResolveHold(keep)` removes the stale-hold mark and changes no balance

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration)`; `scenarios.py tests app server packages --only S-16e,S-19d`.

**Not in this phase:** statement lines (54), S-19 e2e (57).

## Phase 46 — Parsers and template logic (client)

**Goal:** templates parse texts in a killable runner, draft from a text, export and import without personal data.
**Covers:** S-18a, S-18b, S-18f; D-12; T-I5, T-D1, T-I1.
**Depends on:** 44.

**Files / modules:** `packages/vektor_core/lib/src/template/` (`TemplateExport`), `app/lib/src/parse/` (`NotificationParser`, `TemplateDraft`, `ParseRunner`, `IsolateParseRunner`, `WorkerParseRunner`), `app/web/parse_worker.dart`

**Steps:**
1. Named-group regex rules; `ParseRunner` kills after 1 s → unrecognized; web uses the worker with `terminate()`.
2. `TemplateDraft`: only words of the dictionary of the banks and `\d` classes get into the rules; a text is recognized only when every word and number in it is understood (§4.6).
3. The `web` and `image` builds compile `parse_worker.dart` to JS.

**Tests that must go green:**
- Unit: `S-18a`, `S-18b`, `S-18f`
- Security: `test_catastrophic_regex_times_out_as_unrecognized`, `test_web_worker_parse_timeout` (`--platform chrome`), `test_portable_template_has_no_personal_fields`, `test_save_template_payload_has_no_sample_text`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && flutter test --platform chrome test/parse)`; `(cd packages/vektor_core && dart test)`; the `test` CI job gets the chrome run.

**Not in this phase:** template screens (47).

## Phase 47 — UC-17: template screens

**Goal:** the user creates, edits, previews, exports and imports notification templates.
**Covers:** S-18; AC-39; screens 29, 30 (notification and JSON); deploy §3 CSP with template parsing.
**Depends on:** 46, 32.

**Files / modules:** `app/lib/src/ui/templates/` (`TemplatePreview`), `app/lib/src/import/file_access.dart` (`FileAccess`, `PlatformFileAccess`), `app/lib/testing.dart` (`FakeFileAccess`), `LocalDb.template_samples`

**Steps:**
1. Preview updates in the change handler; samples stay in `template_samples`. Under the sample the words that the app does not know (`NotificationParser.unknownWords`), because of them the text is not recognized; the user allows a word with a tap → `knownWords` of the template, with a note that a name should not be allowed. Nothing is allowed by itself. An imported template has no `knownWords`, its unknown words are shown the same way. One draft is for all texts of the bank, so the preview takes a few samples: a purchase, a withdrawal, an income. A shop in a line or a sentence of its own, not in capitals, is shown among the unknown words; to allow it reads only this shop.
   The user can also mark in the sample "the name of the shop is here" (a line or a sentence of its own, or right after the amount): then a name there does not need capitals. The mark comes with a warning that a refusal which the app does not know will be taken for a shop: of 136 such words 126 were. The refusal list still works there. How the mark is kept in the template (a field, the export) is decided in this phase.
2. Import asks for the account; broken file → "template not read".
3. macOS entitlement `com.apple.security.files.user-selected.read-write` in debug and release (§4.6); web check: template parsing, file picking and saving.

**Tests that must go green:**
- E2E: `S-18` — `app/integration_test/desktop/templates_test.dart`
- Contract: `FileAccess` suite (fake in `flutter test`, platform in `integration_test`)
- Unit: a database of the previous schema version opens, gets `template_samples` and keeps the outbox

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/templates_test.dart -d macos)`; `(cd tool/web_check && npx playwright test)`; `scenarios.py tests app server packages --only S-18`.

**Not in this phase:** statement form (57), saved notifications as samples and re-run (49).

## Phase 48 — Android capture: native listener and channel

**Goal:** notifications of chosen apps reach Dart durably, also with the UI closed.
**Covers:** D-9; T-I9, T-I10.
**Depends on:** 4, 46.

**Files / modules:** `app/android/app/src/main/kotlin/app/vektor/` (`VektorListenerService`, `RawInbox`), `app/lib/src/capture/` (`NotificationChannel`), `app/lib/testing.dart` (`FakeNotificationChannel`), `app/lib/capture_main.dart`

**Steps:**
1. Service protected by `BIND_NOTIFICATION_LISTENER_SERVICE`, filters watched packages, drops hidden content before writing, writes `RawInbox` (rows deleted when drained, last caught time per package kept), starts or pings the `captureMain` engine.
2. MethodChannel `vektor/notifications` with the methods of §4.6, including `listApps()` and `setSilenceConfig(SilenceConfig)`; `accessGranted` re-emitted on resume by the lifecycle listener.
3. `LocalDb` through one drift isolate registered as `vektor_db`, shared by both engines.
4. Manifest: `POST_NOTIFICATIONS`, `<queries>` with the launcher intent, no `QUERY_ALL_PACKAGES`; add the listener to the allowlist of `tool/check_apk_manifest.sh` (tag, name and `BIND_NOTIFICATION_LISTENER_SERVICE`) and to that of `tool/check_android_sources.sh`; `tool/check_apk_manifest.sh` requires `POST_NOTIFICATIONS` from now on (design §12).

**Tests that must go green:**
- Contract: `NotificationChannel` suite (`FakeNotificationChannel` in `flutter test`; MethodChannel in Patrol)
- Security: manifest checks with the new component

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `tool/e2e_android.sh integration_test/android/channel_test.dart`; `(cd app/android && ./gradlew :app:lint)`; `tool/check_apk_manifest.sh`.

**Not in this phase:** parsing and recording (49), `SilenceWorker` (53).

## Phase 49 — NotificationIngest (client harness)

**Goal:** a raw notification becomes a stored original and a `RecordNotification`; re-run works.
**Covers:** S-1e, S-1h, S-1i, S-1j, S-2k, S-18c, S-18d, S-18e; AC-34, AC-63, AC-100, AC-101, AC-148, AC-150, AC-157, AC-175, AC-177; T-I1.
**Depends on:** 45, 47, 48.

**Files / modules:** `app/lib/src/capture/notification_ingest.dart`, `LocalDb.original_notifications`, `app/test/integration/`, `ui/review/` (unrecognized cards), `ui/templates/` (re-run)

**Steps:**
1. Per §4.6: dedupe by (package, key, text hash, posted at); code-flagged dropped; the local day of `postedAt` goes to `readNotification` as `postedOn`; new `sourceRef`; purge > 90 days at capture start and daily; reading also filters by age.
2. Re-run reuses `sourceRef`; "no saved notifications on this device". The template editor takes a sample from the saved notifications (UC-17.3). Unrecognized card: with text "create a template", without "text on device <name>", dismiss / enter manually.
3. `captureMain` drains the inbox, records through `SyncEngine` and flushes; offline the entries stay in the outbox and go out when the connection appears. The capture looks at the state of `Auth`: in `SignOutStopped` and `SigningOut` nothing is sent.

**Tests that must go green:**
- Integration (capture harness, tag `harness`): `S-1e`, `S-1h`, `S-18c`, `S-18d`; caught offline, sent once on reconnect
- Security: `S-1i` (recording server), `test_code_flagged_notification_not_stored`
- Unit: `S-1j`, `S-18e`; a database of the previous schema version opens, gets `original_notifications` and keeps the outbox
- E2E: `S-2k` with a saved original — `app/integration_test/desktop/offline_test.dart`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test --tags harness test/integration)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/offline_test.dart -d macos)`; `scenarios.py tests app server packages --only S-1e,S-1h,S-2k,S-18c,S-18d`. The `test` CI job runs the harness.

**Not in this phase:** duplicate cards (50), connecting screens (51).

## Phase 50 — UC-18: duplicate and hold cards

**Goal:** the user resolves duplicate candidates, "hold → posting" and stale holds, before any bank app can be connected.
**Covers:** UC-18 (cards), UC-7 item 1 (duplicates warning); screens 10 (duplicate, hold → posting), 14 (hold "not posted for a long time").
**Depends on:** 45, 49.

**Files / modules:** `app/lib/src/ui/review/`, `ui/history/`, `ui/feed/`

**Steps:**
1. Duplicate and "hold → posting" cards in the queue send `ResolveDuplicate`; the stale-hold card in the account history sends `ResolveHold` (cancel or keep); the refusal block offline.
2. Feed: `DuplicatesWaiting` warning that opens the queue.

**Tests that must go green:**
- Unit (widget): each button of each card sends its command with its choice; the feed warning is shown

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`.

**Not in this phase:** `S-19` and statement lines (57), unmerge from history (59).

## Phase 51 — UC-12: connect notifications and sources screen

**Goal:** the user grants access, chooses banking apps and binds template and account.
**Covers:** S-13, S-14c; AC-31, AC-172; screens 26, 27, 3 (offer).
**Depends on:** 50.

**Files / modules:** `app/lib/src/ui/notifications/`, `ui/setup/`, `SignOut` (Android part)

**Steps:**
1. Connection steps with `StepBar`; access state from the `accessGranted` stream.
2. "Choose banking apps" lists `listApps()` by name, no icons or counters. Saving a source calls `SaveNotificationSource` (with `appLabel`); non-Android text.
3. `setWatchedPackages` and `setSilenceConfig` follow the replicated sources of this device: sent when they change, after the first sync following a sign-in and when a source is deleted; the silence config also when the language changes (§4.6).
4. Saving the first banking app makes Android show the `POST_NOTIFICATIONS` system dialog (Android 13+, §4.6); a refusal changes nothing else, only the banner works.
5. `RawInbox`: when the clock is put back before the choice of a package, keep the earlier bound too: a notification from before the choice must not be saved when the clock reaches its time again (§4.6).
6. `SignOut` on Android: `setWatchedPackages([])`, empty the silence config, clear `RawInbox`, stop the capture engine.

**Tests that must go green:**
- E2E (Patrol): `S-13` (`adb shell cmd notification allow_listener`) — `app/integration_test/android/connect_test.dart`
- E2E (Patrol): the permission dialog appears with the first source; after refusal the source is saved
- Unit (widget): `S-14c`
- Unit: with `FakeNotificationChannel`, the watched list and config are sent after the first sync following a sign-in and after a source is deleted, and emptied on sign-out

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `tool/with_server.sh tool/e2e_android.sh integration_test/android/connect_test.dart`; `scenarios.py tests app server packages --only S-13`.

**Not in this phase:** silence warnings (53).

## Phase 52 — Notification path on the emulator

**Goal:** a posted notification changes "can spend" within 5 s; session end clears native state.
**Covers:** S-1, S-1d, S-1g, S-1k, S-2m; AC-16, AC-33, AC-174, AC-190.
**Depends on:** 51.

**Files / modules:** `app/integration_test/android/capture_test.dart`, `tool/notification_poster/` (a separate Gradle project outside `app/`)

**Steps:**
1. The helper app posts notifications; it is not part of `app/` and so not of the release APK.

**Tests that must go green:**
- E2E (Patrol): `S-1` (≤ 5 s), `S-1d`, `S-1g`, `S-1k`, `S-2m`
- E2E (Patrol): sign out, sign in again, a posted notification is captured

**Verify:** `tool/with_server.sh tool/e2e_android.sh integration_test/android/capture_test.dart`; `tool/check_apk_manifest.sh`; `scenarios.py tests app server packages --only S-1,S-1d,S-1g,S-1k,S-2m`.

**Not in this phase:** silence monitoring (53).

## Phase 53 — UC-13: silence monitoring

**Goal:** revoked access and silent apps show a banner and one system notification per episode.
**Covers:** S-14, S-14a, S-14d; AC-35, AC-185.
**Depends on:** 52.

**Files / modules:** `SilenceWorker`, `app/android/…/test/`, `engine/` (silence warnings), `ui/feed/`, `ui/notifications/`

**Steps:**
1. More than 72 h from the last notification or `chosen_at` → warning; hide until the next notification.
2. `SilenceWorker` every 6 h via WorkManager; episode = last caught time from `RawInbox`, or `chosenAt`; last notified episode kept per package; texts of `ui.md` "Copy" as Android string resources (en, ru, plurals) chosen by `SilenceConfig.language`; nothing posted without the permission (§4.6).
3. `👤 user` Release: push a tag, deploy the server, then install the APK (Rules).

**Tests that must go green:**
- E2E (Patrol): `S-14` (WorkManager test driver; seeds `last_notification_at` on the server and the last caught time in `RawInbox`, §13) — `app/integration_test/android/silence_test.dart`
- Unit: `S-14a` (JVM), `S-14d`

**Verify:** `(cd server && dart test test/engine)`; `(cd app/android && ./gradlew testDebugUnitTest)`; `tool/with_server.sh tool/e2e_android.sh integration_test/android/silence_test.dart`; `scenarios.py tests app server packages --only S-14`. Add the JVM test to CI `e2e-android`.

**Not in this phase:** other system notifications (spec §9).

## Phase 54 — UC-16 server: import and preview

**Goal:** parsed lines are previewed by a rolled-back ingest and imported once.
**Covers:** S-1l, S-1m, S-16f, S-16h, S-17f, S-17h, S-17i, S-19a, S-19e, S-19f; AC-38, AC-40, AC-127, AC-139, AC-142, AC-158, AC-170, AC-178; D-10.
**Depends on:** 45.

**Files / modules:** `packages/vektor_core` (`ImportLine`, `StatementKey`, `ImportStatement`), `server/migrations/` (`imports`), `CommandService.previewImport`, `/v1/import/preview`, `ApiClient.previewImport`

**Steps:**
1. `StatementKey.of` as §4.1; preview runs the same `Ingestor` path and rolls back.
2. Posted snapshot at day end; `fileAlreadyImported(date)`; re-issued line → candidate; statement comparison rules of item 7.
3. Statement halves of the hold, merge and discrepancy scenarios of phase 44 and phase 45.
4. Body limit 16 MiB for `/v1/import/preview` and `importStatement`; `/v1/commands` reads at most 16 MiB and answers 413 before decoding when over 1 MiB and not `importStatement` (§4.4).
5. The migration that creates `imports` adds `transactions.import_id` and `balance_snapshots.import_id` (§5).
6. A snapshot of a statement keeps the date of the statement in a column of its own (`date`): read from the moment in another time zone it could move by a day, and "can spend" would be too high. Integration test with a changed time zone.

**Tests that must go green:**
- Integration: `S-1l`, `S-1m`, `S-16h`, `S-17f`, `S-17h`, `S-17i`, `S-19a`, `S-19e`, `S-19f`
- Security: `S-16f`, `test_sql_metacharacters_stored_verbatim` (statement line)

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-1l,S-1m,S-16h,S-17f,S-17h,S-17i,S-19a,S-19e,S-19f`.

**Not in this phase:** file parsing (56).

## Phase 55 — UC-16 client: containers and PDF (with the web PDF spike)

**Goal:** `.p7s`, PDF attachments and passwords are unpacked on the device.
**Covers:** UC-16 step 2; D-13; T-T3; design §14 open question.
**Depends on:** 46.

**Files / modules:** `app/lib/src/import/` (`ContainerUnpacker`, `PdfReader`, `PdfiumReader`), `app/lib/testing.dart` (`FakePdfReader`), `test/fixtures/` (made-up files only)

**Steps:**
1. Spike first: can `pdfium_dart` (pdfium WASM, version pinned) run inside `WorkerParseRunner`, with password and attachments? Record the result in design §14; if not, web PDF runs without a timeout and only the size caps apply.
2. `unpack` via `ParseRunner` 30 s; signature checked against the signer certificate; output cap 100 MiB of attachments and 2,000,000 characters; `WrongPassword`, `Unreadable(reason)`.

**Tests that must go green:**
- Unit: wrong and right password, `.p7s` unpacked, invalid signature reported, output cap (the rows `S-17a`, `S-17b`, `S-17c`, `S-17l` are complete in phase 56)
- Contract: `PdfReader` suite (`PdfiumReader` on desktop, `FakePdfReader`)
- Security: `test_decompression_cap`; fixtures pass the Luhn check

**Verify:** `(cd app && flutter test test/import)`; `dart run tool/check_fixtures.dart`.

**Not in this phase:** statement parsing (56).

## Phase 56 — UC-16 client: statement parsing and StatementImport

**Goal:** a file is parsed by a template, previewed and confirmed; only lines leave the device.
**Covers:** S-17a, S-17b, S-17c, S-17d, S-17e, S-17g, S-17j, S-17k, S-17l; AC-36, AC-37, AC-64, AC-98, AC-154, AC-169; T-I2, T-D1; performance NFR (CI).
**Depends on:** 54, 55.

**Files / modules:** `app/lib/src/parse/` (`StatementParser`, `TemplateMatcher`), `import/statement_import.dart`

**Steps:**
1. Reject > 20,000,000 bytes or > 10,000 lines before parsing (PDF: after parsing); 30 s limit.
2. `preview` / `confirm(importAnyway)`; password lives for one call; `fileHash` SHA-256.

**Tests that must go green:**
- Unit: `S-17a`, `S-17b`, `S-17c`, `S-17d`, `S-17e`, `S-17j` (chrome), `S-17k`, `S-17l`
- Security: `S-17g` (recording server), `test_oversized_file_rejected`
- Performance: `bench_preview_1000_lines` ≤ 10 s, in `e2e-desktop`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && flutter test --platform chrome test/import)`; `(cd app && ../tool/with_server.sh flutter test --tags harness test/integration)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/bench_preview_test.dart -d macos)`.

**Not in this phase:** import screens (57).

## Phase 57 — UC-16 and UC-18 screens

**Goal:** the user imports a statement and merges a notification with its line.
**Covers:** S-17, S-19, S-28c, S-28h; AC-69, AC-99, AC-195; screens 28, 30 (statement forms).
**Depends on:** 56, 47, 50.

**Files / modules:** `app/lib/src/ui/import/`, `ui/review/`, `ui/templates/`

**Steps:**
1. All states of row 28; "Read it anyway"; unparsed lines with numbers.
2. Statement template form (CSV columns, PDF regions) with preview.
3. Check that review, plan, payout confirmation and import all use the refusal block of phase 17. Web check: PDF import, no CSP violation.
4. `👤 user` Release: push a tag, deploy the server, then install the APK (Rules).

**Tests that must go green:**
- E2E: `S-17`, `S-19` — `app/integration_test/desktop/import_test.dart`
- E2E: `S-28c` (payout, plan, review, import at the `SyncEngine` boundary) — `server/test/e2e/`
- Unit (widget): `S-28h`

**Verify:** `(cd server && dart test -j 1 test/e2e)`; `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/import_test.dart -d macos)`; `(cd tool/web_check && npx playwright test)`; `scenarios.py tests app server packages --only S-17,S-19,S-28c`.

**Not in this phase:** export and account screens (61).

## Phase 58 — UC-25 server: edit and delete transactions

**Goal:** editing and deleting follow every row of the UC-25 table.
**Covers:** S-6f, S-26f; AC-112, AC-115, AC-180, AC-181, AC-182, AC-183, AC-196; D-7.
**Depends on:** 22, 54.

**Files / modules:** `handlers/ledger.dart` (`EditTransaction`, `DeleteTransaction`), `AssignmentService`, `ReserveCorrector`, `server/migrations/016_covered_expenses.sql`

**Steps:**
1. Extend the commands of phase 22 to every kind: transfer edited as a whole (a whole one entered by hand is deleted since phase 34; here also one with a side of the bank or an unknown one of a balance); hold deletion = cancelled; assignment undone or moved; history.
2. One table-driven test; debt, shared expense, settlement and exchange rows are added to it in phase 62, phase 64 and phase 66.

**Tests that must go green:**
- Integration: `S-6f`, `S-26f` (the debt, shared and exchange rows of its table are added in phase 62, phase 64 and phase 66)

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-6f,S-26f`.

**Not in this phase:** screens (59).

## Phase 59 — Account history and transaction screens

**Goal:** the user sees an account's history, edits, deletes, unmerges and changes assignments.
**Covers:** UC-14, UC-18, UC-25 screens 14, 15 (no new scenario rows).
**Depends on:** 58, 45.

**Files / modules:** `app/lib/src/ui/history/`

**Steps:**
1. All states of rows 14 and 15, extending the screens of phase 22; delete confirmation; unmerge offered when deleting a merged one.
2. "Cancel assignment" (`Unassign`, in the review since phase 23) on the transaction screen, also for a decision of the review, so a rule's assignment can still be cancelled after the period closes (UC-6.5).

**Tests that must go green:**
- E2E: edit and delete of an assigned transfer updates balances and savings — `app/integration_test/desktop/history_test.dart`
- Unit (widget): states of rows 14 and 15; delete forbidden message; unmerge sends `Unmerge`, changing the assignment sends `Assign`, "cancel assignment" sends `Unassign`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/history_test.dart -d macos)`.

**Not in this phase:** archive (60).

## Phase 60 — UC-25: archive and restore

**Goal:** accounts and pots are archived and restored under the rules.
**Covers:** S-26, S-26a, S-26b, S-26c, S-26d, S-26e, S-26g; AC-47, AC-110, AC-111, AC-147, AC-153, AC-161, AC-162.
**Depends on:** 59, 49.

**Files / modules:** `handlers/accounts.dart` (`ArchiveAccount`, `RestoreArchived`), `ui/accounts/`, `ui/savings/`

**Steps:**
1. `ArchiveAccount`: `accountInUse`, `accountHasSavings` by the check of `DeleteAccount` (phase 26), `balanceNotZero`; sources unbound; items and holds left. The accounts of a transfer rule count in `accountInUse` for both commands.
2. An empty goal can be closed since phase 37. Pot with money: destination choice; restored pot starts at 0. The account of an archived pot can be deleted meanwhile: restoring such a pot needs another account.

**Tests that must go green:**
- E2E: `S-26` — `app/integration_test/desktop/archive_test.dart`
- Integration: `S-26a`, `S-26b`, `S-26c` (capture harness), `S-26d`, `S-26e`, `S-26g`

**Verify:** `(cd server && dart test -j 1 test/integration)`; `(cd app && ../tool/with_server.sh flutter test --tags harness test/integration && ../tool/with_server.sh flutter test integration_test/desktop/archive_test.dart -d macos)`; `scenarios.py tests app server packages --only S-26,S-26a,S-26b,S-26c,S-26d,S-26e,S-26g`.

**Not in this phase:** counterparties (62).

## Phase 61 — UC-25: export and account deletion

**Goal:** the user saves all data as JSON and deletes the account.
**Covers:** S-2d, S-2n, S-27, S-27a, S-27b, S-27d, S-32a; AC-67, AC-120, AC-155, AC-171, AC-187, AC-199; screen 40; T-I7, T-E1.
**Depends on:** 60.

**Files / modules:** `server/lib/src/export/` (`Exporter`), `/v1/export`, `DELETE /v1/me` (`AuthService.deleteMe`), `ApiClient.export/deleteMe`, `ui/data/`

**Steps:**
1. `formatVersion: 1`, every list of UC-25.6 present (lists of later modules empty), through `ReplicaCodec`.
2. `deleteMe`: throttled; under the user lock delete all rows, tombstone sessions, delete `auth_events`. `transactions` refer to `transfers` and `balance_snapshots` and back, so first `transfer_id` and `discrepancy_of_snapshot` are set to null in `transactions` (one UPDATE), then the rows go in this order: `covered_expenses` (before `transactions` and `periods`), `review_items`, `transaction_history`, `transfers`, `balance_snapshots`, `transactions`, `accounts`. `transactions` are deleted in one statement because of `merged_into`. Every later table is added to this deletion and to the export in its own phase (`pairs.user_*` nulled: phase 65). `covered_expenses` is not exported: the server keeps it for itself, the reserve and its history are in `reserve_entries`.
3. Account deletion counts wrong passwords like sign-in (completes `S-2d`, `S-2n`). Screen says backups keep a copy up to 15 days. Web check: export file saving, no CSP violation. The data screen uses the refusal block of phase 17.
4. `👤 user` Restore drill, last step: delete an account again after a restore (completes `S-32a`, deploy §10).

**Tests that must go green:**
- E2E: `S-27` — `app/integration_test/desktop/data_test.dart`
- Integration: `S-2d`, `S-2n`, `S-27a`, `S-27b`; `test_account_deletion_makes_sign_in_impossible_and_data_gone` (the pair half is `S-27c`, phase 66)
- Unit (widget, both languages): `S-27d`
- Security: `test_sync_and_export_never_contain_secret_columns`, `test_session_end_reasons` (user deleted)
- Ops (`👤 user`): `S-32a`

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/data_test.dart -d macos)`; `scenarios.py tests app server packages --only S-2d,S-2n,S-27,S-27a,S-27b`.

**Not in this phase:** data of the optional modules (from phase 62 to phase 69).

## Phase 62 — UC-20: debts module

**Goal:** loans and repayments are kept per counterparty and affect "can spend" and the forecast.
**Covers:** S-9e, S-21, S-21a, S-21b, S-21c, S-21d; AC-43, AC-56, AC-105, AC-106, AC-132; screens 32, 11 (debt).
**Depends on:** 61.

**Files / modules:** `server/migrations/` (`counterparties`, `debt_records`), `handlers/debts.dart`, `engine/`, `ui/debts/`

**Steps:**
1. Commands of §4.3 [Debts]; `accountId` creates the transaction in the same step; `moduleDisabled` while the module is off.
2. Record deletion: the linked transaction loses the assignment; at or above the threshold it goes back to the review queue, else it is everyday (UC-25).
3. Module switch in setup and settings (`UpdateSettings(modules)`); debt rows in the S-26f table; restore of counterparties; debts in export and deletion. The `S-3` test is extended with this module.

**Tests that must go green:**
- E2E: `S-21` — `app/integration_test/desktop/debts_test.dart`
- Integration: `S-21a`, `S-21b`, `S-21c`, `S-21d`; deleted record returns its transaction by the threshold
- Unit: `S-9e`
- Unit (widget): the warning of AC-105 is shown before confirmation

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration test/security)`; `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/debts_test.dart -d macos)`; `scenarios.py tests app server packages --only S-21,S-21a,S-21b,S-21c,S-21d`.

**Not in this phase:** turning the module off (63).

## Phase 63 — UC-24: modules on and off

**Goal:** a module can be hidden and returned without losing data.
**Covers:** S-25; AC-46; screen 36.
**Depends on:** 62.

**Files / modules:** `ui/more/`, `ui/settings/`, `engine/` (module filters)

**Steps:**
1. A module that is off is excluded from `FeedBuilder` calculations and hidden in the UI.

**Tests that must go green:**
- E2E: `S-25` — `app/integration_test/desktop/modules_test.dart`

**Verify:** `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/modules_test.dart -d macos)`; `scenarios.py tests app server packages --only S-25`.

**Not in this phase:** second currency (64), pairs (65), scenarios (69).

## Phase 64 — UC-21: second currency and exchange

**Goal:** second-currency accounts are kept apart and exchanges are one event with both amounts.
**Covers:** S-22, S-22a, S-22b, S-22c, S-22d, S-25b; AC-44, AC-107, AC-133, AC-136, AC-193; screen 33.
**Depends on:** 63.

**Files / modules:** `server/migrations/` (`exchanges`), `handlers/exchange.dart` (`RecordExchange`), `engine/`, `ui/exchange/`, second-currency block in the feed

**Steps:**
1. Rate = pair of amounts, rounded only on display; separate period lines; excluded from "can spend", forecast, hints.
2. Module off hides accounts; notifications still recorded; `moduleDisabled`, and `exchangeNeedsBothAmounts` on edit. Exchange row in the S-26f table; exchanges in export and deletion; module switch, choice of the second currency and its threshold in setup and settings (extend the `S-3` test).

**Tests that must go green:**
- E2E: `S-22` — `app/integration_test/desktop/exchange_test.dart`
- Integration: `S-22a`, `S-22b`, `S-22c`, `S-22d`, `S-25b`

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/exchange_test.dart -d macos)`; `scenarios.py tests app server packages --only S-22,S-22a,S-22b,S-22c,S-22d,S-25b`.

**Not in this phase:** converting between currencies in totals (never, UC-21).

## Phase 65 — UC-22: joint payers

**Goal:** two users link and see only the shared ledger.
**Covers:** S-23, S-23a, S-23b, S-23e, S-23f; AC-104, AC-119, AC-201; screen 34; T-E2.
**Depends on:** 63.

**Files / modules:** `server/migrations/` (`pairs`), `handlers/sharing.dart` (`InvitePartner`, `AnswerInvitation`, `BreakPair`, `SetDefaultShares`), `handlers/settings.dart` (`UpdateSettings`), `ScopedDb.requireMember`, `ui/pairs/`

**Steps:**
> Since 2027-01-01 phase 81 (D-21) replaces the rule of one primary currency: the currency check in step 1, "accepting one compares the currencies again" in step 3 and the matching test. The rest of the phase stands.

1. `userNotFound`, `invitationRejected(self/linked/currency)`; only the invitee answers; pair rows logged for both members; `moduleDisabled` while off; module switch in setup and settings (extend the `S-3` test).
2. Pairs in export; account deletion nulls `pairs.user_*`.
3. `UpdateSettings` refuses to change the primary currency while the user has an active or broken pair → `invalidPayload(primaryCurrency)`; an invitation does not block it, accepting one compares the currencies again → `invitationRejected(currency)`.

**Tests that must go green:**
- Integration: account deletion nulls `pairs.user_*`; the export contains the pair (`S-27c` is complete in phase 66, with the ledger)
- E2E: `S-23` — `app/integration_test/desktop/pairs_test.dart` (second user through `vektor_sync` or a second sign-in; asserts the active pair only, the empty ledger screen is checked in phase 67)
- Integration: `S-23a`, `S-23b`, `S-23e`, `S-23f`; the primary currency cannot be changed with an active or broken pair, can be with an invitation, and accepting then is rejected
- Security: `test_inviter_cannot_accept_own_invitation`

**Verify:** `(cd server && dart test -j 1 test/integration test/security)`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/pairs_test.dart -d macos)`; `scenarios.py tests app server packages --only S-23,S-23a,S-23b,S-23e,S-23f`.

**Not in this phase:** shared expenses (66, 67).

## Phase 66 — UC-23 server: shared expenses and settlements

> Since 2027-01-01 the amounts of a ledger are in the currency of its pair, not in the primary one (phase 81), and a record can be marked as paid from an account in another currency (phase 82).

**Goal:** shared expenses count once, split by shares, with history for both.
**Covers:** S-23c, S-23d, S-24a, S-24b, S-24c, S-24d, S-24e, S-25a, S-27c; AC-42, AC-65, AC-66, AC-68, AC-109, AC-159, AC-198; T-I3.
**Depends on:** 65.

**Files / modules:** `packages/vektor_core` (`Shares`, `ShareSpec`), `server/migrations/` (`shared_expenses`, `settlements`, `shared_history`), `handlers/sharing.dart`, `engine/`, `ReplicaCodec`

**Steps:**
1. `Shares.split`: non-payer half-even, payer the rest; `sharesMismatch`, `pairBroken`.
2. Handlers write only pair tables and the caller's own transaction; `transactionId` never replicated to the partner. Shared and settlement rows in the S-26f table; export includes the ledger data; account deletion keeps the partner's ledger, and the text of its screen says so (`dataDeleteText`, the sentence "Shared ledgers…" of the mock-up).
3. Deleting a shared record or a settlement: the linked transaction loses the assignment; at or above the threshold it goes back to the review queue, else it is everyday.

**Tests that must go green:**
- Integration: `S-23c`, `S-24a`, `S-24c`, `S-24d`, `S-24e`, `S-25a`, `S-27c`; deleted record returns its transaction by the threshold
- Unit: `S-24b`
- Security: `S-23d`, `test_partner_replica_has_no_member_transaction_ids`, `test_partner_edit_does_not_write_member_transactions`

**Verify:** `(cd packages/vektor_core && dart test)`; `(cd server && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-23c,S-24a,S-24c,S-24d,S-24e,S-25a,S-27c`.

**Not in this phase:** ledger screens (67).

## Phase 67 — UC-23: shared ledger screens

**Goal:** both members see the balance, records and history and settle up.
**Covers:** S-24, S-21e; AC-41, AC-173; screens 35, 11 (shared, settlement).
**Depends on:** 66.

**Files / modules:** `app/lib/src/ui/ledger/`

**Steps:**
1. All states of row 35; assignments "shared expense" and "settlement" in review and entry.

**Tests that must go green:**
- E2E: `S-24` — `app/integration_test/desktop/ledger_test.dart`
- Unit (widget): `S-21e`

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/ledger_test.dart -d macos)`; `scenarios.py tests app server packages --only S-24`.

**Not in this phase:** more than two members (spec §9).

## Phase 68 — UC-19 engine: what-if scenarios

**Goal:** scenarios produce a forecast layer and can be applied to the plan.
**Covers:** S-20a; AC-108.
**Depends on:** 63.

**Files / modules:** `server/migrations/` (`scenarios`), `handlers/scenarios.dart` (`SaveScenario`, `ToggleScenario`, `DeleteScenario`, `ApplyScenario`), `engine/scenario_planner.dart` (`ScenarioPlanner`), `ScenarioLayer`

**Steps:**
1. `ScenarioChange` of §4.1; a change for a deleted item is "not applicable", ignored in the layer and on apply; apply needs a reason.
2. `ApplyScenario` in one transaction (§4.3): income, contribution and plan-amount changes become plan versions, an extra expense a `MandatoryPayment` or a non-repeating `YearlyEvent`; then the scenario is off and stays in the list. If an applicable change starts before the current period, nothing changes (`closedPeriodsNotRewritten`).
3. Module switch; `moduleDisabled`; scenarios in export and deletion.

**Tests that must go green:**
- Integration: `S-20a` (incl. off and listed after apply; refusal for a closed period)
- Unit: the layer of each change kind, incl. goal dates under the scenario
- Integration: apply of each kind (`IncomeChange`, `ExtraExpense` every period and once, `ContributionChange`, `PlanAmountChange`)

**Verify:** `(cd server && dart test test/engine && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-20a`.

**Not in this phase:** screens (69).

## Phase 69 — UC-19: scenario screens

**Goal:** a scenario is shown over the forecast without changing it.
**Covers:** S-20, S-20b; AC-45; screens 31, 4 (layer).
**Depends on:** 68.

**Files / modules:** `app/lib/src/ui/scenarios/`, `ForecastChart`, `PayoutRoad`, `app/lib/src/local/` (`scenarios` in `LocalDb`, `schemaVersion` raised, `UserData.scenarios`)

**Steps:**
1. Forms for the four `ScenarioChange` kinds; toggle; apply with a reason; after apply the scenario is shown off; the closed-period refusal is shown; module switch in setup and settings (extend the `S-3` test).

**Tests that must go green:**
- E2E: `S-20` — `app/integration_test/desktop/scenarios_test.dart`
- Unit (widget): `S-20b`
- Unit (widget): `S-8e` — a switched-on scenario that makes a later payout short does not change which payouts the feed shows — `app/test/ui/feed/forecast_test.dart` — AC-203

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test && ../tool/with_server.sh flutter test integration_test/desktop/scenarios_test.dart -d macos)`; `scenarios.py tests app server packages --only S-20`.

**Not in this phase:** comparing scenarios side by side (not in the spec).

## Phase 70 — Golden tests of key screens

**Goal:** the look of the key screens is fixed, light and dark.
**Covers:** §13 "golden tests after the UI phase".
**Depends on:** 69.

**Files / modules:** `app/test/golden/` (feed, breakdown, review, plan, savings, payout allocation — phone, and the desktop layouts of `ui.md`), tag `golden`

**Steps:**
1. Compare each golden by eye with the PNG of the same name in `docs/ui/screens`; fix differences.
2. Goldens are produced on Linux: `e2e-desktop` runs them and uploads failures; a manual workflow input regenerates and uploads them.
3. Check that no button clips with Russian texts.

**Tests that must go green:**
- Golden: light and dark for each listed screen

**Verify:** CI `e2e-desktop` → `flutter test --tags golden` green.

**Not in this phase:** goldens of every screen state.

## Phase 71 — Release acceptance: manual checks

**Goal:** what cannot be automated is checked on real devices.
**Covers:** S-1n, S-1o, S-8d, S-13a, S-17m (M-1, M-2).
**Depends on:** 70.

**Files / modules:** none; results go into the release notes.

**Steps:**
1. `👤 user` Release, deploy, install on the reference phone (2022 Android, 4 GB). On the released app: M-1.1 = `S-13a`, M-1.2 = `S-1n`, M-2.3 = `S-1o`.
2. `👤 user` M-2.1 = `S-8d`, M-2.2 = `S-17m`: a profile build on the reference phone over `adb reverse` against a throwaway local server whose database is filled by `tool/generate_history.dart` (phase 42), never the real server (§9).
3. `👤 user` Open the web version through the public address: no CSP violation; non-browser clients get no challenge.
4. `👤 user` Build the iOS app from the tag in Xcode, in a temporary copy with `patrol` removed from `app/pubspec.yaml` and `flutter pub get` run; check that no binary of the app contains `Patrol` symbols (T-I13); then run the manual entry and import flows.

**Tests that must go green:**
- Manual: the five items above — system screens, vendor firmware and the reference phone cannot be driven in CI

**Verify:** all items recorded as passed.

**Not in this phase:** fixes; a failed item opens its own phase.

## Changes of 2027-01-01 (phases 72–84)

These phases do not depend on 68–71. Phases 72–80 do not change the server code or the schema and end with a release (phase 80). Phases 81–84 are the currency of a shared ledger; release them together (phase 84). A release that is cut between 81 and 84 carries migration 021, so steps 3–6 of phase 84 apply to it.

## Phase 72 — Day of the month in a grid

**Goal:** the payout day and the day of a payment are chosen by one tap in a grid of 31 numbers; another month no longer forgets the day.
**Covers:** S-4i; AC-202.
**Depends on:** —

**Files / modules:**
- `app/lib/src/ui/day_grid.dart` — `pickDayOfMonth(context, {selected, days = 31})` → `int?`
- `app/lib/src/ui/plan/schedule_fields.dart` (`ScheduleFields`), `app/lib/src/ui/plan/payment_fields.dart`
- `app/lib/l10n/app_en.arb`, `app_ru.arb`, `app_uk.arb` — what a screen reader says for a day

**Steps:**
1. `DayGrid` as in `ui.md` "Day of the month": a panel at the field where the content is at least 800 wide (times the text scale), below that from the bottom of the screen; 7 in a row, each at least 44 × 44, no days of the week; the chosen one filled with `accent`; a tap chooses and closes, a tap outside or "back" returns null; arrows move the focus, Enter chooses; a screen reader says "20th". The panel is opened and awaited in the tap handler (no side effects in `initState` / `build`, D-16).
2. The payout day and the day of a payment open it; dates stay in the calendar of `DateField`. The line about a short month stays under the field.
3. A yearly payment passes `days` = the length of the chosen month (29 for February, 31 while no month is chosen). In `FrequencyFields._handleMonth` a day that the new month does not have becomes its last day instead of null.

**Tests that must go green:**
- Unit (widget): `S-4i` — `app/test/ui/plan/day_grid_test.dart` — AC-202

**Verify:** `lefthook run pre-commit --all-files`; `(cd app && flutter test --exclude-tags harness,golden test)` → green, including the existing tests of the payout and payment forms.

**Not in this phase:** the calendar of specific dates.

## Phase 73 — Shorter feed, no cover card in the plan

**Goal:** the feed shows the 3 nearest payouts and the first shortfall; the plan has no card "Each payout has to cover"; the group of contributions is named with the cushion.
**Covers:** S-8e, S-8 (changed); AC-203, AC-8.
**Depends on:** —

**Files / modules:**
- `app/lib/src/ui/feed/payout_road.dart` (`PayoutRoad`)
- `app/lib/src/ui/plan/plan_section.dart`; delete `app/lib/src/ui/plan/plan_total.dart` (`PlanTotal`)
- `app/lib/l10n/app_en.arb`, `app_ru.arb`, `app_uk.arb` (and the generated files)
- `app/test/ui/plan/plan_numbers_test.dart`, `app/integration_test/desktop/forecast_test.dart`

**Steps:**
1. `PayoutRoad` keeps "all shown" only in its `State` (§4.6). Folded: payouts 1–3 and, when it is further away, the first one with a shortfall in the main forecast (not of a scenario); the line of the road is broken where payouts are left out. "Show all 12" under the list, then "Show fewer". The same on every width. The chart keeps all payouts. With nothing left out there is no button.
2. `payoutContributions` becomes "Contributions to savings pots and the cushion" in the three languages; it is used in the feed and on the page of a payout.
3. Remove `PlanTotal`, the texts `planCover`, `planCoverNoEvents`, `planCoverNoPayments`, `planCoverIncome`, and in `plan_numbers_test.dart` only what tests that card. Nothing takes its place; the server numbers do not change.
4. Tests that look for a payout past the third one tap "Show all 12" first.

**Tests that must go green:**
- Unit (widget): `S-8e` — `app/test/ui/feed/forecast_test.dart`: shortfall on payout 6, on payout 2, none, a delayed payout, the chart with 12 — AC-203
- E2E: `S-8` (`forecast_test.dart`) taps "Show all 12" and then checks 12 payouts — AC-8
- Unit (widget): the existing plan tests without the card

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `tool/check_l10n.sh`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/forecast_test.dart -d macos)` → green; `grep -r planCover app/lib app/test` finds nothing.

**Not in this phase:** scenario screens (69).

## Phase 74 — Smaller spacing

**Goal:** 16 inside a card, 8 between cards, 12 at the edges of the screen; no touch target below 44.
**Covers:** `ui.md` "Spacing" (decision of 2027-01-01).
**Depends on:** 73.

**Files / modules:**
- `docs/ui/tokens.json` — spacing
- `app/lib/src/ui/theme.dart` (`AppSpace`), `app_card.dart`, `entry.dart` and the other pressable lines inside cards
- `app/test/ui/theme_test.dart`, `states_test.dart`; `docs/ui/components/light.png`, `dark.png`

**Steps:**
1. `cardPadding` 16, `betweenCards` 8, `screenEdge` 12; `inline` 8 and `touchTarget` 44 stay. `betweenFields` 12 is new: the fields of a form, which used `betweenCards`, keep their distance, so that a label belongs to the field under it. Tokens, theme and tests change in this one PR.
2. A pressable line inside a card: the highlight begins 4 from the edge of the card and keeps 12 to the text, so the text is in line with the other texts at 16.
3. Fix the places that had the old numbers as literals and that now clip or misalign, also in a large font.
4. Take the pictures of the components again: `VEKTOR_SHOWCASE=../docs/ui/components flutter test test/ui/states_test.dart` in `app/`.

**Tests that must go green:**
- Unit (widget): `theme_test.dart` (every value equals `tokens.json`), `states_test.dart` (paddings, highlight, 44)

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)` → green; the two pictures are looked at by eye.

**Not in this phase:** colours (75), widths (76, 77).

## Phase 75 — Four palettes

**Goal:** the palette is chosen on the device apart from the mode, and applies at once, also on the sign-in screen.
**Covers:** S-34a, S-34b; AC-208, AC-209.
**Depends on:** 74.

**Files / modules:**
- `app/lib/src/ui/palettes.dart` — `AppPalette` (`warmRoad`, `sea`, `forest`, `graphite`; `light`, `dark` → `ThemeData`)
- `app/lib/src/ui/theme.dart` (one `_theme(colours)`, `AppColors`), `sun_block.dart`, `app/lib/main.dart`
- `app/lib/src/local/theme_setting.dart` — `ThemeSetting` with `value`: `AppLook(mode, palette, …)`, `chooseMode`, `choosePalette`
- `app/lib/src/ui/app_scope.dart`, `settings/theme_screen.dart`, `settings/settings_screen.dart`, the three ARB files
- `docs/ui/tokens.json` — `color.<warmRoad|sea|forest|graphite>.<light|dark>.<role>`, the roles as before (today `color.<light|dark>.<role>`); the rest of the file stays
- `app/test/ui/palettes_test.dart`, `theme_test.dart`, `local/theme_setting_test.dart`, `ui/settings/theme_screen_test.dart`

**Steps:**
1. Colours by the table of `ui.md` "Palettes"; `ok`, `okSoft`, `bad`, `badSoft`, `sunDeep`, `sunSoft`, `warn` are those of Warm road in all. `lightTheme` and `darkTheme` go away; `VektorApp` gets the two themes of the chosen palette. What is always light on the sun takes the light variant of the same palette from `AppColors`.
2. `ThemeSetting`: the key `theme` stays as in v1.0.0, `palette` is new; each choice writes only its own key; a missing or unknown value is the default of that key alone; read once in `main()`; a sign-out keeps both.
3. The theme screen shows each palette by name and colours; a tap applies at once, without a button and without the server.
4. The logo inside the app takes the colours of the theme (`ui.md` "Logo").

**Tests that must go green:**
- Unit: `S-34a` — `theme_setting_test.dart` and `theme_screen_test.dart` — AC-208
- Unit: `S-34b` — `palettes_test.dart`: for each of the 8 variants every pair of text and background that the app uses is at least 4.5, icons and focus rings at least 3, `warn` differs from `bad` and `accent`; `theme_test.dart` compares all of them with `tokens.json` — AC-209

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)` → green; `tool/check_l10n.sh`.

**Not in this phase:** the icon of the app (78, 79).

## Phase 76 — `CardColumns`: screens and forms over the whole width

**Goal:** sections, opened screens and forms use 1 to 4 columns by the width of the content; no screen is cut to the height of a phone.
**Covers:** D-23; AC-207 (the part without long lists; the row `S-34f` goes green in phase 77).
**Depends on:** 73, 74.

**Files / modules:**
- `app/lib/src/ui/card_columns.dart` — `CardColumns(children)`, `columnsFor(width, textScale, cards)` → 1…4
- `app/lib/src/ui/screen_layout.dart` (`ScreenLayout`), `command_form.dart` (`CommandForm`), `section.dart`
- `feed/feed_section.dart`, `plan/plan_section.dart`, `savings/savings_section.dart` and the other screens built on `ScreenLayout`
- `app/test/ui/card_columns_test.dart`

**Steps:**
1. `columnsFor`: 1, from 800 two, from 1200 three, from 1600 four; the widths grow with the text scale; at most as many as cards.
2. `CardColumns` is a render object over one list of children in the order of the phone: contiguous columns, the tallest as short as possible, children never move to another parent. The cut is made anew only when the number of columns, the text scale or the list of children (by key) changes; while a text field has the focus a new child goes into the column of the one before it. No side effects in lifecycle methods (D-16).
3. Traversal: `FocusTraversalGroup` with `WidgetOrderTraversalPolicy`, a group for each child, `OrdinalSortKey` by index. What belongs together (a card and its warning, what a tap opens) is one child.
4. `ScreenLayout` and the sections put their cards into it; the whole screen scrolls; the limit of 844 goes. `CommandForm` gives its groups of fields as separate children; fields and buttons at most 480, a line of text 720. A button that a phone always shows is always shown here too. The sign-in and a new password before the first screen stay one card, at most 480. Panels (day of the month, calendar, clock) keep the size of their content.
5. The copies of `_twoColumnsFrom` in the feed, the plan and the savings go, and the 800 of `DayGrid` (72) becomes `columnsFor(width, textScale, 2)`. `Section.width` and `ScreenLayout.twoColumnsFrom` stay until phase 77 for the history, the import preview and the template editor.

**Tests that must go green:**
- Unit: `columnsFor` (799 → 1, 800 → 2, 1200 → 3, 1600 → 4, fewer cards than columns, a larger text scale); the cut
- Unit (widget): typing and opening something in a card moves no card; a field keeps text and focus when the window changes size; Tab and semantics in the order of the phone

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)` → green; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop -d macos)` → green.

**Not in this phase:** long lists and the statement editor (77); goldens (70).

## Phase 77 — Wide window: long lists and every screen

**Goal:** long lists are in blocks with their own columns, and no screen after the sign-in keeps the old two-column code.
**Covers:** S-34f; AC-207.
**Depends on:** 76.

**Files / modules:**
- `app/lib/src/ui/history/history_screen.dart`, `import/statement_preview_view.dart`, the list of currencies (`settings/currency_screen.dart`)
- `app/lib/src/ui/templates/statement_template_screen.dart`, `screen_layout.dart` (`ScreenLayout.side`), `section.dart`
- `app/test/ui/wide_window_test.dart`

**Steps:**
1. A long list stays lazy, as a list of blocks, each a `CardColumns`. A list with days has whole days in a block, closed by the day with which it has 100 lines or more; other lists have 100 in a block. The next block begins in the first column.
2. The statement template editor is the only exception: from two columns on, what is recognized and the page of the file stay beside the fields (`ScreenLayout.side`) and are read after them.
3. `ScreenLayout.twoColumnsFrom`, `Section.width` and the rest of `_twoColumnsFrom` go away.
4. Walk every screen after the sign-in at 1920 wide and fix those with an empty field at the sides or a field wider than 480.

**Tests that must go green:**
- Unit (widget): `S-34f` — `wide_window_test.dart`: the screens at 1920, the widths 799 / 800 / 1200 / 1600, columns of at least 366, scrolling as a whole, fields at most 480, Tab and semantics order, a list of 250 lines by blocks with whole days, the editor as the exception — AC-207

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)` → green; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop -d macos)` → green.

**Not in this phase:** goldens (70).

## Phase 78 — Icon follows the theme on Android

**Goal:** with the switch on, the app has the icon of the palette after it is left or the screen is locked; there is exactly one icon.
**Covers:** S-34, S-34c; D-22; AC-210, AC-211; T-I9, T-I10.
**Depends on:** 75.

**Files / modules:**
- `app/android/app/src/main/AndroidManifest.xml`; `app/android/app/src/main/kotlin/app/vektor/VektorActivity.kt` (was `MainActivity.kt`), `LauncherIcon.kt`, `SilenceWorker.kt`; icon resources in `res/`
- `app/lib/src/app_icon/` — `AppIcon` (`show(AppPalette)`), `AndroidAppIcon` over the `MethodChannel` `vektor/app_icon`
- `app/lib/src/local/theme_setting.dart` (`isIconFollowing`, `followWithIcon(bool)`), `ui/app_scope.dart`, `main.dart`, `settings/theme_screen.dart`, the three ARB files
- `tool/check_apk_manifest.sh` and its copy in `.github/workflows/release.yml`, `tool/check_android_sources.sh`, their tests in `tool/test/`
- `app/android/app/src/androidTest/kotlin/app/vektor/` — `MainActivityWakeTest.kt` follows the new class name; the icon test beside it

**Steps:**
1. `VektorActivity` is `exported=false`. Four `activity-alias` `.MainActivity` (Warm road, enabled), `.IconSea`, `.IconForest`, `.IconGraphite`, each with one `MAIN` / `LAUNCHER` filter and no other intent filter, target `VektorActivity`, a literal `enabled`, its own icon. Names are never renamed or removed afterwards. Icons: the colours of `ui.md` "Logo", the same set of files as the current `ic_launcher`; the monochrome one is the same for all.
2. `LauncherIcon` compares the wanted alias with the state of all four in `PackageManager`; enables the new one and disables the others with `DONT_KILL_APP` (Android 13+ in one `setComponentEnabledSettings`, older one by one, the new one first).
3. `VektorActivity.onStop` makes the change: not on a configuration change and not while something that the app has opened is on top. At a start with two aliases enabled the unwanted one is disabled at once, unless the open task was started by it.
4. `AndroidAppIcon.show` only says which icon is wanted: method `show` of `vektor/app_icon` with the name of the palette, answered in `VektorActivity.configureFlutterEngine` only. `main()` makes the `AppIcon`, calls it at the start and gives it to `AppScope.appIcon` (`AppIcon?`, also in `updateShouldNotify`); the handlers of `ThemeScreen` call it after `ThemeSetting`; the capture engine never does. Without the switch: Warm road.
5. `SilenceWorker` opens `VektorActivity` by an explicit intent.
6. The switch stands under the palettes, off by default, key `iconFollowsTheme`, with the text of `ui.md` "Logo" seen before it is turned on and while it is on. No switch on macOS, Linux and iOS (`AppScope.appIcon` null), and none on the web until phase 79.
7. Both manifest checks and the source check: the allowlist of T-I10 (four aliases, the activity not exported, one `MAIN` / `LAUNCHER` filter each and no other intent filter on an alias, no other component with such a filter, `enabled` true only for `.MainActivity`).

**Tests that must go green:**
- E2E (instrumented Kotlin, run by `patrol test`): `S-34`, `S-34c` — the IDs in the test names or comments, so that `scenarios.py` finds them — AC-210, AC-211. A notification after the end of the process is not here but in M-1.3 (80): the test runs in that process, and `am kill` does not end one with a connected listener
- Security: `tool/test/check_apk_manifest_test.dart` (also an alias with a second intent filter is refused), `check_android_sources_test.dart`
- Unit (widget): the switch and its warning

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `dart test tool/test`; `tool/check_android_sources.sh`; `(cd app && flutter build apk --release) && tool/check_apk_manifest.sh`; on an emulator `tool/with_server.sh tool/e2e_android.sh integration_test/android` → green; CI `e2e-android` green.

**Not in this phase:** the web icon (79); the check on a phone (80).

## Phase 79 — Icon of the browser tab

**Goal:** on the web the tab icon follows the palette at once when the switch is on.
**Covers:** S-34d; AC-210.
**Depends on:** 78.

**Files / modules:**
- `app/lib/src/app_icon/` — `WebAppIcon`; `app/lib/src/ui/palettes.dart` — `AppPalette.tabIcon`
- `app/web/favicon-sea.png`, `favicon-forest.png`, `favicon-graphite.png`; `app/lib/src/ui/settings/theme_screen.dart`, the three ARB files
- `tool/web_check/tests/load.spec.ts`; `app/test/app_icon/app_icon_test.dart`

**Steps:**
1. `WebAppIcon.show` sets the `href` of `link[rel=icon]` to `AppPalette.tabIcon`: `/favicon.png`, `/favicon-sea.png`, `/favicon-forest.png` or `/favicon-graphite.png`; Warm road without the switch. Same origin, so the CSP does not change; `manifest.json` is not touched. The web-only code stays behind a conditional import.
2. The switch is shown on the web with "The icon of the tab changes."
3. `tool/web_check`: each of the four files answers 200 with `image/png`; with `palette` and `iconFollowsTheme` put into `localStorage` before the page is opened, in the form in which `shared_preferences` saves them, the `href` of `link[rel=icon]` is that of the palette, without the switch `/favicon.png`.

**Tests that must go green:**
- Unit: `S-34d` — `tabIcon` of each palette; through a substitute of `AppIcon` in `AppScope`: a tap on a palette and on the switch asks for the right icon at once; no switch where `appIcon` is null — AC-210
- CI `web`: the `href` in a browser (step 3)

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; CI `web` → green, no CSP violation.

**Not in this phase:** the icon of an installed web version.

## Phase 80 — APK for arm64 only, and the release of phases 72–80

**Goal:** the released APK has only `arm64-v8a`, is at most 40,000,000 bytes, and installs over v1.0.0.
**Covers:** S-30a, S-34e (M-1.3); D-24; AC-211 (the part after the end of the process), AC-212.
**Depends on:** 78; the release also needs 72–77 and 79.

**Files / modules:**
- `app/android/app/build.gradle.kts`
- `.github/workflows/ci.yml` (job `android`), `release.yml` (jobs `apps`, `sign`)
- `tool/check_apk_manifest.sh`, `tool/test/check_apk_manifest_test.dart`

**Steps:**
1. In the release variant only: `packaging.jniLibs.excludes` of `lib/armeabi-v7a/**` and `lib/x86_64/**` in `androidComponents.onVariants`. The debug variant keeps all (the emulator is x86_64).
2. `flutter build apk --release --target-platform android-arm64` in `ci.yml` and `release.yml`; never `--split-per-abi`.
3. `check_apk_manifest.sh` and its copy in the step `Merged manifest`: `lib/` has exactly `arm64-v8a` with `libapp.so`, `libflutter.so`, `libpdfium.so`, `libsqlite3.so`, `libpdfrx_pdfium_gate.so`, `libdatastore_shared_counter.so`; at most 40,000,000 bytes; when `GITHUB_REF_NAME` is a tag `v*`, its `versionName` and `versionCode`. The step `Sign` checks the size of the signed file. The job keeps only its four steps and no checkout.
4. The test makes the made-up APK a real zip with the libraries and the manifest; a missing library, one more, another architecture, over the size and the version of another tag are each refused.
5. `👤 user` After the merge: tag the release, approve the signing, deploy the server (the web build comes with its image; no schema change while phase 81 is not merged).
6. `👤 user` On the released APK (`deploy.md` §10, S-30a): `unzip -l`, size, `aapt2 dump badging`; install it over v1.0.0: data, session and notification access are still there.
7. `👤 user` M-1.3 = `S-34e` on a phone of a maker with its own launcher (and one with Android 12 or older when there is one): one icon after a change, autostart and access still given; then restart the phone, do not open Vektor, and a new notification of the bank is recorded (AC-211).

**Tests that must go green:**
- Security: `tool/test/check_apk_manifest_test.dart` (both copies of the check)
- Manual / ops: `S-30a` on the released file — a real release cannot be made in CI; `S-34e` — launchers of phone makers cannot be driven in CI, and a test cannot end its own process

**Verify:** `dart test tool/test`; `(cd app && flutter build apk --release --target-platform android-arm64) && tool/check_apk_manifest.sh` → 0; CI green; steps 5–7 recorded as passed.

**Not in this phase:** app bundle, one APK per architecture.

## Phase 81 — Currency of a shared ledger on the server

**Goal:** two users with a currency in common can keep a ledger in it; an app of v1.0.0 goes on working.
**Covers:** S-23b, S-23g, S-23h, S-23i, S-24f, S-25c, S-25d; AC-104, AC-204, AC-205, AC-206; D-21; T-E2.
**Depends on:** 65, 66. Merge after the release of phase 80.

**Files / modules:**
- `packages/vektor_core` — `InvitePartner(login, currency?)`, `AnswerInvitation(pairId, accept, currency?)`, `CommandCodec`, `InvitationRefusal.inviterCurrency`, `.changed`
- `server/migrations/021_ledger_currency.sql`
- `server/lib/src/commands/handlers/sharing.dart`, `settings.dart`; `store/pair_store.dart`, `scoped_db.dart` (`StoredPair.currency`), `change_log.dart` (null is the primary currency of the sender); `engine/state_loader.dart`, `user_state.dart`, `everyday_spending.dart`, `feed_builder.dart`; `ledger/shared_ledger.dart`, `assignment_service.dart`
- `app/lib/src/ui/pairs/pair_text.dart`, the three ARB files — only the texts of the two new reasons, so that the app compiles
- `.github/workflows/ci.yml` (job `compat`)

**Steps:**
1. Migration 021 as in D-21: `pairs_check1` is replaced by `pairs_currency_known`; waiting and declined pairs get the primary currency of `invited_by`, each change in the log of both members with its own rev, `users.rev` moves to the last one; `shared_links.is_other_currency boolean NOT NULL DEFAULT false`, without a `CHECK` (used from phase 82). Active and broken pairs stay.
2. `InvitePartner` and `AnswerInvitation` exactly as the row of §4.3: the order of the refusals, a waiting invitation takes a new currency, `changed` is checked before everything else about the answer, without `currency` only a ledger in the primary currency can be accepted.
3. Every amount of a record is in the currency of the pair; its account and transaction are in it; `Shared` / `Settlement` fit only a transaction on an account in it, in either currency of the user; the threshold is that of the account.
4. While an active ledger is in the second currency of the caller and that module is off, every command on it except `BreakPair` is `moduleDisabled(secondCurrency)`. The second currency cannot be changed while an active link's ledger is in it; a broken one does not hold it.
5. Engine: `UserState.shared` leaves out only ledgers in the present second currency while its module is off; `EverydaySpending` takes records in `state.currency`; `FeedView.shared` is summed by pair. No sum has two currencies.
6. `compat` (`deploy.md` §3 rule 4, §5): after `/health`, two made-up users with one primary currency and a session each (`psql`, token as SHA-256), `invitePartner` and `answerInvitation` by `curl` against the previous release on the new schema; the pair is active with that currency.

**Tests that must go green:**
- Integration: `S-23b`, `S-23g`, `S-23h` — `server/test/integration/pairs_test.dart` — AC-104, AC-204
- Integration: `S-23i` — `migrator_test.dart` (a database before 021 with two waiting and one declined invitation)
- Integration: `S-24f`, `S-25c`, `S-25d` — `shared_test.dart` — AC-205, AC-206
- Security: `test_inviter_cannot_accept_own_invitation`, `test_partner_edit_does_not_write_member_transactions`, the existing tests of the ledger
- Unit: codec of the two commands with and without `currency`
- Contract: job `compat`

**Verify:** `(cd packages/vektor_core && dart test)`; `(cd server && dart test test/engine && dart test -j 1 test/integration test/security)`; `(cd app && flutter test --exclude-tags harness,golden test)`; CI `compat` → green; `scenarios.py tests app server packages --only S-23b,S-23g,S-23h,S-23i,S-24f,S-25c,S-25d`.

**Not in this phase:** `isOtherCurrency` (82); screens (83, 84); a release (84).

## Phase 82 — "From an account in another currency" on the server

**Goal:** a record can be marked as paid from an account in another currency; it counts in the ledger and not in the own everyday spending, and the other member learns nothing of it.
**Covers:** S-24g; AC-205; D-21; T-I3.
**Depends on:** 81.

**Files / modules:**
- `packages/vektor_core` — `isOtherCurrency?` of `RecordSharedExpense`, `EditSharedExpense`, `RecordSettlement`, `EditSettlement`, `CommandCodec`
- `server/lib/src/commands/handlers/sharing.dart`; `store/shared_store.dart` (`findSharedLink`, `setSharedLink`), `replica_codec.dart`, `change_log.dart`, `state_store.dart`; `engine/state_loader.dart`, `everyday_spending.dart`; `ledger/assignment_service.dart` (`_checkShared`), `shared_ledger.dart`

**Steps:**
1. The command rules of §4.3: only for an expense that the caller has paid and for a settlement of either direction, whoever made the record, only without an own transaction; else, and with `transactionId` or `accountId`, true is `invalidPayload(payload.isOtherCurrency)`. Absent: false for a new record, an edit leaves it.
2. The mark is in force (§5, `shared_links`) only while the link of this user has no `transaction_id` and the record is a settlement or an expense that this user has paid. This is **one** SQL expression in `shared_store.dart`, used by both `ChangeLog` (so also the replica and the export) and `StateLoader`. A stored true means nothing elsewhere. No `CHECK`: it would break a link made by v1.0.0.
3. A row that is made only for the mark: `is_author = false`, `amount = 0`, `date` = that of the record; taking the mark off deletes it. In a row that was there before, the mark changes nothing else (also not `is_author`) and the row stays.
4. `findSharedLink` also returns the amount, and `_checkShared` counts as a link only a row with a `transaction_id` or an amount above 0, so the check of the archive passes a mark-only row by. `setSharedLink`, when it links a transaction, writes `is_other_currency = false`. Check every other reader of `shared_links` for a row without a transaction; `settle` / `follow` do not delete a mark-only row.
5. Stored only in `shared_links` of the caller; no history; a change of the mark alone is in the change log of the caller only. `ReplicaCodec`: `is_other_currency` comes from the `LEFT JOIN` with the link of the reader and is true only when the mark is in force.
6. `EverydaySpending` leaves out the records whose mark is in force. In a ledger in the second currency no number changes.

**Tests that must go green:**
- Integration: `S-24g` — `shared_test.dart`, every clause of the row, among them: the other member corrects the payer to themselves → the share counts again and the replica has no mark; marked, unmarked, then linked to a transaction that is changed → the record does not change; a transaction of an archived account is refused as for a record without a mark; linking a marked record takes the mark off — AC-205
- Security: `server/test/security/shared_test.dart` — rows, change log, rev, history and export of the joint payer are the same with the mark and without it (T-I3)
- Unit: codec of the four commands with and without the field

**Verify:** `(cd packages/vektor_core && dart test)`; `(cd server && dart test test/engine && dart test -j 1 test/integration test/security)`; `scenarios.py tests app server packages --only S-24g`.

**Not in this phase:** screens (84).

## Phase 83 — Currency of a ledger in the app

**Goal:** the one who invites chooses the currency, the invited one sees it before the answer, and every ledger shows its own currency.
**Covers:** S-23 (changed), S-24 (unchanged flow); AC-104, AC-204, AC-205, AC-206 (screens).
**Depends on:** 81.

**Files / modules:**
- `app/lib/src/ui/pairs/` — `invite_screen.dart`, `pairs_screen.dart`, `pair_text.dart`, `pairs_off_block.dart`
- `app/lib/src/ui/ledger/`; `settings/settings_screen.dart`, `currency_field.dart`; `assign/`, `entry/`, `review/`, `history/` where a link or an amount of a ledger is shown; `local/pair.dart`, `user_data.dart`
- the three ARB files
- `app/integration_test/desktop/pairs_test.dart`, `ledger_test.dart`; `app/test/ui/pairs/`, `ledger/`, `settings/`

**Steps:**
1. The invitation form: "Currency of the ledger" with two chips, the main one chosen; with one currency a line of text; "cannot be changed later"; the note about the second currency. The refusal stands at the field (texts of `ui.md`, `UC-22_Pairs_*`, currency). "Invite again" sends the currency of the declined invitation.
2. A received invitation names the currency; `AnswerInvitation` sends the one shown. Texts for `inviterCurrency` and `changed`; with "Second currency" off "Accept" is disabled with a line that leads to the settings, "Decline" works.
3. Amounts of a pair are in `Pair.currency`, never the primary one; only accounts and transactions in it are offered; the code of the currency only for a user with two; the line "Not part of your everyday spending…" in a ledger in the second currency.
4. A ledger in the present second currency with the module off: no records and no balance, the text that says which module to turn on, "Break the link" works. A broken ledger in a currency that the user does not have is read-only, whatever the module.
5. Settings: the second currency is fixed by an account in it or by an active link's ledger, with the line why.
6. "Shared expense" and "Settlement" are offered only with links whose ledger is in the currency of the account (`UC-14_Assign_*`).

**Tests that must go green:**
- E2E: `S-23` — `pairs_test.dart`: B sees the currency and accepts
- E2E: `S-24` — `ledger_test.dart` stays green — AC-41
- Unit (widget): the states of steps 1–5

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `tool/check_l10n.sh`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/pairs_test.dart -d macos && ../tool/with_server.sh flutter test integration_test/desktop/ledger_test.dart -d macos)` → green.

**Not in this phase:** "From an account in another currency" (84).

## Phase 84 — "From an account in another currency" in the app, and the release of phases 81–84

**Goal:** the choice is there for a user with two currencies, and the server and all apps are updated before the first ledger in a second currency.
**Covers:** AC-205 (screens); `deploy.md` §6, §3 rule 6.
**Depends on:** 82, 83.

**Files / modules:**
- `app/lib/src/local/shared_record.dart` (`is_other_currency`, false when absent)
- `app/lib/src/ui/ledger/record_form_screen.dart`, `record_screen.dart`, `ledger_text.dart`; `assign/` (a marked record is not offered for a transaction); the three ARB files
- `app/test/ui/ledger/`

**Steps:**
1. With two currencies the list of accounts of an own purchase and of a settlement has "From an account in another currency" beside "No account", with the lines under it of `ui.md` (everyday spending, "Only you see this."); it can be set and taken off in the edit of a record without an own transaction, also one made by the joint payer.
2. The page of the record shows the choice to this user only. A marked record is not offered for an own transaction.
3. `👤 user` Tag the release and approve the signing.
4. `👤 user` Before the deploy: run the backup job by hand and see the new dump (S-32).
5. `👤 user` Deploy the server by the digest of this release.
6. `👤 user` See that the job is green and that `last_good` in the description of the container is the digest of this release, not of v1.0.0.
7. `👤 user` Update every app of both users, also the iOS app where it is used (built by hand from the tag); reload the web version. Devices that are not updated first send their records, then their sessions are ended in the list of devices (ending wipes the device).
8. `👤 user` Check on the phone: install over the previous version, data stays; the ledgers that exist keep their currency and balance.
9. `👤 user` Only now invite and accept the first ledger in a second currency. From here on no rollback to v1.0.0. A rollback before this step follows `deploy.md` §6.

**Tests that must go green:**
- Unit (widget): the choice, its lines, the edit, a marked record not offered, one currency shows nothing new — AC-205
- Manual: steps 4–9 — homelab and real devices

**Verify:** `(cd app && flutter test --exclude-tags harness,golden test)`; `tool/check_l10n.sh`; `(cd app && ../tool/with_server.sh flutter test integration_test/desktop/ledger_test.dart -d macos)` → green; steps 3–9 recorded.

**Not in this phase:** conversion between currencies; an oldest allowed version in `vektor-deploy`.

## Phase 85 — README and licence

**Goal:** somebody who opens the repository understands in a minute what Vektor is, installs it on their own server with commands that can be copied, and finds where each thing is. The code has a licence.
**Covers:** no scenario; documents only.
**Depends on:** — (the text can be written at any time). Step 7, the screenshots, comes after 77.

**Files / modules:**
- `LICENSE` — the unchanged text of the GNU AGPL v3
- `README.md` — written anew
- `docs/design.md` — takes the class diagrams with their explanations from README §2.2
- `docs/diagrams/README.md` — how to regenerate a diagram, and "Known diagram issues"
- `docs/ui/readme/` — the screenshots

**Steps:**
1. `LICENSE`: AGPL-3.0-only, the copyright is that of Gosyav. The licences of the fonts and of PDFium in `app/assets/licenses/` stay as they are.
2. `README.md` in English, for a stranger who wants to run Vektor: the logo and one sentence; what it does and what it does not do; install the app (Android, macOS, Linux, web; the fingerprint of the APK certificate and how to check it); run your own server; how it works (the Logical diagram and one paragraph); map of the folders; "What are you looking for → where it is"; development (run, tests, checks, how a release is made); security in short, with a link to `design.md` §12; licence. No "planning" and no "planned": only what is true for the latest release.
3. "Run your own server" names PostgreSQL, the variables of `server/.env.example`, the image by digest, a TLS proxy and the creation of the first user. It must work without the homelab of the author, also without Infisical: the usual entrypoint asks Infisical for the secrets and does not start without it, so the README starts the image with `--entrypoint /app/bin/server`, `--init` and a restart policy, gives `DATABASE_URL` in the environment and creates users with `/app/bin/admin` in the container instead of `vektor-admin`. Tried with the image of v1.0.0 and PostgreSQL 17: health, a created user and the web page.
4. "What are you looking for" has at least: how a function has to work (`spec.md`), why it is made so (`design.md` §11), a calculation (`server/lib/src/engine/`), a screen (`app/lib/src/ui/`, `ui.md`), a bank template, deploy and rollback (`deploy.md`), what is done and what is next (`docs/plan/STATE.md`).
5. What leaves the README is moved, not deleted. Links to its old sections are corrected (`deploy.md` needs the fingerprint to stay in the README).
6. Nothing about the author's own money, banks, addresses or hosts.
7. Screenshots of the real app with invented numbers: the feed, the plan, the savings; light, in English, after the new spacing and palettes.

**Tests that must go green:**
- By hand: on a clean machine or in empty containers the commands of "Run your own server", copied one by one, lead to `/health` = 200 and a sign-in with the created user
- Every relative link and anchor of `README.md`, `docs/design.md` and `docs/diagrams/README.md` leads to something that exists

**Verify:** the commands above; CI `static` → green; GitHub shows the licence "AGPL-3.0".
**`👤 user`:** the description and the topics of the repository on GitHub, when the text is accepted.

**Not in this phase:** a README in Russian, a guide for contributors.

## Phase 86 — The screens of a correction agree with the server

**Goal:** what the app says before a transaction is corrected, deleted or its assignment is cancelled is proved to be what the server counts; the documents say where the app may count by itself.
**Covers:** S-26f (the app side); D-2.
**Depends on:** —

**Files / modules:**
- `docs/design.md` — principle 1, D-2 (the exception), §4.6 (`correctionEffect`, `BalanceEffect`), §13
- `app/test/integration/correction_effect_test.dart`
- `app/lib/src/ui/history/correction_effect.dart` and its tests `correction_test.dart`, `correction_safety_test.dart` — what the test finds (step 3)

**Steps:**
1. D-2 allows a count on the client only for what a change will do, before it is sent, and only with a test against the real server. `PlanTotal`, which is neither, goes away in phase 73.
2. The test opens the real screens on random transactions, reads "was → becomes", sends the command and compares both ways: what is shown is right, and what changes is shown. The expected refusal is checked too.
3. A difference that it finds is corrected in the app when the server is right by the spec, else it is a question for the user.

**Tests that must go green:**
- Integration (capture harness): `S-26f` — `app/test/integration/correction_effect_test.dart`

**Verify:** `(cd app && ../tool/with_server.sh flutter test --tags harness test/integration/correction_effect_test.dart)`; a broken line in `correction_effect.dart` and in `balance_effect.dart` makes it red.

**Not in this phase:** another day or account, debts, ledgers, exchanges, payouts and holds in this test.

## Traceability

One row per scenario and branch of `docs/scenarios.json`; each AC of spec §8 appears once, in the row that owns it (design §13). The test name starts with the row ID. Paths: `e2e/` = `server/test/e2e/`, `int/` = `server/test/integration/`, `sec/` = `server/test/security/`, `eng/` = `server/test/engine/`, `desk/` = `app/integration_test/desktop/`, `droid/` = `app/integration_test/android/`, `harness/` = `app/test/integration/`, `app/` = `app/test/`, `core/` = `packages/vektor_core/test/`, `android/` = `app/android/app/src/androidTest/`. AC-204, AC-205, AC-206, AC-210 and AC-211 have several separate cases and stand in two rows, which may have different levels (design §13). `S-8` changes in phase 73, `S-23` in phases 81 and 83, `S-23b` in phase 81. The S-26f table test goes green in phase 58 for the kinds that exist then; phase 62, phase 64 and phase 66 add the debt, exchange, shared and settlement rows, so S-26f is complete only after phase 66. Two more tests grow after their phase: `S-8` (phase 28) gets the deduction groups in phase 30, phase 32 and phase 35; `S-3` (phase 17) gets the modules in phase 62, phase 64, phase 65 and phase 69.

| S-n | AC | Phase | Level | Test |
|---|---|---|---|---|
| S-1 | AC-16 | 52 | e2e | droid/capture |
| S-1a | — | 20 | unit | core/ |
| S-1b | — | 20 | unit | core/ |
| S-1c | AC-32, AC-163 | 44 | integration | int/ |
| S-1d | AC-33 | 52 | e2e | droid/capture |
| S-1e | AC-34, AC-148 | 49 | integration | harness/ |
| S-1f | AC-72, AC-73 | 16 | unit | eng/ |
| S-1g | AC-174 | 52 | e2e | droid/capture |
| S-1h | AC-175 | 49 | integration | harness/ |
| S-1i | AC-63 | 49 | security | harness/ |
| S-1j | AC-177 | 49 | unit | app/ |
| S-1k | AC-190 | 52 | e2e | droid/capture |
| S-1l | AC-178 | 54 | integration | int/ |
| S-1m | AC-127 | 54 | integration | int/ |
| S-1n | — | 71 | manual | M-1.2 |
| S-1o | — | 71 | manual | M-2.3 |
| S-2 | — | 14 | e2e | desk/sign_in |
| S-2a | AC-1 | 9 | integration | int/ |
| S-2b | AC-70 | 14 | e2e | desk/sign_in |
| S-2c | — | 9 | integration | int/ |
| S-2d | AC-155 | 61 | integration | int/ |
| S-2e | AC-149 | 8 | integration | int/ |
| S-2f | AC-152 | 9 | integration | int/ |
| S-2g | AC-3 | 10 | integration | int/ |
| S-2h | AC-151 | 8 | integration | int/ |
| S-2i | AC-166 | 9 | integration | int/ |
| S-2n | AC-187 | 61 | integration | int/ |
| S-2j | AC-144 | 21 | e2e | desk/offline |
| S-2k | AC-150 | 49 | e2e | desk/offline |
| S-2m | — | 52 | e2e | droid/capture |
| S-2l | AC-2 | 11 | security | sec/ |
| S-3 | — | 17 | e2e | desk/setup |
| S-3a | AC-5 | 15 | integration | int/ |
| S-3b | AC-4 | 19 | unit | app/, eng/ |
| S-3c | AC-71 | 15 | integration | int/ |
| S-3d | AC-51 | 15 | integration | int/ |
| S-3e | AC-87 | 39 | integration | int/ |
| S-3f | AC-176 | 13 | static | gen-l10n check |
| S-4 | AC-6 | 28 | e2e | desk/forecast |
| S-4a | AC-76 | 39 | integration | int/ |
| S-4b | AC-7 | 27 | unit | eng/ |
| S-4c | AC-156 | 28 | integration | int/ |
| S-4d | AC-52 | 38 | integration | int/ |
| S-4e | AC-168 | 16 | unit | eng/ |
| S-4f | AC-160 | 7 | unit | core/ |
| S-4g | AC-53 | 27 | unit | eng/ |
| S-4h | — | 7 | unit | core/ |
| S-4i | AC-202 | 72 | unit | app/ |
| S-5 | — | 30 | e2e | desk/payments |
| S-5a | AC-79, AC-164 | 29 | unit | eng/ |
| S-5b | AC-78 | 16 | unit | eng/ |
| S-5c | AC-54, AC-140, AC-192 | 30 | unit | eng/ |
| S-5d | AC-141 | 39 | integration | int/ |
| S-5e | AC-197 | 39 | integration | int/ |
| S-6 | AC-90 | 32 | e2e | desk/plan |
| S-6a | AC-10 | 31 | unit | eng/ |
| S-6b | AC-11 | 31 | unit | eng/ |
| S-6c | AC-12 | 31 | unit | eng/ |
| S-6d | AC-60 | 38 | integration | int/ |
| S-6e | AC-61 | 31 | unit | eng/ |
| S-6f | AC-115 | 58 | integration | int/ |
| S-6g | AC-188 | 31 | unit | eng/ |
| S-7 | AC-81 | 35 | e2e | desk/savings |
| S-7a | AC-114 | 34 | integration | int/ |
| S-7b | AC-84, AC-146, AC-130 | 33 | unit | eng/ |
| S-7c | AC-27 | 33 | unit | eng/ |
| S-7d | AC-85 | 38 | integration | int/ |
| S-7e | AC-30 | 33 | unit | eng/ |
| S-7f | AC-89 | 33 | unit | eng/ |
| S-7g | AC-82, AC-113, AC-126 | 34 | integration | int/ |
| S-7h | AC-134 | 34 | integration | int/ |
| S-7i | AC-62 | 33 | unit | eng/ |
| S-7j | — | 34 | integration | int/ |
| S-8 | AC-8 | 28 | e2e | desk/forecast |
| S-8a | AC-77, AC-9 | 27 | unit | eng/ |
| S-8b | AC-128 | 27 | unit | eng/ |
| S-8c | AC-186 | 27 | unit | eng/ |
| S-8d | — | 71 | manual | M-2.1 |
| S-8e | AC-203 | 73 | unit | app/ |
| S-9 | AC-13 | 42 | e2e | desk/can_spend |
| S-9a | AC-15 | 16 | unit | eng/ |
| S-9b | AC-14 | 16 | unit | eng/ |
| S-9c | AC-55, AC-137 | 40 | unit | eng/ |
| S-9d | AC-131 | 31 | unit | eng/ |
| S-9e | AC-56 | 62 | unit | eng/ |
| S-9f | AC-57, AC-124, AC-125, AC-74 | 16 | unit | eng/ |
| S-9g | — | 16 | unit | eng/ |
| S-10 | — | 41 | e2e | desk/payout |
| S-10a | AC-92 | 41 | e2e | desk/payout |
| S-10b | AC-17 | 38 | integration | int/ |
| S-10c | AC-18, AC-19, AC-83 | 38 | integration | int/ |
| S-10d | AC-20 | 39 | integration | int/ |
| S-10e | AC-58 | 39 | integration | int/ |
| S-10f | AC-91, AC-116, AC-129 | 40 | integration | int/ |
| S-10g | AC-117, AC-93 | 40 | integration | int/ |
| S-10h | AC-122 | 38 | integration | int/ |
| S-10i | AC-21, AC-59 | 38 | integration | int/ |
| S-10j | AC-22 | 38 | integration | int/ |
| S-11 | AC-23 | 32 | e2e | desk/plan |
| S-11a | AC-95 | 26 | integration | int/ |
| S-11b | AC-96 | 38 | integration | int/ |
| S-11c | AC-24 | 26 | unit | eng/ |
| S-11d | AC-25, AC-26 | 39 | integration | int/ |
| S-11e | AC-94 | 26 | integration | int/ |
| S-11f | — | 26 | integration | int/ |
| S-12 | — | 37 | e2e | desk/cushion |
| S-12a | AC-28 | 37 | integration | int/ |
| S-12b | AC-86 | 37 | integration | int/ |
| S-12c | AC-29 | 37 | integration | int/ |
| S-12d | AC-88 | 37 | integration | int/ |
| S-13 | AC-31 | 51 | e2e | droid/connect |
| S-13a | — | 71 | manual | M-1.1 |
| S-13b | AC-184 | 44 | integration | int/ |
| S-14 | AC-35 | 53 | e2e | droid/silence |
| S-14a | — | 53 | unit | app/android test |
| S-14b | — | 44 | integration | int/ |
| S-14c | AC-172 | 51 | unit | app/ |
| S-14d | AC-185 | 53 | unit | eng/ |
| S-15 | — | 43 | e2e | desk/review |
| S-15a | — | 23 | unit | app/ |
| S-15b | — | 23 | integration | int/ |
| S-15c | AC-121 | 43 | integration | int/ |
| S-15d | AC-118 | 44 | integration | int/ |
| S-15e | AC-189 | 23 | integration | int/ |
| S-15f | AC-191 | 43 | unit | eng/ |
| S-16 | AC-49 | 20 | e2e | desk/quick_entry |
| S-16a | AC-80 | 18 | integration | int/ |
| S-16b | AC-97 | 39 | integration | int/ |
| S-16c | — | 18 | integration | int/ |
| S-16d | AC-138 | 18 | integration | int/ |
| S-16e | AC-194 | 45 | integration | int/ |
| S-16f | — | 54 | security | sec/ |
| S-16h | — | 54 | integration | int/ |
| S-16g | — | 34 | security | sec/ |
| S-17 | AC-99 | 57 | e2e | desk/import |
| S-17a | AC-36 | 56 | unit | app/ |
| S-17b | AC-37 | 56 | unit | app/ |
| S-17c | AC-98 | 56 | unit | app/ |
| S-17d | AC-154, AC-169 | 56 | unit | app/ |
| S-17e | — | 56 | unit | app/ |
| S-17f | AC-38, AC-158 | 54 | integration | int/ |
| S-17g | AC-64 | 56 | security | harness/ |
| S-17h | AC-139 | 54 | integration | int/ |
| S-17i | AC-142 | 54 | integration | int/ |
| S-17j | — | 56 | unit | app/ (chrome) |
| S-17k | — | 56 | unit | app/ |
| S-17l | — | 56 | unit | app/ |
| S-17m | — | 71 | manual | M-2.2 |
| S-18 | AC-39 | 47 | e2e | desk/templates |
| S-18a | — | 46 | unit | core/ |
| S-18b | — | 46 | unit | core/ |
| S-18c | AC-100 | 49 | integration | harness/ |
| S-18d | AC-101, AC-157 | 49 | integration | harness/ |
| S-18e | — | 49 | unit | app/ |
| S-18f | — | 46 | unit | app/ |
| S-19 | — | 57 | e2e | desk/import |
| S-19a | AC-40 | 54 | integration | int/ |
| S-19b | AC-75 | 45 | unit | eng/ |
| S-19c | AC-103, AC-123 | 29 | unit | eng/ |
| S-19d | AC-102, AC-165 | 45 | integration | int/ |
| S-19e | AC-170 | 54 | integration | int/ |
| S-19f | — | 54 | integration | int/ |
| S-20 | AC-45 | 69 | e2e | desk/scenarios |
| S-20a | AC-108 | 68 | integration | int/ |
| S-20b | — | 69 | unit | app/ |
| S-21 | — | 62 | e2e | desk/debts |
| S-21a | AC-43 | 62 | integration | int/ |
| S-21b | AC-105 | 62 | integration | int/ |
| S-21c | AC-106 | 62 | integration | int/ |
| S-21d | AC-132 | 62 | integration | int/ |
| S-21e | AC-173 | 67 | unit | app/ |
| S-22 | — | 64 | e2e | desk/exchange |
| S-22a | AC-44 | 64 | integration | int/ |
| S-22b | AC-107 | 64 | integration | int/ |
| S-22c | AC-136 | 64 | integration | int/ |
| S-22d | AC-193 | 64 | integration | int/ |
| S-23 | — | 65 | e2e | desk/pairs |
| S-23a | AC-119 | 65 | integration | int/ |
| S-23b | AC-104 | 65 | integration | int/ |
| S-23c | AC-42 | 66 | integration | int/ |
| S-23d | AC-65 | 66 | security | sec/ |
| S-23e | — | 65 | integration | int/ |
| S-23f | AC-201 | 65 | integration | int/ |
| S-23g | AC-204 | 81 | integration | int/ |
| S-23h | AC-204 | 81 | integration | int/ |
| S-23i | — | 81 | integration | int/ |
| S-24 | AC-41 | 67 | e2e | desk/ledger |
| S-24a | AC-66 | 66 | integration | int/ |
| S-24b | AC-159 | 66 | unit | core/ |
| S-24c | — | 66 | integration | int/ |
| S-24d | — | 66 | integration | int/ |
| S-24e | AC-198 | 66 | integration | int/ |
| S-24f | AC-205 | 81 | integration | int/ |
| S-24g | AC-205 | 82 | integration | int/ |
| S-25 | AC-46 | 63 | e2e | desk/modules |
| S-25a | AC-109 | 66 | integration | int/ |
| S-25b | AC-133 | 64 | integration | int/ |
| S-25c | AC-206 | 81 | integration | int/ |
| S-25d | AC-206 | 81 | integration | int/ |
| S-26 | AC-47 | 60 | e2e | desk/archive |
| S-26a | AC-110 | 60 | integration | int/ |
| S-26b | AC-161 | 60 | integration | int/ |
| S-26c | AC-162 | 60 | integration | harness/ |
| S-26d | AC-111, AC-153 | 60 | integration | int/ |
| S-26e | AC-147 | 60 | integration | int/ |
| S-26f | AC-112, AC-180, AC-181, AC-182, AC-183, AC-196 | 58 | integration | int/ |
| S-26g | — | 60 | integration | int/ |
| S-27 | — | 61 | e2e | desk/data |
| S-27a | AC-67, AC-171 | 61 | integration | int/ |
| S-27b | AC-120 | 61 | integration | int/ |
| S-27c | AC-68 | 66 | integration | int/ |
| S-27d | AC-199 | 61 | unit | app/ |
| S-28 | AC-48 | 21 | e2e | e2e/ |
| S-28a | AC-135, AC-167 | 21 | integration | int/ |
| S-28b | AC-143 | 21 | e2e | desk/offline |
| S-28c | AC-69 | 57 | e2e | e2e/ |
| S-28h | AC-195 | 57 | unit | app/ |
| S-28d | — | 21 | e2e | e2e/ |
| S-28e | — | 21 | e2e | e2e/ |
| S-28f | — | 10 | integration | int/ |
| S-28g | — | 12 | integration | e2e/sync |
| S-29 | AC-50, AC-145 | 8 | e2e | e2e/admin |
| S-29a | — | 8 | e2e | e2e/admin |
| S-29b | — | 8 | e2e | e2e/admin |
| S-29c | — | 8 | integration | int/ |
| S-29d | — | 2 | e2e | e2e/startup |
| S-29e | AC-179 | 8 | security | sec/ |
| S-30 | — | 24 | ops | deploy §10 |
| S-30a | AC-212 | 80 | ops | deploy §10 |
| S-31 | — | 6 | ops | deploy §10 |
| S-31a | — | 6 | ops | deploy §10 |
| S-31b | — | 6 | ops | deploy §10 |
| S-31c | — | 6 | ops | deploy §10 |
| S-31d | — | 6 | ops | deploy §10 |
| S-32 | — | 25 | ops | deploy §10 |
| S-32a | — | 61 | ops | deploy §10 |
| S-32b | — | 25 | ops | deploy §10 |
| S-32c | — | 25 | ops | deploy §10 |
| S-33 | — | 6 | ops | deploy §10 |
| S-34 | AC-210 | 78 | e2e | android/ |
| S-34a | AC-208 | 75 | unit | app/ |
| S-34b | AC-209 | 75 | unit | app/ |
| S-34c | AC-211 | 78 | e2e | android/ |
| S-34d | AC-210 | 79 | unit | app/ |
| S-34e | AC-211 | 80 | manual | M-1.3 |
| S-34f | AC-207 | 77 | unit | app/ |


