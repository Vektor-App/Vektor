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

Colours mark the tier in every diagram: **blue** is the client (Flutter app), **green** is the server, **teal** is the shared packages (only on the class diagrams; on Logical, SyncEngine from `vektor_sync` is drawn in the client tier where it runs), and **grey** is external. The Logical diagram has three frames. The red dashed frame on the left holds **external** input that we do not control, in one Sources layer: the **Banking app**, which posts notifications, and the **Statement file**, which the user picks. The middle frame is the **client**: the Flutter app on the user's device, which the server does not trust. It has three layers. Presentation holds **Screens** and the Android-only **NotificationBridge** (a Kotlin listener with a durable inbox). Client services holds **StatementImport**, **NotificationIngest** and **SyncEngine**. Local data holds **LocalStore** (drift/SQLite: replica, cached feed, outbox, original notification texts). The green frame on the right is the **server** (a Dart process plus PostgreSQL, trusted). It has three layers: API/console (**AdminCli**, **HttpApi**), Core (**CommandService**, which executes every write, and **FeedBuilder**, the calculation engine) and Data (**Postgres**). Solid arrows are calls, dashed arrows are events, and double-headed arrows are request ⇄ response. The circled numbers trace one notification from start to finish. The banking app posts it (①). The bridge hands it to NotificationIngest (②), which saves the original text and an outbox record locally (③). SyncEngine reads the outbox (④) and sends the command over HTTPS (⑤). HttpApi passes it with the session's user (⑥). CommandService ingests it under the user's lock and writes the change log (⑦). The waiting long-poll asks FeedBuilder for the new feed (⑧), FeedBuilder loads the user's state (⑨), and the updated replica reaches the screens through LocalStore streams (⑩). The two unnumbered arrows show the user picking a statement file and AdminCli managing users and sessions through AuthService. The diagram has 12 arrows and shows only the key links; others (screens → SyncEngine, StatementImport → SyncEngine) are in the "Talks to" column of `docs/design.md` §3.

**Source:** `docs/diagrams/src/Logical.json` → `docs/diagrams/Logical.drawio`

### 2.2 Classes

There are three class diagrams, one per subsystem. Each band is a folder, labelled as in `docs/design.md` §10. Solid arrows with open heads are associations (labelled with multiplicity), a filled diamond is composition, dashed open arrows are dependencies (labelled with a verb), and dashed triangle arrows mean "implements". Interfaces are in italics. Stereotypes in «» name the pattern; «sealed» marks a sealed class family and «test double» marks test doubles, which appear only here.

![ClassesCore](docs/diagrams/ClassesCore.png)

**Shared packages** (teal). The first two bands are `packages/vektor_core`. The first holds **Money** (integer minor units), the «sealed» **Command** family, **CommandCodec**, which builds and validates every Command, **FeedView**, which is composed of **CanSpendView**, and **ProvisionalFeed**, which adjusts a cached FeedView for unsent offline records. The second holds the «sealed» **Template** family, with **TemplateValidator** and **TemplateExport**, the «sealed» **PlanItemData** family, **ImportLine** (the only statement data that leaves the device) and **SyncBatch**, which carries an optional FeedView. The third band is `packages/vektor_sync`. **SyncEngine** holds one **ApiClient** (the adapter to the HTTP API) and one **ReplicaStore** (the interface to the local copy), and sends Commands. **MemoryReplicaStore** is the test double of ReplicaStore. Money, PlanItemData and ImportLine are value types used everywhere, so they have no arrows. Small value types (Currency, LocalDate, SnapshotMoment, Clock, DeviceId, Assignment, DomainError) are listed in `docs/design.md` §4.1 and are not drawn.

**Source:** `docs/diagrams/src/ClassesCore.json` → `docs/diagrams/ClassesCore.drawio`

![ClassesServer](docs/diagrams/ClassesServer.png)

**Server** (green).
- **`http, auth, admin` band:** **AdminCli** calls **AuthService**'s user commands. **HttpApi** authenticates through AuthService, which uses **PasswordHasher**. HttpApi executes commands through CommandService, builds the feed through FeedBuilder, waits on RevNotifier and exports through Exporter.
- **`commands` band:** **CommandService** («Invoker») holds the «Registry» of **CommandHandler** implementations and records changes in ChangeLog. Handlers record transactions through **Ingestor** and assign through **AssignmentService**.
- **`ledger` band:** Ingestor pairs transfers (**TransferMatcher**), applies rules (**TransferRules**), finds duplicates (**DuplicateMatcher**) and reconciles snapshots (**DiscrepancyResolver**).
- **`engine` band:** **FeedBuilder** loads state through **StateLoader** and holds **CanSpendCalculator** (which holds **BalanceCalculator**) and **Forecaster** (which holds **PeriodCalendar** and **ContributionPolicy**).
- **`store, export` band:** **ScopedDb** is the only way to query Postgres, and StateLoader queries through it. **ReplicaCodec** whitelists what may leave the server; Exporter encodes through it. **ChangeLog** and the «Observer» **RevNotifier** live here too.

Not drawn, listed in `docs/design.md` §4.5: PlanResolver, EverydaySpending, SavingsLedger, Hints, HandlerRegistry, TempPasswordGate, PasswordPolicy, AuthLog.

**Source:** `docs/diagrams/src/ClassesServer.json` → `docs/diagrams/ClassesServer.drawio`

![ClassesClient](docs/diagrams/ClassesClient.png)

**Client** (blue).
- **`ui, local` band:** **AppScope** (an InheritedWidget) holds **LocalDb**, which implements **ReplicaStore** from vektor_sync (the method list is shortened, "…"). **SessionPrefs** keeps the token, server address, login and device id in OS secure storage. **SignOut** wipes LocalDb and clears the token.
- **`capture, parse` band:** **NotificationIngest** drains the **NotificationChannel** adapter (test double **FakeNotificationChannel**). It parses with **NotificationParser** and runs the parser through **ParseRunner**, which is implemented by **IsolateParseRunner** (native) and **WorkerParseRunner** (web). **TemplateDraft** drafts a notification template from a sample text. **TemplateMatcher** and **StatementParser** (used by StatementImport) live here too, in `parse/`.
- **`import` band:** **StatementImport** holds a **ContainerUnpacker**, picks a template with TemplateMatcher and parses with StatementParser (both in the band above). ContainerUnpacker reads PDFs through the **PdfReader** adapter, implemented by **PdfiumReader** and the test double **FakePdfReader**.
- **`android` band (Kotlin):** **VektorListenerService** writes to **RawInbox**. NotificationChannel reads RawInbox through a MethodChannel, and **SilenceWorker** reads the last caught times from it.

**Source:** `docs/diagrams/src/ClassesClient.json` → `docs/diagrams/ClassesClient.drawio`

### 2.3 Physical

*Planned for phase 3 (deploy).* `docs/diagrams/src/Physical.json` and `docs/deploy.md` will describe how the server and PostgreSQL run in the homelab, TLS termination, backups and CI.

## 3. Key decisions

| Decision | Why | Proof | Details |
|---|---|---|---|
| The server computes every number; clients show its feed plus a provisional delta for unsent records | One source of truth; offline still works | scenarios 1, 2 | [D-2](docs/design.md#d-2-clients-never-compute-the-plan-offline-they-show-a-provisional-delta) |
| Sync uses a per-user change log and a 25 s long-poll | ≤ 1 min propagation, gap-free catch-up, works on the web | scenario 19 | [D-3](docs/design.md#d-3-sync--per-user-change-log--long-poll) |
| All writes are idempotent commands through one endpoint | Exactly-once offline records; one place for checks | scenarios 19, 21, 22 | [D-4](docs/design.md#d-4-all-writes-are-idempotent-commands-through-post-v1commands) |
| Each user's commands are serialized with a Postgres advisory lock | No races between devices, no retry logic | scenario 21 | [D-5](docs/design.md#d-5-per-user-advisory-lock-instead-of-row-versions) |
| Facts are stored, balances and savings computed, "was → became" values frozen | Edits change everything "by the difference" automatically | scenarios 13, 14 | [D-7](docs/design.md#d-7-facts-stored-derived-values-computed-event-values-frozen) |
| Android capture: Kotlin listener → durable inbox → Dart parser | No lost notifications, one parser | scenario 3, M-1 | [D-9](docs/design.md#d-9-android-capture--kotlin-listener--durable-inbox--dart-capture-isolate) |
| UI state from drift streams via `AppScope`; no `flutter_hooks`, no side effects in `initState` | The local replica is already the state; every side effect starts from `main()` or a user event | scenario 31 | [D-16](docs/design.md#d-16-ui-state-without-a-framework-no-hooks-no-side-effects-in-lifecycle-methods) |
| Every server query goes through `ScopedDb` carrying the session's user | Read-path isolation that a test can check | scenario 22 | [D-17](docs/design.md#d-17-read-path-isolation-through-scopeddb) |
| TLS with a public CA; clients trust only the system store | Works on phones and browsers without custom trust | `test_client_rejects_http_url` | [D-18](docs/design.md#d-18-tls-with-a-public-ca-the-client-trusts-only-the-system-store) |

All decisions: `docs/design.md` §11.

## 4. Security

The server trusts no client. Every command is decoded and validated in one place (`CommandCodec`). It runs under the user taken from an opaque session token, and every query goes through `ScopedDb`, scoped to that user. Pair ledgers are visible only to the two members. Original notification texts, template samples, statement files and PDF passwords stay on the device. The token lives in OS secure storage, and signing out wipes the device's copy. Passwords are hashed with argon2id and must have at least 10 characters. Sign-in locks for 15 minutes after 5 failures, and temporary passwords expire after 72 hours. The console manages users only and never prints financial data. The only server secret is `DATABASE_URL`. Threat model and tests: [`docs/design.md` §12](docs/design.md#12-security).

## 5. Running locally

*Planned; will be updated with real commands during implementation.*

Requirements: Flutter SDK (stable) with the Dart SDK it bundles, PostgreSQL 16+, and the Android SDK for the Android build.

Server environment (`server/.env.example`): `DATABASE_URL`, `VEKTOR_HTTP_PORT`, `VEKTOR_LOG_LEVEL`, and `TEST_DATABASE_URL` for integration tests (the database name must end with `_test`).

```
dart pub get                              # workspace root
dart run server/bin/server.dart           # applies migrations, serves HTTP on VEKTOR_HTTP_PORT
dart run server/bin/admin.dart create-user <login>   # prints a temporary password once
cd app && flutter run                     # enter the server address at sign-in
dart test packages/vektor_core packages/vektor_sync server
cd app && flutter test
```

## 6. Deployment

*Planned for phase 3 (deploy)*: the Dart server and PostgreSQL in the user's homelab behind a TLS reverse proxy; web build hosting; the APK and desktop builds published as public repository releases. Details, rollback and CI will be in `docs/deploy.md`.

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
- `docs/deploy.md` — phase 3
- `docs/plan/` — planning state and implementation plan

Diagrams are edited only through their JSON specs in `docs/diagrams/src/`. To regenerate one:
```
python3 drawio_gen.py docs/diagrams/src/<Name>.json docs/diagrams/<Name>.drawio
python3 drawio_check.py docs/diagrams/<Name>.drawio
drawio -x -f png -s 1 -b 20 -o docs/diagrams/<Name>.png docs/diagrams/<Name>.drawio
```
(`drawio_gen.py` and `drawio_check.py` come from the planning toolkit.)

**Known diagram issues** (left after two layout rounds):
- Wide aspect ratios: Logical is about 4:1 (three frames side by side), ClassesClient about 3:1 (ten classes in the parse band).
- Logical: the ① and ② arrows run in parallel next to NotificationBridge.
- ClassesServer is dense (23 arrows, 46 crossings) and some labels sit close together; the arrow list is complete, so it was not cut further.
- ClassesCore: the "0..1" label sits on a line hop. ClassesClient has 32 crossings.
- The generator's legend lists line styles but not the tier colours; the colours are explained in §2.1.
- Colour is per band, so ReplicaStore (from vektor_sync) appears in the client colour on ClassesClient; its label says where it comes from.
