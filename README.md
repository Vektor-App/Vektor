# Vektor

A self-hosted personal finance planner for people with irregular income. Money arrives as payouts on a schedule, but the amounts vary. Vektor shows what each of the next 12 payouts will look like, how much can be spent until the next payout, and when savings goals will be reached. The plan changes only through explicit, dated revisions, and everyday spending does not have to be recorded: the app treats the bank balance as the truth.

**Stack:** Flutter (Android, iOS, macOS, Linux, web) · Dart server · PostgreSQL · **Status:** planning

## Contents
1. Overview · 2. Architecture · 3. Key decisions · 4. Security · 5. Running locally · 6. Deployment · 7. Project structure · 8. Documents

## 1. Overview

One server hosts several independent users. The administrator creates them with console commands; the app has no sign-up and no admin role. Each user's data lives on the server, which does all the calculations. Clients keep a local copy so data can be viewed offline, plus a queue of records made offline.

Main scenarios (full list in `docs/spec.md`):
- **Feed** (UC-7, UC-8): the current period with "can spend" until the payout and per day, broken down into its terms; below it, 12 future payouts with usual and cautious forecasts, the shortfalls, and goal dates.
- **Automatic entry** (UC-12, Android): bank notifications are read and parsed on the phone. Small transactions are recorded as everyday spending, large ones go to the review queue. The original notification text never leaves the phone.
- **Statement import** (UC-16): CSV and PDF files, including password-protected PDFs and signed `.p7s` containers, are parsed on the device. Only the recognized lines go to the server.
- **Payday** (UC-9): confirm the payout, close the previous period, allocate the money in priority order.
- **Plan versions** (UC-10): every change has an effective date, a reason and a "was → became" record. One-off deviations do not change the plan.
- **Savings** (UC-5, UC-6, UC-11): savings pots ("by a date" or "as early as possible"), an emergency cushion and a contingency reserve. A contribution counts only when a real transfer is seen.
- **Optional modules** (UC-19–UC-24): debts, a second currency, shared expenses with another user on the same server, and what-if scenarios.
- **Offline and multiple devices** (UC-26): viewing, automatic entry and manual entry work without a connection. Records are sent exactly once when the connection returns.

What Vektor does not do: connect to bank APIs or Open Banking, read notifications on iOS, read SMS, categorize spending automatically, or produce probabilistic forecasts (spec §9).

## 2. Architecture

### 2.1 Logical

![Logical](docs/diagrams/Logical.png)

Colours mark the tier in every diagram: **blue** is the client (Flutter app), **green** is the server, **teal** is the shared packages (only on the class diagrams; on Logical, SyncEngine from `vektor_sync` is drawn in the client tier where it runs), and **grey** is external. The Logical diagram has two frames. The red dashed frame on the left is the **user's device**, which the server does not trust. Its top layer, Sources, holds what we do not control (trust boundary TB3): the **Banking app**, which posts notifications, the **Statement file**, which the user picks, and the **Android system** (notification-access settings, the system tray and the icon of the app in the launcher). Below it is the **client**, the Flutter app. Presentation holds **Screens** and the Android-only **NotificationBridge** (a Kotlin listener with a durable inbox). Client services holds **NotificationIngest**, **StatementImport** and **SyncEngine**. Local data holds **LocalStore** (drift/SQLite: replica, cached feed, outbox, original notification texts). The green frame on the right is the **server** (a Dart process plus PostgreSQL, trusted): API/console (**HttpApi**, **AdminCli**), Core (**AuthService** for sign-in and sessions, **CommandService**, which executes every write, and **FeedBuilder**, the calculation engine) and Data (**Postgres**). Solid arrows are calls, dashed arrows are events, double-headed arrows are request ⇄ response. Every arrow is walked by at least one scenario in `docs/scenarios.json`. The circled numbers trace scenario S-1, one notification from start to finish: the banking app posts it (①), the bridge hands it to NotificationIngest (②), which saves the original text (③) and records the command through SyncEngine (④); SyncEngine writes the outbox entry and the screens show a provisional feed (⑤), then sends the command over HTTPS (⑥). HttpApi checks the session with AuthService (⑦) and passes the command on (⑧); CommandService ingests it under the user's lock and writes the change log (⑨) and wakes the waiting long-poll (⑩). HttpApi reads the change log page (⑪) and asks FeedBuilder for the feed (⑫), which loads the user's state (⑬); SyncEngine applies the batch and LocalStore streams update the screens (⑭). The unnumbered arrows serve the other scenarios: Screens send commands, sign-in and export through SyncEngine, start an import in StatementImport and get its preview back, wipe LocalStore on sign-out, ask NotificationIngest for access state, sources and re-runs, and on Android change the icon of the app with the palette; NotificationIngest drives the bridge over a MethodChannel, and the bridge opens the access settings and posts the silence notification; StatementImport reads templates from LocalStore and sends the preview and `ImportStatement` through SyncEngine; AdminCli manages users through AuthService, which keeps users, sessions and the auth log in Postgres; CommandService asks FeedBuilder for F₁ when a payout opens a period.

**Source:** `docs/diagrams/src/Logical.json` → `docs/diagrams/Logical.drawio`

### 2.2 Classes

There are three class diagrams, one per subsystem. Each band is a folder, labelled as in `docs/design.md` §10. Solid arrows with open heads are associations (labelled with multiplicity), a filled diamond is composition, dashed open arrows are dependencies (labelled with a verb), and dashed triangle arrows mean "implements". Interfaces are in italics. Stereotypes in «» name the pattern; «sealed» marks a sealed class family and «test double» marks test doubles, which appear only here.

![ClassesCore](docs/diagrams/ClassesCore.png)

**Shared packages** (teal). The first two bands are `packages/vektor_core`. The first holds **Money** (integer minor units), the «sealed» **Command** family, **CommandCodec**, which builds and validates every Command, **FeedView**, which is composed of **CanSpendView**, and **ProvisionalFeed**, which adjusts a cached FeedView for unsent offline records. The second holds the «sealed» **Template** family, with **TemplateValidator** and **TemplateExport**, the «sealed» **PlanItemData** family, **ImportLine** (the only statement data that leaves the device) and **SyncBatch**, which carries an optional FeedView. The third band is `packages/vektor_sync`. **SyncEngine** holds one **ApiClient** (the adapter to the HTTP API) and one **ReplicaStore** (the interface to the local copy), and sends Commands. **MemoryReplicaStore** is the test double of ReplicaStore. Money, PlanItemData and ImportLine are value types used everywhere, so they have no arrows. Small value types (Currency, LocalDate, SnapshotMoment, Clock, DeviceId, Assignment, DomainError) are listed in `docs/design.md` §4.1 and are not drawn.

**Source:** `docs/diagrams/src/ClassesCore.json` → `docs/diagrams/ClassesCore.drawio`

![ClassesServer](docs/diagrams/ClassesServer.png)

**Server** (green).
- **`http, auth, admin` band:** **AdminCli** calls **AuthService**'s user commands. **HttpApi** authenticates through AuthService, which uses **PasswordHasher**. HttpApi executes commands through CommandService, builds the feed through FeedBuilder, waits on RevNotifier, reads ChangeLog and exports through Exporter.
- **`commands` band:** **CommandService** («Invoker») holds the «Registry» of **CommandHandler** implementations, records changes in ChangeLog and bumps RevNotifier. Handlers record transactions through **Ingestor** and assign through **AssignmentService**; the Payout handler loads state through StateLoader, fixes contributions with ContributionPolicy and builds F₁ with FeedBuilder.
- **`ledger` band:** Ingestor pairs transfers (**TransferMatcher**), applies rules (**TransferRules**), finds duplicates (**DuplicateMatcher**) and reconciles snapshots (**DiscrepancyResolver**).
- **`engine` band:** **FeedBuilder** loads state through **StateLoader** and holds **CanSpendCalculator** (which holds **BalanceCalculator**) and **Forecaster** (which holds **PeriodCalendar** and **ContributionPolicy**).
- **`store, export` band:** **ScopedDb** is the only way to query Postgres, and StateLoader queries through it. **ReplicaCodec** whitelists what may leave the server; Exporter encodes through it. **ChangeLog** and the «Observer» **RevNotifier** live here too.

Not drawn, listed in `docs/design.md` §4.5: PlanResolver, EverydaySpending, SavingsLedger, Hints, HandlerRegistry, TempPasswordGate, PasswordPolicy, AuthLog.

**Source:** `docs/diagrams/src/ClassesServer.json` → `docs/diagrams/ClassesServer.drawio`

![ClassesClient](docs/diagrams/ClassesClient.png)

**Client** (blue).
- **`ui, local` band:** **AppScope** (an InheritedWidget) holds **LocalDb**, which implements **ReplicaStore** from vektor_sync (the method list is shortened, "…"). **SessionPrefs** keeps the token, server address, login and device id in OS secure storage. **SignOut** wipes LocalDb and clears the token. **SyncEngine (vektor_sync)** is a reference to the class on ClassesCore.
- **`capture` band:** **NotificationIngest** drains the **NotificationChannel** adapter (test double **FakeNotificationChannel**), saves originals in LocalDb and records commands through SyncEngine.
- **`parse` band:** NotificationIngest parses with **NotificationParser** and runs the parser through **ParseRunner**, which is implemented by **IsolateParseRunner** (native) and **WorkerParseRunner** (web). **TemplateDraft** drafts a notification template from a sample text. **TemplateMatcher** and **StatementParser** are used by StatementImport.
- **`import` band:** **StatementImport** picks the file through the **FileAccess** adapter (test double **FakeFileAccess**; the export is saved through it too), holds a **ContainerUnpacker**, picks a template with TemplateMatcher and parses with StatementParser (both in the parse band), previews through **ApiClient (vektor_sync)** and submits `ImportStatement` through SyncEngine (both references to ClassesCore). ContainerUnpacker reads PDFs through the **PdfReader** adapter, implemented by **PdfiumReader** and the test double **FakePdfReader**.
- **`android` band (Kotlin):** **VektorListenerService** writes to **RawInbox**. NotificationChannel reads RawInbox through a MethodChannel, and **SilenceWorker** reads the last caught times from it.

**Source:** `docs/diagrams/src/ClassesClient.json` → `docs/diagrams/ClassesClient.drawio`

### 2.3 Physical

![Physical diagram](docs/diagrams/Physical.png)

Two frames: the internet (red, dashed) and the homelab, where each layer is one VLAN. Green is our code, the other boxes are services we run or use; every arrow has its protocol and port, and "in-process" means a command run on the node itself.
- **A request:** **Vektor clients** → **Cloudflare** → **nginx** → **Vektor server** → **PostgreSQL 17**. The server takes its secrets from **Infisical** through nginx when it starts.
- **A release:** the **Maintainer** pushes a tag, **GitHub Actions** tests, builds and signs, and publishes to **GHCR and Releases**, where clients download the apps.
- **A deploy:** the Maintainer starts a job in the private **GitLab** project. The **GitLab runner** takes the image by digest and tells the **Proxmox node** to recreate the container, then checks health by the public address.
- **Operations:** the **Backup job** dumps the database to the **Backup disk** every night and reports to **Uptime Kuma**, which also watches the public health address; it sends no notifications. The Maintainer manages users and restores from the node's console.

**Source:** `docs/diagrams/src/Physical.json` → `docs/diagrams/Physical.drawio`

## 3. Key decisions

| Decision | Why | Proof | Details |
|---|---|---|---|
| The server computes every number; clients show its feed plus a provisional delta for unsent records | One source of truth; offline still works | S-1a, S-28c | [D-2](docs/design.md#d-2-clients-never-compute-the-plan-offline-they-show-a-provisional-delta) |
| Sync uses a per-user change log and a 25 s long-poll | ≤ 1 min propagation, gap-free catch-up, works on the web | S-28 | [D-3](docs/design.md#d-3-sync--per-user-change-log--long-poll) |
| All writes are idempotent commands through one endpoint | Exactly-once offline records; one place for checks | S-28, S-10b, S-2l | [D-4](docs/design.md#d-4-all-writes-are-idempotent-commands-through-post-v1commands) |
| Each user's commands are serialized with a Postgres advisory lock | No races between devices, no retry logic | S-10b | [D-5](docs/design.md#d-5-per-user-advisory-lock-instead-of-row-versions) |
| Facts are stored, balances and savings computed, "was → became" values frozen | Edits change everything "by the difference" automatically | S-26f, S-6f, S-15c | [D-7](docs/design.md#d-7-facts-stored-derived-values-computed-event-values-frozen) |
| Android capture: Kotlin listener → durable inbox → Dart parser | No lost notifications, one parser | S-1, S-1d, M-1 | [D-9](docs/design.md#d-9-android-capture--kotlin-listener--durable-inbox--dart-capture-isolate) |
| UI state from drift streams via `AppScope`; no `flutter_hooks`, no side effects in `initState` | The local replica is already the state; every side effect starts from `main()` or a user event | static check `tool/code_rules.dart` | [D-16](docs/design.md#d-16-ui-state-without-a-framework-no-hooks-no-side-effects-in-lifecycle-methods) |
| Every server query goes through `ScopedDb` carrying the session's user | Read-path isolation that a test can check | S-2l | [D-17](docs/design.md#d-17-read-path-isolation-through-scopeddb) |
| TLS with a public CA; clients trust only the system store | Works on phones and browsers without custom trust | `test_client_rejects_http_url` (security) | [D-18](docs/design.md#d-18-tls-with-a-public-ca-the-client-trusts-only-the-system-store) |

All decisions: `docs/design.md` §11.

## 4. Security

The server trusts no client. Every command is decoded and validated in one place (`CommandCodec`). It runs under the user taken from an opaque session token, and every query goes through `ScopedDb`, scoped to that user. Pair ledgers are visible only to the two members. Original notification texts, template samples, statement files and PDF passwords stay on the device. The token lives in OS secure storage, and signing out wipes the device's copy. Passwords are hashed with argon2id and must have at least 10 characters. Sign-in locks for 15 minutes after 5 failures, and temporary passwords expire after 72 hours. The console manages users only and never prints financial data. The only server secret is `DATABASE_URL`. Threat model and tests: [`docs/design.md` §12](docs/design.md#12-security).

## 5. Running locally

*Planned; will be updated with real commands during implementation.*

Requirements: Flutter SDK (stable) with the Dart SDK it bundles, PostgreSQL 16+, and the Android SDK for the Android build.

Server environment (`server/.env.example`): `DATABASE_URL`, `VEKTOR_HTTP_PORT`, `VEKTOR_LOG_LEVEL`, `VEKTOR_TRUSTED_PROXY` (address of the reverse proxy whose `X-Forwarded-For` is trusted for the auth log), and `TEST_DATABASE_URL` for integration tests (the database name must end with `_test`).

```
dart pub get                              # workspace root
dart run server/bin/server.dart           # applies migrations, serves HTTP on VEKTOR_HTTP_PORT
dart run server/bin/admin.dart create-user <login>   # prints a temporary password once
cd app && flutter run                     # enter the server address at sign-in
dart test packages/vektor_core packages/vektor_sync server   # unit, integration (TEST_DATABASE_URL), security, e2e
cd app && flutter test                       # unit, widget, capture harness
tool/build_parse_worker.sh app/test/parse/parse_worker.js && cd app && flutter test --platform chrome test/parse test/import
cd app && flutter test integration_test      # e2e against a running server; Android path: patrol test
```
Tests are named after the scenarios (`S-n`) in `docs/scenarios.json`; where they run (lefthook, CI, emulator) is in `docs/design.md` §13.

## 6. Deployment

GitHub Actions tests every change; a `v*` tag builds the signed server image, the signed APK and the desktop builds (the iOS app is built by hand). The homelab deploys the image by digest with a manual job, checks `/health`, and returns to the previous image if the check fails. The server applies database migrations at start and serves the web build itself. The database is dumped every night and kept for 14 days. Details, restore steps and accepted risks: `docs/deploy.md`.

The SHA-256 fingerprint of the certificate that signs the APK:

    1e33dc9626cba8186e74e3c3af56b5684af4c7ff3622f64384d100bca9a19fea

Check it before the first installation: `apksigner verify --print-certs vektor-<version>.apk`.

## 7. Project structure

```
pubspec.yaml               Dart pub workspace
packages/vektor_core/      shared types: Money, Command, FeedView, templates, plan items, ProvisionalFeed
packages/vektor_sync/      ApiClient, ReplicaStore, SyncEngine (pure Dart)
server/bin/                server.dart (HTTP), admin.dart (console commands)
server/lib/src/http/       HttpApi and auth middleware
server/lib/src/auth/       AuthService, PasswordHasher
server/lib/src/commands/   CommandService and command handlers
server/lib/src/ledger/     Ingestor, transfer/duplicate/discrepancy matching, AssignmentService
server/lib/src/engine/     FeedBuilder and calculators (balances, can spend, forecast, contributions)
server/lib/src/store/      ScopedDb, ReplicaCodec, ChangeLog, RevNotifier, Migrator
server/lib/src/export/     Exporter
server/lib/src/admin/      AdminCli
server/migrations/         SQL migrations
app/lib/src/ui/            screens, AppScope
app/lib/src/local/         LocalDb (drift), SessionPrefs, SignOut
app/lib/src/capture/       NotificationChannel, NotificationIngest
app/lib/src/parse/         notification and statement parsers, TemplateMatcher, TemplateDraft, ParseRunner
app/web/parse_worker.dart  Web Worker for parsing on the web
app/lib/src/import/        ContainerUnpacker, PdfReader, StatementImport
app/android/…/kotlin/      VektorListenerService, RawInbox, SilenceWorker
```

## 8. Documents

- `docs/idea.md` — problem, analogs, what is in and out
- `docs/spec.md` — use cases, acceptance criteria, NFRs
- `docs/design.md` — architecture: the source of truth for code
- `docs/deploy.md` — deployment, CI and releases, backup and restore
- `docs/plan/` — planning state and implementation plan

Diagrams are edited only through their JSON specs in `docs/diagrams/src/`. To regenerate one:
```
python3 drawio_gen.py docs/diagrams/src/<Name>.json docs/diagrams/<Name>.drawio
python3 drawio_check.py docs/diagrams/<Name>.drawio
python3 scenarios.py check      # every scenario step walks an arrow
python3 scenarios.py flows      # regenerates design.md §6
drawio -x -f png -s 1 -b 20 -o docs/diagrams/<Name>.png docs/diagrams/<Name>.drawio   # Logical: -s 0.75
```
(`drawio_gen.py`, `drawio_check.py` and `scenarios.py` come from the planning toolkit.) `docs/scenarios.json` is the list of scenarios: the diagrams, design.md Flows and §13, and the test names all follow it.

**Known diagram issues** (left after the allowed layout rounds, 2026-12-08, review round 5):
- Logical: 27 arrows (every one walked by a scenario), 46 crossings; `drawio_check.py` reports 3 labels crossed by other lines (⑤ "outbox ⇄ replica…", "access, sources, re-run", "preview, ImportStatement"). The "picked by user" label sits mid-line near NotificationBridge; ⑥ crosses ⑭ and the sign-out wipe line. About 2.2:1. The generator lays frames only side by side, so the requested vertical stack (sources, client, server) became two frames: the device (sources on top of the client) and the server; the device frame keeps the generator's red dashed "untrusted" border (no blue frame kind exists).
- ClassesServer is dense (28 arrows, 71 crossings; the "bumps" and "reconciles" labels sit close together below the ledger band) and its top two bands keep empty right halves (the generator gives every band the width of the widest); ClassesClient has 26 arrows and 24 crossings; the arrow lists are what the flows walk, so they were not cut.
- ClassesCore: the "0..1" label sits on a line hop.
- The generator's legend lists line styles but not the tier colours; the colours are explained in §2.1.
- Colour is per band, so ReplicaStore, SyncEngine and ApiClient (from vektor_sync) appear in the client colour on ClassesClient; their labels say where they come from.
