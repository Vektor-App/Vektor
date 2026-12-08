# Vektor — Design

Source of truth for code. Behaviour is defined in `docs/spec.md` (UC-n, AC-n); this document says how it is built. Names here are the contract.

**Naming.** *User* — a login on the server (the spec's "account" in UC-1, UC-27 and the §4 row "Account"). *Account* — a bank account (the spec's "Account (bank)"). *Joint payer*, *pair*, *payout*, *period*, *savings pot* (in code: `Goal`), *emergency cushion* (`Cushion`), *contingency reserve* (`Reserve`), *"for people and the unexpected" line* (`PeopleLine`) — as in the spec.

## 1. Summary

Input: bank notifications parsed on an Android phone, statement files parsed on any client, manual entries and plan edits from Flutter clients, console commands from the administrator. Output: per user, a feed of the current period and 12 future payouts (usual / cautious), "can spend", the review queue, savings and plan history — the same on every device of the user. The server never receives original notification texts, statement files or PDF passwords, never shows financial data through console commands, and has no admin role or sign-up in the API.

## 2. Principles

1. **The server is the only judge.** Every derived number (balances, "can spend", forecast, contributions, periods, discrepancies, duplicates) is computed on the server by one engine. Clients show the server's result; offline they only add a provisional delta for their own unsent records.
2. **Facts are stored, derived values are computed, event-time values are frozen.** Transactions, snapshots, marks and plan versions are stored; balances and accumulated amounts are computed from them; every "was → became" and every period snapshot is written once at the moment of the event and never recomputed.
3. **One write path.** Every change is a `Command` with a client-generated id, executed by `CommandService` in one DB transaction under a per-user lock: authorization scope, idempotency, change log and history in one place.
4. **Raw bank text stays where it was caught.** Parsing happens on the client; only parsed facts cross the network.
5. **Minimum.** Each component below is needed by a UC; no plugin points except where a test double or a second real implementation exists.

## 3. Components

| Component | Responsibility | Talks to |
|---|---|---|
| **Client (Flutter app, `app/`)** | | |
| Screens | All UI (every UC except UC-27), RU/EN; reads the local replica and the cached `FeedView`; sends commands via SyncEngine | LocalStore, SyncEngine |
| NotificationBridge | Android only, Kotlin: `NotificationListenerService` for chosen packages → durable `RawInbox`; wakes the Dart capture isolate; `SilenceWorker` posts the silence system notification (UC-13) | NotificationIngest |
| NotificationIngest | Drains `RawInbox`: stores the original (90 days), parses it with the bound template, enqueues `RecordNotification` | LocalStore, SyncEngine |
| StatementImport | Unpacks containers, picks a template, parses CSV/PDF, shows the preview, submits parsed lines (UC-16) | SyncEngine |
| SyncEngine (`packages/vektor_sync`) | Outbox flush (exactly once), online commands, long-poll sync of the replica and `FeedView` | HttpApi, LocalStore |
| LocalStore | drift/SQLite per (server, login): replica rows, cached `FeedView`, outbox, original notifications, template samples; the session token lives in `SessionPrefs` (OS secure storage), not here | — |
| **Server (Dart, `server/`)** | | |
| HttpApi | shelf router: auth middleware, `TempPasswordGate`, routes of §4.4, body limits, `CommandCodec` decoding | AuthService, CommandService, FeedBuilder, RevNotifier, Exporter |
| AuthService | Logins, password change, opaque sessions, throttling, temporary-password expiry, auth event log (UC-1, UC-27) | Postgres |
| CommandService | Executes every `Command`: lock, idempotency, dispatch to handlers (incl. Ingestor, AssignmentService), change log, rev bump | Postgres, FeedBuilder (frozen forecasts), RevNotifier |
| FeedBuilder | The engine: balances, "can spend", periods, contributions, forecast, hints, warnings, suggestions, scenario layers | StateLoader (→ Postgres) |
| AdminCli | `vektor-admin create-user / reset-password / list-users` (UC-27) | AuthService (→ Postgres) |
| Postgres | All user data | — |
| **External** | | |
| Banking app | Posts notifications on the phone | NotificationBridge |
| Statement file | CSV / PDF / `.p7s` picked by the user | StatementImport |

## 4. Contracts

### 4.1 `packages/vektor_core` (shared by server, app, vektor_sync; pure Dart)

| Type | Contract |
|---|---|
| `Money` | `Money(int minor, Currency c)`; `+`, `-`, `*(int)`, `divCeil(int n)`, `divFloor(int n)`, `isNegative`; mixing currencies throws `CurrencyMismatch`. Stored as `bigint` minor units (NFR money precision) |
| `Currency` | `code` (ISO 4217), `minorDigits`; const table `currencies` |
| `LocalDate` | calendar date; `SnapshotMoment(DateTime at, int rank)` — rank 0 = statement day end (`at` = start of D+1 in the user's time zone at recording time), 1 = exact; ordering: by `at`, then `rank`; only when both are equal (spec "exactly equal") the later `recordedAt` wins — spec "Account balance" item 2 |
| `Clock` | `DateTime now()`; `SystemClock`, `FakeClock` (tests) |
| `DeviceId` | UUID v4 generated at install, kept in `SessionPrefs` (survives sign-out); device identity for sessions, notification sources and review items; the device name is display-only |
| `Command` (sealed) | `CommandId id` (UUID v4 from the client) + payload; table 4.3. `offlineCapable` is true only for `RecordTransaction`, `RecordBalance`, `RecordNotification`. `CommandCodec.decode(json)` → `Command` is the only way the server builds a command: known type, no unknown fields, enums, per-field limits (names, merchant ≤ 200 chars; reason ≤ 1,000; `statementLine` ≤ 1,000; template body ≤ 20 KiB), `\|minor\|` ≤ 10¹⁵, lines ≤ 10,000, splits ≤ 20, then `PlanItemData.validate` / `TemplateValidator`; failure → 422 `invalidPayload(field)` |
| `Assignment` (sealed) | `Everyday`, `PeopleUnexpected`, `LargeOther`, `EventSpend(itemId)`, `PaymentPaid(itemId, occurrence)`, `OwnTransfer`, `ToSavings(List<Split(target, amount)>)`, `FromGoal(goalId)`, `FromCushion(reason)`, `Debt(recordId)`, `Shared(expenseId)`, `Exchange(exchangeId)`, `Payout(payoutId)`, `OtherIncome`, `Settlement(settlementId)` — the UC-14 list |
| `PlanItemData` (sealed) | `IncomeSchedule(day, accountId)`, `ExpectedIncome(usual, cautious: IncomeValue)` (`IncomeValue` = amount or rate × hours), `MandatoryPayment(name, amount, frequency, day/dates, accountId, from, to)`, `EverydaySpending(amount)`, `YearlyEvent(name, date or month, amount, repeats)`, `PeopleLine(amount)`, `ReserveAccount(accountId)`, `Goal(name, accountId, kind: byDate/asap, target, date?, contribution?)`, `Cushion(accountId, size, contribution)`, `Priorities(List<ItemRef>)`; `validate()` → `List<FieldError>` (e.g. cautious > usual) |
| `FeedView` | `rev`, `computedFor: LocalDate`, `current: CurrentPeriodView` (dates, balances with source/asOf, holds, reviewCount), `canSpend: CanSpendView`, `payouts: List<PayoutView>` (k = 1…12: income corridor, deductions by group, `F` usual/cautious, marks), `savings: List<SavingsView>`, `warnings`, `suggestions` (confirm payout, payment match, "is this the delayed payout?"), `hints`, `layers: List<ScenarioLayer>` |
| `CanSpendView` | `untilPayout`, `terms: List<CanSpendTerm(kind, amount, items)>`, `nextExpectedPayout`, `delayed`, `balanceAsOf?`; `perDay(LocalDate today)` → `Money?` (null when delayed; floor division) |
| `SyncBatch` | `rev`, `changes: List<Change(entity, id, op: upsert/delete, row)>` (≤ 1,000 per batch), `hasMore`, `feed: FeedView?` (only on the last page) |
| `DomainError` | `code` + `params`; codes in §8; the client localizes them |
| `ImportLine` | `lineNo, amount, occurredOn, occurredAt?, merchant?, externalId?, statementLine` — the only statement data that leaves the device; unparsed lines, headers and footers never do |
| `Template` (sealed) | No sample texts: samples live only in the client's `template_samples`. `NotificationTemplate(package, amount/sign/balance/balanceKind/merchant/hold/code rules as regex with named groups)`, `StatementTemplate(fileType, features, encoding, separator, decimal, dateFormat, columns or pdfRegions → fields, sign, balance)`; `TemplateValidator.validate(t)` → `List<FieldError>` (also rejects unknown keys in the body); `TemplateExport.toPortable(t)` (drops ids, account bindings, samples) / `fromPortable(json)` throws `TemplateUnreadable` |
| `ProvisionalFeed` | `apply(FeedView, List<PendingRecord>)` → `FeedView`: for each unsent transaction on an everyday primary account, balance and `untilPayout` change by its signed amount; an unsent `RecordBalance` or the `parsed.balance` of an unsent `RecordNotification` replaces the balance and shifts `untilPayout` by the difference; an unsent hold counts like a transaction (it reduces the available balance), and an unsent posting with the same `notificationKey` and amount as an unsent or known hold replaces it instead of adding; forecast rows untouched; result marked `provisional` |

### 4.2 `packages/vektor_sync` (pure Dart; used by the app and by e2e tests)

| Class | Methods | Errors |
|---|---|---|
| `ApiClient` | `login(LoginRequest(login, password, deviceId, deviceName))` → `LoginResult`; `changePassword(current, next)`; `logout()`; `command(Command)` → `CommandResult`; `sync(int since, LocalDate feedFor, Duration wait)` → `SyncBatch`; `previewImport(ImportRequest)` → `ImportPreview`; `export()` → `Stream<List<int>>`; `deleteMe(password)` | `ServerUnavailable`, `SessionExpired`, `SessionTerminated`, `DomainError` |
| `ReplicaStore` (interface; `LocalDb` in app, `MemoryReplicaStore` in tests) | `int get rev`; `applyBatch(SyncBatch)`; `enqueue(Command)`; `List<OutboxEntry> pending()`; `markSent(CommandId)`; `markFailed(CommandId, DomainError)`; `discard(CommandId)`; `DateTime? lastSyncAt` | — |
| `SyncEngine` | `submit(Command)` → `CommandResult` (online only; throws `ConnectionNeeded` when offline — UC-26 step 3); `record(Command)` (offline-capable commands: enqueue, then `flush()`); `flush()` → `FlushReport(sent, failed, wasLongOffline)` — sends in creation order, one at a time; `run()` / `stop()` — long-poll loop, pages while `hasMore`; `SessionTerminated` → `onWipe` callback (U3, §8); `Stream<SyncStatus> status` (online, `dataAsOf`) | — |

### 4.3 Commands (`POST /v1/commands`)

Every command: `{id, type, payload}`. Result: `{rev, result}`. Handler group in brackets. Ids in payloads are checked against the caller's scope; a foreign id is `notFound` (AC-2).

| Command (payload) | UC | Errors |
|---|---|---|
| `UpdateSettings(language?, timeZone?, thresholds?, modules?, setupStep?)` [Settings] | 2, 24 | `secondCurrencyModuleOff` |
| `CreateAccount(name, type, currencyRole, balance)` · `ArchiveAccount` · `DeleteAccount` · `RestoreArchived(kind: account/goal/counterparty, id)` [Accounts] — archive/restore change `status`/`archived_at`, not plan versions; archived goals get no contribution | 2, 25 | `accountHasTransactions`, `accountHasSavings(list)` |
| `RecordTransaction(accountId, amount, occurredAt, intent: everyday/review, assignment?, replacesReviewItemId?)` ★ [Ledger] — `assignment` only online (applied atomically); `replacesReviewItemId` closes an unrecognized item (UC-14.7, AC-118) | 15 | `futureDate`, `zeroAmount` |
| `RecordBalance(accountId, amount, kind, at)` ★ [Ledger] | 15 | — |
| `RecordNotification(sourceRef, notificationKey, package, postedAt, deviceId, deviceName, parsed?: {amount, isHold, merchant?, balance?, balanceKind})` ★ [Ledger] — `sourceRef` = client UUID v4 of the stored original; `postedAt` = `Notification.when` (see §5 client-only); `notificationKey` = SHA-256 of Android `StatusBarNotification.key` (the raw key never leaves the phone; used for hold → posting, AC-148); `deviceName` is snapshotted into the review item; `parsed == null` → unrecognized item; clears `warning_hidden` of the source (UC-13.4) | 12 | — |
| `ImportStatement(fileName, fileHash, period, lines: List<ImportLine>, balance?, templateId, signatureInvalidAccepted)` [Ledger] | 16 | `fileAlreadyImported(date)` |
| `EditTransaction(id, amount?, date?, time?, accountId?)` · `DeleteTransaction(id)` [Ledger] — a side of a transfer edits the transfer as a whole; snapshot inclusion and period membership follow from the new values (derived) | 25 | `payoutLinked`, `exchangeNeedsBothAmounts` |
| `Assign(transactionId, Assignment, reason?, expectStatus?)` (review: `expectStatus: waiting` → second tap gets `alreadyReviewed`, treated as success; also change of assignment) · `Unassign(transactionId)` (cancel assignment, incl. "set aside by rule": ≥ threshold → item back to waiting, below → everyday, visible in history) · `MarkEveryday(reviewItemId)` · `DismissUnrecognized(reviewItemId)` · `ResolveDuplicate(reviewItemId, merge/different)` · `Unmerge(transactionId)` · `ResolveHold(transactionId, cancelled/keep)` · `CancelWithdrawal(transactionId)` [Review] | 11, 14, 18 | `reasonRequired`, `moduleDisabled`, `splitMismatch` |
| `AddPlanItem(kind, data, effectiveFrom, reason?)` · `RevisePlanItem(itemId, data, effectiveFrom, reason)` · `DeletePlanItem(itemId, effectiveFrom, reason, moveTo?)` (`MoveTo{kind: goal/cushion/release, goalId?}` required for a goal with money; `goalId` required for `goal` and ≠ the source, else `moveToRequired`; Cushion, ReserveAccount, PeopleLine are not deletable) · `UndoPlanVersion(itemId)` · `SetDeviation(periodId, itemRef, change, reason?)` [Plan] | 3–6, 10 | `reasonRequired`, `closedPeriodsNotRewritten`, `cautiousAboveUsual`, `goalDateInPast`, `needsSavingsAccount`, `undoUnavailable`, `itemNotDeletable`, `moveToRequired` |
| `ConfirmPayout(expectedDate, amount, actualDate, transactionId?, noPayout, closingMarks[], deviations[], surplusTo?)` — one atomic command for the whole UC-9 dialog [Payout] | 9 | — (repeat → existing payout) |
| `CorrectPayout(payoutId, amount, reason?)` · `ReplacePayoutTransaction(payoutId, transactionId, reason?)` · `AnswerDelayedPayout(transactionId, isPayout)` · `MarkPayment(itemId, occurrence, paid(transactionId?)/skipped/outside)` [Payout] | 4, 9 | `reasonRequired` |
| `SaveTransferRule` · `DeleteTransferRule` · `ArchiveGoal(goalId, moveTo: MoveTo)` (same rules) [Savings] | 6, 25 | `itemNotDeletable` |
| `SaveTemplate` · `DeleteTemplate` · `SaveNotificationSource(package, deviceId, templateId, accountId, silenceDays, warningHidden)` [Templates] | 12, 13, 17 | `templateInvalid(fields)` |
| `SaveCounterparty` · `ArchiveCounterparty` · `RecordDebt(counterpartyId, kind, amount, date, expectedDate?, transactionId?)` · `EditDebtRecord` · `DeleteDebtRecord` [Debts] | 20 | `counterpartyHasBalance` |
| `RecordExchange(from{accountId, amount, transactionId?}, to{…}, date)` [Exchange] | 21 | `exchangeNeedsBothAmounts` |
| `InvitePartner(login)` · `AnswerInvitation(pairId, accept)` (invitee only; inviter → `notFound`) · `BreakPair(pairId)` · `RecordSharedExpense(pairId, amount, date, payer, shares, transactionId?)` · `EditSharedExpense` · `DeleteSharedExpense` · `RecordSettlement(pairId, amount, date, transactionId?)` [Sharing] — handlers write only `pairs`, `shared_expenses`, `settlements`, `shared_history`; `transactionId` links only the caller's own transaction and is never replicated to the partner; the partner's effects are computed by FeedBuilder | 22, 23 | `userNotFound`, `invitationRejected(self/linked/currency)`, `sharesMismatch`, `pairBroken` |
| `SaveScenario` · `ToggleScenario` · `DeleteScenario` · `ApplyScenario(id, reason)` [Scenarios] | 19 | `reasonRequired` |
| `TerminateSession(sessionId)` [Sessions] | 1 | — |

★ offline-capable. All other commands need a connection; the client shows "server connection needed" without sending (AC-69).

### 4.4 HTTP API (HTTPS via the reverse proxy — phase 3; JSON; `Authorization: Bearer <token>`)

| Method | Path | Request | Response | Errors | Auth |
|---|---|---|---|---|---|
| POST | `/v1/auth/login` | `{login, password, deviceId, deviceName}` | `{token, user, mustChangePassword}` | 401 `wrongCredentials`, `temporaryPasswordExpired`; 429 `loginLocked{until}`, `loginBusy` | none |
| POST | `/v1/auth/password` | `{current, next}` | 204; ends all other sessions of the user | 422 `wrongPassword` (throttled like login), `weakPassword` (< 10 chars, = login, = temporary password) | session (allowed while temporary) |
| POST | `/v1/auth/logout` | — | 204 | — | session |
| GET | `/v1/sync?since=&feedFor=&wait=` | — | `SyncBatch` page; `since=0` replays the compacted change log (full replica for a new device); returns at once if `rev > since` or the cached feed is not for `feedFor`, else after a change or `wait` (≤ 25 s) | 401 `sessionExpired` / `sessionTerminated` | session |
| POST | `/v1/commands` | `Command` | `CommandResult` | 422 `DomainError`; 403 `passwordChangeRequired` | session |
| POST | `/v1/import/preview` | `ImportRequest` (as `ImportStatement`) | `ImportPreview(lines: new/known/duplicate/hold, total, alreadyImportedAt?)`; the client adds its own unparsed lines | 422 | session |
| GET | `/v1/export` | — | `vektor-export-<date>.json` (UC-25.6) | — | session |
| DELETE | `/v1/me` | `{password}` | 204 | 422 `wrongPassword` (throttled like login) | session |
| GET | `/health` | — | `{status, db}` 200 / 503 (used by phase 3) | — | none |

Body limit: 8 MiB for `/v1/import/preview` and `ImportStatement` (10,000 `ImportLine`s fit), 1 MiB otherwise. `TempPasswordGate` (middleware): a session created with a temporary password may call only `/v1/auth/password` and `/v1/auth/logout`; everything else → 403 `passwordChangeRequired`. Web build is served same-origin, no CORS (phase 3).

### 4.5 Server classes (`server/lib/src`)

| Class | Methods | Notes |
|---|---|---|
| `AuthService` | `login(login, password, deviceId, deviceName)` → `(Session, token)`; `authenticate(token)` → `AuthContext(userId, sessionId, mustChangePassword)` or throws `SessionExpired` (row ended with reason `idle`) / `SessionTerminated` (any other end reason, or unknown token — V1); `changePassword(ctx, current, next)`; `logout(ctx)`; `createUser(login)` → temp password; `resetPassword(login)` → temp password; `listUsers()` → `List<(login, lastSignInAt)>` | Throttle per login string (existing or not) 5 fails → 15 min, shared with current-password checks; stale `login_throttle` rows purged daily; login order: throttle → `verify` (dummy hash for unknown logins) → temporary-password expiry, so a wrong password on an expired temporary password is `wrongCredentials`. Temporary password: 16 chars from `Random.secure`, expires 72 h after create/reset; token: 32 bytes `Random.secure`. `changePassword` checks `PasswordPolicy` and ends the user's other sessions. `AuthLog` writes `auth_events` (login ok/failed/locked/busy, password changed, session ended with reason, reset) with user id, session id, device, client IP — never passwords or tokens; client IP = `X-Forwarded-For` only when the peer address is `VEKTOR_TRUSTED_PROXY`, else the peer address; rows older than 90 days purged daily. A session created with a temporary password ends at `temp_password_expires_at` |
| `PasswordHasher` | `hash(String)` → `String`; `verify(String, String)` → `bool` | argon2id (pointycastle), m = 19 MiB, t = 2, p = 1; runs in `Isolate.run`; at most `maxConcurrentHashes` = 2, a request waits ≤ 2 s for a slot, else 429 `loginBusy` |
| `CommandService` | `execute(AuthContext, Command)` → `CommandResult`; `previewImport(AuthContext, ImportRequest)` → `ImportPreview` | One PG transaction: `pg_advisory_xact_lock(userKey)` (pair commands lock both users in id order) → `applied_commands` lookup (stores `session_id`) → `CommandHandler` from `HandlerRegistry` → `ChangeLog.record` → rev bump → insert `applied_commands` → commit → `RevNotifier.bump`. Preview runs the same `Ingestor` path and rolls back |
| `CommandHandler<C>` (interface) | `handle(ScopedDb, C)` → `Object?` | One class per group of table 4.3; `HandlerRegistry.of(Command)` → `CommandHandler` |
| `ScopedDb` | `ScopedDb(Tx, UserId)`; `query(sql, params)` — every store function takes a `ScopedDb` and filters by its user; pair rows via `requireMember(pairId)` | The only way handlers and loaders reach Postgres; raw `Db` is imported only inside `store/` (D-17) |
| `ReplicaCodec` | `encode(entity, row, forUser)` → `Map` | Per-entity column whitelist used by `ChangeLog.since` and `Exporter`: `users` → login + settings; `sessions` → id, device_id, device_name, created_at, last_seen_at; a payer's transaction link is omitted for the partner |
| `Ingestor` | `recordTransaction(ScopedDb, Incoming)` → `TransactionId`; `recordSnapshot(ScopedDb, IncomingSnapshot)` | Order: 1 dedupe by `sourceRef` (transactions) or statement id; a parsed `RecordNotification` whose `sourceRef` matches an unrecognized review item creates the transaction and resolves the item (re-run, UC-17.6); a dismissed item is not revived (no transaction); an item replaced by a manual entry goes on to the duplicate check → 2 hold/posting match and 3 duplicate candidate (`DuplicateMatcher`): a match creates a review item and supersedes the large check (the new side is not counted until decided) → 4 `TransferMatcher` + 5 `TransferRules` → 6 threshold on the resulting (merged) event → 7 `DiscrepancyResolver.lateArrival` reduces a phantom; the late transaction itself keeps its own classification from step 6 (AC-138, AC-142). A snapshot that becomes freshest → `DiscrepancyResolver.compare` (item 7) |
| `TransferMatcher` | `pair(UserState, Transaction t)` → `Transaction?` | Opposite side on another own account, same amount, ± 3 d |
| `TransferRules` | `match(List<TransferRule>, Transfer)` → `TransferRule?` | Exact amount; source account optional (UC-6.5) |
| `DuplicateMatcher` | `candidate(UserState, Transaction t)` → `Transaction?`; `holdFor(UserState, Transaction posting)` → `Transaction?` | Other source, ± 3 d, 10 % for notification vs statement; skips `dismissed_pairs`; `holdFor`: a statement posting matches a hold by account, amount (10 % FX tolerance) and ± 3 days; a notification posting matches by `package` + `notification_key` + amount (UC-18.3) |
| `DiscrepancyResolver` | `compare(UserState, BalanceSnapshot s)` → `Money`; `lateArrival(UserState, Transaction t)` → `Transaction?` | Spec "Account balance" item 7 |
| `AssignmentService` | `assign(ScopedDb, txId, Assignment, reason?)`; `unassign(ScopedDb, txId)` | Unassign: a merged own transfer returns to `OwnTransfer` (history), never everyday; a single unpaired side ≥ threshold returns to the queue (a review item is created if none existed, e.g. rule-assigned), below threshold → everyday. Reverts the old assignment's side records, applies the new one, writes `transaction_history` (UC-14.5, UC-25 table). The assignment lives on `transfers` if the transaction is part of one, else on `transactions`. Spend above accumulated (UC-11): `FromGoal`/`FromCushion` stores `covered` = min(amount, accumulated without this transaction at the transaction's moment) in a `savings_events` row, frozen; the rest counts as a large expense; only an edit of this transaction recomputes `covered` (with history) |
| `StateLoader` | `load(ScopedDb)` → `UserState` | Immutable aggregate of all the user's rows (+ rows of their pairs) |
| `FeedBuilder` | `feedFor(ScopedDb, DateTime now)` → `FeedView` (loads via `StateLoader`, cached); `build(UserState, DateTime now)` → `FeedView` (pure; used by tests and by `CommandService` inside a transaction) | Uses `PlanResolver`, `PeriodCalendar`, `BalanceCalculator`, `EverydaySpending`, `SavingsLedger`, `ContributionPolicy`, `CanSpendCalculator`, `Forecaster`, `Hints`; cache `(userId, rev, today)`, 64 entries. Not drawn: `PlanResolver.planAt(UserState, LocalDate)` → `Plan` (skips archived items); `EverydaySpending.actual(UserState, PeriodRef)` → `Money`; `SavingsLedger.accumulated(UserState, SavingsTarget)` → `Money`, `status(…)`; `Hints.compute(UserState, Plan)` → `HintsView` |
| `BalanceCalculator` | `current(UserState, accountId, DateTime at)` → `AccountBalance(available, posted?, source, asOf, holds)`; `calculatedAt(…, SnapshotMoment, {importId})` | Spec "Account balance" items 1–7 |
| `PeriodCalendar` | `expectedDates(from, count)`; `periodOf(LocalDate)`; `occurrences(item, from, to)`; `belongsToNew(itemDate, payout)` | "Belonging to a period" |
| `CanSpendCalculator` | `compute(UserState, Plan, LocalDate today)` → `CanSpendView` | UC-8 |
| `Forecaster` | `forecast(UserState, Plan, CanSpendView, LocalDate today, {Scenario?})` → `(List<PayoutView>, List<SavingsView>)` | UC-7 F₀…F₁₂, goal dates |
| `ContributionPolicy` | `byDate(target, accumulated, remainingPayouts)` → `Money` (`divCeil`, clamp 0…missing); `asap(contribution, missing)` | UC-6 |
| `RevNotifier` | `bump(userId, rev)`; `wait(userId, since, timeout)` → `Future<void>` | In-process Observer; single server instance |
| `ChangeLog` | `record(Tx, List<UserId>, entity, id, op)`; `since(ScopedDb, rev, limit)` → `(List<Change>, hasMore)` | Pair rows are logged for both members. Compacted: `record` deletes older entries of the same (user, entity, id), so the log holds one entry per live entity or tombstone and `since=0` is a full replica |
| `Exporter` | `export(ScopedDb)` → JSON stream | All UC-25.6 entities through `ReplicaCodec`; no originals exist server-side |
| `AdminCli` | `run(List<String> args)` → exit code | Calls `AuthService.createUser / resetPassword / listUsers`; prints only logins, dates and generated temporary passwords |

Logging: request log = method, path, status, ms, user id; never bodies or `Authorization`. Errors log the exception type and a code, never PG `detail`; `DATABASE_URL` is printed with the password redacted.

### 4.6 Client classes (`app/lib/src`)

| Class | Methods | Notes |
|---|---|---|
| `LocalDb` (drift, implements `ReplicaStore`) | replica tables mirroring §5, `feed_cache`, `outbox`, `original_notifications`, `template_samples`; `watchFeed()`, `watchReview()`, … streams; `wipe()` | One file per `sha256(serverUrl + login)`. Android: opened through one drift isolate registered in `IsolateNameServer` as `vektor_db`, shared by the UI and capture engines; web: drift's own web worker, one engine. iOS: file marked `NSURLIsExcludedFromBackupKey` |
| `SessionPrefs` | `token`, `serverUrl`, `login`, `deviceId` (read/write) | `flutter_secure_storage` (Keychain / Keystore / libsecret; browser storage on web); without a keyring (Linux) the token is kept in memory for this run only, never in a file. The token is never written to `LocalDb`, outbox or logs; `serverUrl` + `login` prefill sign-in (AC-70) |
| `SignOut` | `run({required bool confirmedUnsent})`; `wipeAfterTermination()` | After the unsent-records warning: `ApiClient.logout()` → `LocalDb.wipe()` (deletes the file incl. originals, outbox, samples) → Android: `NotificationChannel.setWatchedPackages([])`, `RawInbox` cleared, capture engine stopped → clear `token`. `SessionTerminated` (401 from another device's termination or an admin reset) → same wipe without logout. `SessionExpired` (90-day idle) keeps the data |
| `NotificationChannel` | `Stream<RawNotification> drain()`; `bool isAccessGranted()`; `Stream<bool> accessGranted` (re-checked on resume); `openAccessSettings()`; `setWatchedPackages(List<String>)`; `setSilenceConfig(...)` | MethodChannel `vektor/notifications`; `FakeNotificationChannel` in tests |
| `NotificationIngest` | `drainOnce()` | Per raw notification: skip if `(package, key, textHash, postedAt)` exists (re-delivery); parse with `NotificationParser` via `ParseRunner` (1 s); code-flagged → dropped, never stored; else insert into `original_notifications` with `sourceRef` = new UUID v4; `SyncEngine.record(RecordNotification)`; purge originals > 90 days |
| `NotificationParser` | `parse(NotificationTemplate, String text)` → `ParsedNotification?` | Also used for preview and re-run (UC-17.3, 17.6); re-run reuses the stored `sourceRef` |
| `TemplateDraft` | `fromText(String text)` → `NotificationTemplate` | "Create a template from this text": digit runs → `\d` classes (`\d+([.,]\d+)?` for amounts), literal runs longer than `maxLiteralRun` = 24 chars → `.*?`; the text itself goes only to `template_samples` |
| `ParseRunner` (interface) | `run<T>(Task<T>, Duration timeout)` → `T` (throws `ParseTimeout`) | `IsolateParseRunner` (native: `Isolate.spawn`, killed on timeout); `WorkerParseRunner` (web: Web Worker compiled from `app/web/parse_worker.dart`, `terminate()` on timeout) |
| `ContainerUnpacker` | `unpack(bytes, {password})` → `Unpacked(files, signature: valid/invalid/none)` | Runs via `ParseRunner` (30 s); decompressed output capped at 100 MiB → `Unreadable(tooLarge)`. `.p7s` CMS: content + signature checked against the signer certificate inside; PDF attachments; throws `WrongPassword`, `Unreadable(reason)` |
| `PdfReader` (interface; `PdfiumReader`, `FakePdfReader` for tests) | `open(bytes, {password})` → `PdfDoc(pages: text runs with boxes, attachments)` | pdfium via `pdfrx` (version pinned) |
| `StatementParser` | `parse(StatementTemplate, Unpacked)` → `ParsedStatement(lines, unparsed(lineNo, reason), period, balance?)` | Via `ParseRunner`, 30 s; `TemplateMatcher.pick(templates, Unpacked)` → `Template?` |
| `StatementImport` | `preview(file, password?)` → `ImportPreview`; `confirm(preview, {importAnyway})` | Online only; rejects files > 20 MiB or > 10,000 lines before parsing (`fileTooLarge`); `fileHash` = SHA-256 of file bytes; password kept in memory for one call; sends only `ImportLine`s |

Android (Kotlin, `app/android/.../vektor/`): `VektorListenerService` (protected by `BIND_NOTIFICATION_LISTENER_SERVICE`; filters by watched packages; drops notifications with hidden content before writing; writes `RawInbox` SQLite, rows deleted when drained; starts/pings the capture engine with entrypoint `captureMain`), `RawInbox`, `SilenceWorker` (WorkManager, every 6 h: one system notification per silence episode, episode = last caught time). Manifest: `allowBackup=false`, `dataExtractionRules` and `fullBackupContent` exclude everything, every other component `exported=false`.

UI state: screens subscribe to `LocalDb` streams (`StreamBuilder`) and call `SyncEngine`; services are provided by one `AppScope` InheritedWidget. No other state framework (D-16).

**Flutter code rules (user, 2026-12-08).** No `flutter_hooks`. `initState`, `didChangeDependencies` and `build` have no side effects: `initState` may only call `super.initState()` and create widget-local objects (`TextEditingController`, `AnimationController`, `FocusNode`), released in `dispose`. Where each would-be side effect goes instead:

| Would-be side effect | Where it goes |
|---|---|
| Subscribe to data (feed, review queue, history, sync status) | A stream exposed as a field of a service in `AppScope` (`LocalDb.watchFeed()` result cached by `LocalDb`, `SyncEngine.status`), consumed by `StreamBuilder` — never created in `build` |
| Start/stop sync, flush outbox, purge originals | `main()` / `captureMain()` before `runApp`; app lifecycle via an `AppLifecycleListener` created in `main()` and owned by `AppScope` |
| Check notification access after returning from settings | `NotificationChannel.accessGranted` stream (re-emitted on resume by the lifecycle listener) + `StreamBuilder` |
| One-off async work (import preview, export, payout confirmation, sign-in) | The event handler (`onPressed`) starts the `Future` and stores it with `setState`; `FutureBuilder` shows progress and result |
| Navigation or snackbar after a result | In the same event handler after `await` (guarded by `context.mounted`) |
| Per-day number for "today" | Computed in `build` from `CanSpendView.perDay(today)` (pure) |

Check: `app/test/code_rules_test.dart` (package `analyzer`) fails if any `pubspec.yaml` depends on `flutter_hooks`, or if an `initState`/`didChangeDependencies` body contains anything other than `super.…()` calls and assignments of constructor calls (scenario 31).

## 5. Data (PostgreSQL)

All tables have `user_id uuid not null` (except pair tables) and `rev bigint` of the last change; money is `bigint` minor units; local dates are `date`, moments `timestamptz`. Ids are UUID v4. Migrations: `server/migrations/NNN_name.sql`, applied at start by `Migrator` (`schema_migrations`).

| Table | Key columns | Notes |
|---|---|---|
| `users` | login unique, password_hash, password_temporary, temp_password_expires_at, language, primary_currency, second_currency?, time_zone, threshold_primary, threshold_second?, modules text[], setup_step, rev, last_sign_in_at | Personal: login. No financial data |
| `login_throttle` | login pk, failed_count, locked_until | Also for unknown logins |
| `auth_events` | at, kind, login, user_id?, session_id?, device_id?, ip | Personal (IP); 90-day retention; deleted with the user |
| `sessions` | token_hash unique (SHA-256), user_id? (null after user deletion), device_id, device_name, temporary (bool), created_at, last_seen_at, ended_at?, end_reason? (logout/terminated/password_changed/reset/idle/user_deleted/temp_expired) | `last_seen_at` written at most every 10 min; ended rows kept so the device learns why: `idle` rows are never purged (a device back after any time still gets `sessionExpired`, AC-150), other reasons purged after 180 days (an unknown token is `sessionTerminated` anyway). On user deletion the rows become tombstones with only `token_hash`, `end_reason = user_deleted`, `ended_at` (user and device fields nulled), and the user's `auth_events` are deleted at once; replicated via `ReplicaCodec` (no `token_hash`) for the device list (UC-1.5) |
| `applied_commands` | (user_id, command_id) pk, session_id, result jsonb, applied_at | Exactly-once |
| `change_log` | (user_id, rev) index, unique (user_id, entity, entity_id), op | Sync cursor source; compacted (one row per entity) |
| `accounts` | name, type, currency_role, status (active/archived), archived_at? | |
| `balance_snapshots` | account_id, amount, kind, source, moment, moment_rank, recorded_at, transaction_id?, import_id? | |
| `transactions` | account_id, amount (signed), occurred_at?, occurred_on, source, source_ref (unique per user), notification_key? (SHA-256 of the key), external_id?, status (hold/posted/cancelled), kind (everyday/large/discrepancy), assignment jsonb (null when `transfer_id` is set — the transfer holds it), transfer_id?, merged_into?, discrepancy_of_snapshot?, remaining? (for discrepancy), import_id?, merchant?, statement_line?, deleted_at? | Financial |
| `transaction_history` | transaction_id, at, field, was, became | "was → became" |
| `transfers` | debit_tx?, credit_tx?, assignment jsonb, by_rule | One event, two sides |
| `review_items` | kind (large/unrecognized/duplicate/discrepancy), status, transaction_id?, other_transaction_id?, package?, device_id?, device_name (snapshot at creation, for "text on device <name>"), source_ref? | No text column (AC-63) |
| `dismissed_pairs` | tx_a, tx_b, at | |
| `imports` | file_name, file_hash (unique per user), period_from, period_to, line_count, template_id, imported_at | |
| `templates` | kind, body jsonb (no samples), version | |
| `notification_sources` | (device_id, package) unique, device_name, template_id, account_id, last_notification_at, silence_days (3), warning_hidden | |
| `transfer_rules` | to_account, from_account?, amount, target jsonb | |
| `plan_items` / `plan_versions` | item: kind, status (active/archived/deleted), archived_at?; version: seq, kind (added/changed/deleted/undo), effective_from, reason?, data jsonb, was jsonb, goal_dates jsonb?, created_at | Plan at date D = latest non-undone version per item with `effective_from ≤ D` |
| `periods` | kind (initial/regular), status, start_date, end_date?, payout_id?, allocation jsonb, next_expected_date, next_forecast jsonb (whole k = 1 `PayoutView`: corridor + F₁), goal_dates jsonb (before → after), closed_at | Snapshot fields frozen (AC-21, AC-59). `next_expected_date` fixes the identity of the next payout when the period opens; a schedule change applies from the payout after it; with no schedule yet (initial period, UC-2), the first schedule sets `next_expected_date` at once |
| `payouts` | expected_date (unique per user), actual_date, amount, transaction_id?, expected_at_confirm jsonb, forecast_at_prev_open jsonb, no_payout, history jsonb | |
| `item_marks` | (item_id, occurrence) unique, period_id, mark (paid/skipped/outside/carried/not_marked), transaction_id?, carried_to? | Keyed by occurrence, not period (AC-141) |
| `deviations` | period_id, item_ref, change jsonb, reason? | |
| `reserve_entries` | kind (replenish/consume/correction), amount, period_id?, was, became, at | Closed periods frozen; current period's coverage computed |
| `savings_events` | target (goal/cushion), kind (spent/withdrawal/cancel/move/deadline_passed), amount, reason?, was, became, recovery_date?, transaction_id? | |
| `counterparties`, `debt_records` | name, status, archived_at? · kind, amount, date, expected_date?, transaction_id? | Third-party names |
| `exchanges` | from_account, from_amount, to_account, to_amount, date, from_tx?, to_tx?, history jsonb | |
| `pairs` | user_a?, user_b?, status, invited_by, currency, default_shares | `user_*` null after account deletion |
| `shared_expenses`, `settlements`, `shared_history` | pair_id, amount, date, payer_user_id?, shares jsonb, deleted · history: by_user_id?, by_label, at, was, became | Visible to both members |
| `scenarios` | name, enabled, changes jsonb | |

Derived, never stored: current balances, accumulated amounts (Σ assigned transfers − spends ± moves + reserve entries), actual everyday spending, statuses "reached / full / recovering / not on track", "can spend", forecast.

Client-only (drift): `original_notifications(id = sourceRef, package, key, text_hash, text, posted_at, parse_status)`, unique `(package, key, text_hash, posted_at)` where `posted_at` (`postedAt` in Dart, everywhere) = `Notification.when` (set by the bank app and unchanged when the same notification is re-delivered or re-posted; `StatusBarNotification.postTime` changes on every re-post), falling back to `postTime` when `when` is 0 — 90-day purge; `template_samples(template_id, text)`; `outbox(id, created_at, command json, state pending/sent/failed, error?)`; `feed_cache`.

## 6. Flows

Flow 1 (matches the Logical diagram steps ①–⑩): a notification updates "can spend".
```mermaid
sequenceDiagram
  participant B as Banking app
  participant NB as NotificationBridge
  participant NI as NotificationIngest
  participant L as LocalStore
  participant S as SyncEngine
  participant A as HttpApi
  participant C as CommandService
  participant F as FeedBuilder
  participant P as Postgres
  B->>NB: posts notification (1)
  NB->>NI: raw notification from RawInbox (2)
  NI->>L: original text + outbox RecordNotification (3); screens show ProvisionalFeed
  S->>L: reads outbox (4)
  S->>A: POST /v1/commands (5)
  A->>C: execute(ctx, cmd) (6)
  C->>P: lock, ingest, change_log, rev+1 (7)
  S->>A: GET /v1/sync?since (long-poll wakes)
  A->>F: build for new rev (8)
  F->>P: StateLoader.load (9)
  A-->>S: SyncBatch(changes, feed)
  S->>L: applyBatch; outbox entry sent (4)
  L-->>Screens: streams emit (10)
```

Flow 2: payout confirmation (UC-9). The client collects all choices (closing marks, allocation deviations, surplus target) locally; cancel = nothing sent. `ConfirmPayout` → handler: if `payouts(expected_date)` exists → return it (AC-17); else close the open period (write marks, `not_marked` for the rest, reserve replenish/consume entries unless initial, deadline-passed marks), insert the payout with `expected_at_confirm` and `forecast_at_prev_open` (from the closing period's `next_forecast`), open the period (`allocation` with fixed by-date contributions from `ContributionPolicy`, `next_forecast` = F₁ from `FeedBuilder` on the new state) — all in one transaction.

Flow 3: statement import (UC-16). `ContainerUnpacker` → `TemplateMatcher` → `StatementParser` (isolate) → `POST /v1/import/preview` (Ingestor on a rolled-back transaction marks each line new / known / duplicate candidate / hold match) → user confirms → `ImportStatement` (same lines, `fileHash`) → server repeats the path and commits; the file bytes and password are dropped from memory.

## 7. States

| Entity | From | Event | To | Who triggers |
|---|---|---|---|---|
| Period | — | setup completed (`UpdateSettings(setupStep: done)`) | open (initial) | user |
| Period | open | `ConfirmPayout` of the next payout | closed | user |
| Payout | expected | expected date passes (computed) | delayed | clock |
| Payout | expected / delayed | `ConfirmPayout` | confirmed | user |
| Payout | confirmed | `CorrectPayout`, `ReplacePayoutTransaction`, `AnswerDelayedPayout(yes)` | confirmed (+history) | user |
| ReviewItem | waiting | `Assign` / `MarkEveryday` / `ResolveDuplicate` / `DismissUnrecognized` / manual entry instead | reviewed / dismissed | user |
| ReviewItem (discrepancy) | waiting | late-arriving transaction reduces remaining to 0 | resolved | Ingestor |
| ReviewItem | reviewed | `CancelWithdrawal` | waiting | user |
| ReviewItem | reviewed | `Unassign` of a transaction ≥ threshold | waiting | user |
| ReviewItem | — | `Unassign` of a rule-assigned transaction ≥ threshold without a review item | waiting (item created) | user |
| ReviewItem (unrecognized) | waiting | re-run creates its transaction | resolved | Ingestor |
| Transaction | hold | statement line merged | posted | user (merge) |
| Transaction | hold | `ResolveHold(cancelled)` / delete | cancelled | user |
| Goal | active | accumulated ≥ target (computed) | reached | engine |
| Goal (by date) | active | last remaining period closes unreached | deadline passed | `ConfirmPayout` |
| Goal | deadline passed | `RevisePlanItem` (date / asap) | active | user |
| Goal | any | `ArchiveGoal` / `DeletePlanItem(moveTo)` | archived / deleted | user |
| Goal, Account, Counterparty | archived | `RestoreArchived` | active | user |
| Cushion | building / recovering | accumulated ≥ size (computed) | full | engine |
| Cushion | full | withdrawal leaves accumulated < size | recovering | user |
| Pair | — | `InvitePartner` | invited | user |
| Pair | invited | `AnswerInvitation` | active / declined | joint payer |
| Pair | active | `BreakPair` / member deleted | broken | either |
| Outbox entry | pending | 2xx | sent | SyncEngine |
| Outbox entry | pending | 422 | failed (shown with reason) | SyncEngine |
| Outbox entry | failed | user discards | — | user |
| Session | — | login with a temporary password | temporary (only password change / logout) | user |
| Session | temporary | password changed | active (other sessions ended) | user |
| Session | active / temporary | logout | ended; client wipes LocalDb | user |
| Session | active / temporary | `TerminateSession` / password change elsewhere / admin reset / user deleted / temporary password expires | ended → client gets `sessionTerminated`, wipes LocalDb | user / admin / clock |
| (any) | request with an unknown token (e.g. DB restored from backup) | — → `sessionTerminated`, client wipes | — |
| Session | active | 90 days idle | ended → `sessionExpired`, client keeps LocalDb | clock |
| Temporary password | valid | 72 h after create/reset | expired (`temporaryPasswordExpired`) | clock |

## 8. Errors and limits

| Step | Behaviour | Default |
|---|---|---|
| Sign-in | Same `wrongCredentials` for login and password; lock after N fails | N = 5, lock 15 min |
| Session | 401 `sessionExpired` (idle) → sign-in, LocalDb and outbox kept; 401 `sessionTerminated` (any other end reason or an unknown token) → `SignOut.wipeAfterTermination` | 90 days |
| Temporary password | Expires; new one only via `reset-password` | 72 h |
| Password hashing | `Isolate.run`, semaphore; wait for a slot, else 429 `loginBusy` | 2 concurrent, 2 s |
| New password | `PasswordPolicy`: length, ≠ login, ≠ temporary | ≥ 10 chars |
| Outbox flush | Network error → retry with backoff; 401 → stop until sign-in; 422 → entry `failed`, user sees reason, can discard | 2 s, ×2, max 60 s |
| Long-poll | Server holds request; client restarts at once after a batch | 25 s |
| Long offline | `FlushReport.wasLongOffline` when `now − lastSyncAt > 30 d` → "N records sent" | 30 days |
| Sign-out | With unsent outbox: confirmation "N unsent records will be lost"; then LocalDb wiped (U3) | — |
| Sync paging | Changes per batch; client pages while `hasMore` | 1,000 |
| Payload | `CommandCodec` limits → 422 `invalidPayload` | names/merchant 200, reason 1,000, statement line 1,000, template 20 KiB, \|minor\| ≤ 10¹⁵, 10,000 lines, 20 splits |
| Request body | 413 above limit | 8 MiB import routes, 1 MiB others |
| Import file | `fileTooLarge` on the client before parsing; decompressed container output capped | 20 MiB, 10,000 lines; 100 MiB |
| Throttle rows | `login_throttle` rows with `locked_until` older than 1 day purged daily | 1 day |
| Parsing | `ParseRunner` (isolate / web worker) killed on timeout → notification "unrecognized" / import "could not read the file: timeout" | 1 s / 30 s |
| Originals on phone | Purged on capture start and daily | 90 days |
| Matching windows | Transfers, duplicates, payment match; FX tolerance; payment amount tolerance; stale hold | ± 3 days; 10 %; 5 %; 14 days |
| Staleness | Balance "updated N days ago"; silence threshold per source | 3 days; 3 days |
| Feed cache | Server LRU by `(user, rev, today)` | 64 |
| DB | Command fails on PG error → 503, client retries as network error; startup waits for DB | 3 attempts, 2 s |
| Rounding | Contributions `divCeil` to the minor unit, capped at missing; per day `divFloor`; hints half-even | — |

Error codes (`DomainError.code`): `wrongCredentials`, `loginLocked`, `passwordChangeRequired`, `wrongPassword`, `weakPassword`, `notFound`, `reasonRequired`, `closedPeriodsNotRewritten`, `cautiousAboveUsual`, `futureDate`, `zeroAmount`, `goalDateInPast`, `needsSavingsAccount`, `undoUnavailable`, `accountHasTransactions`, `accountHasSavings`, `itemNotDeletable`, `moveToRequired`, `alreadyReviewed`, `invalidPayload`, `loginBusy`, `temporaryPasswordExpired`, `sessionExpired`, `sessionTerminated`, `counterpartyHasBalance`, `payoutLinked`, `exchangeNeedsBothAmounts`, `splitMismatch`, `sharesMismatch`, `userNotFound`, `invitationRejected`, `pairBroken`, `moduleDisabled`, `secondCurrencyModuleOff`, `templateInvalid`, `fileAlreadyImported`. Client-only: `connectionNeeded`, `serverUnavailable`, `signatureInvalid`, `couldNotReadFile`, `fileTooLarge`.

## 9. Configuration

`server/.env.example`:
```
DATABASE_URL=            # postgres://user:password@host:5432/vektor  (secret; from Infisical in deploy)
VEKTOR_HTTP_PORT=8080    # plain HTTP behind the TLS reverse proxy
VEKTOR_LOG_LEVEL=info    # info | debug; bodies are never logged
VEKTOR_TRUSTED_PROXY=    # address of the reverse proxy; X-Forwarded-For is used only from it (phase 3 fills it)
TEST_DATABASE_URL=       # integration tests only; database name must end with _test
```
Limits of §8 are constants in `server/lib/src/limits.dart` and `packages/vektor_core/lib/src/limits.dart`, not configuration. The client has no configuration file: the server address is entered at sign-in (UC-1); `https://` is required except `http://localhost` in debug builds.

## 10. Modules

```
vektor/
  pubspec.yaml                  Dart pub workspace: packages/*, server, app
  packages/vektor_core/         shared types (4.1): money, time, commands, assignment, plan, feed_view, sync, errors, template, provisional, limits
  packages/vektor_sync/         ApiClient, ReplicaStore, SyncEngine, MemoryReplicaStore (test)
  server/
    bin/server.dart             HTTP server entrypoint (Migrator → HttpApi)
    bin/admin.dart              AdminCli entrypoint (vektor-admin)
    lib/src/http/               HttpApi, auth middleware, TempPasswordGate, routes
    lib/src/auth/               AuthService, PasswordHasher, PasswordPolicy, AuthLog
    lib/src/commands/           CommandService, HandlerRegistry, handlers/<group>.dart
    lib/src/ledger/             Ingestor, TransferMatcher, TransferRules, DuplicateMatcher, DiscrepancyResolver, AssignmentService
    lib/src/engine/             StateLoader, UserState, PlanResolver, PeriodCalendar, BalanceCalculator, EverydaySpending, SavingsLedger, ContributionPolicy, CanSpendCalculator, Forecaster, Hints, FeedBuilder
    lib/src/store/              Db (postgres v3, imported only here), ScopedDb, ReplicaCodec, ChangeLog, RevNotifier, Migrator, SQL per area
    lib/src/export/             Exporter
    lib/src/admin/              AdminCli
    migrations/                 NNN_*.sql
    test/                       engine/ (unit, per AC), integration/ (PG), e2e/ (server + two SyncEngines)
  app/
    lib/main.dart               UI entrypoint
    lib/capture_main.dart       background entrypoint for NotificationIngest (Android)
    lib/src/ui/                 screens per UC group; AppScope
    lib/src/local/              LocalDb (drift), SessionPrefs, SignOut
    lib/src/capture/            NotificationChannel, NotificationIngest
    lib/src/parse/              NotificationParser, StatementParser, TemplateMatcher, TemplateDraft, ParseRunner (+ Isolate/Worker)
    web/parse_worker.dart       Web Worker entry for WorkerParseRunner
    lib/src/import/             ContainerUnpacker, PdfReader, PdfiumReader, FakePdfReader (test), StatementImport
    lib/l10n/                   app_en.arb, app_ru.arb
    android/app/src/main/kotlin/…/vektor/   VektorListenerService, RawInbox, SilenceWorker
    test/                       parsers and unpacker on made-up fixtures, widgets
```

## 11. Decisions

### D-1: Monorepo as a Dart pub workspace with four packages
**Why:** The user chose Dart on the server to share models (STATE 2026-12-08). Commands, `FeedView` and templates must be one type on both sides; `vektor_sync` is pure Dart so end-to-end sync tests run without Flutter.
**Rejected:** melos — extra tool for what pub workspaces do; one shared package with the sync engine inside — pulls HTTP client code into the server.
**Cost:** four `pubspec.yaml` files.
**Verified by:** scenario 20 (e2e with real `SyncEngine`).

### D-2: Clients never compute the plan; offline they show a provisional delta
**By:** user, 2026-12-08.
**Why:** Principle 1 and the user's decision "the server is the source of truth". `ProvisionalFeed` covers AC-16 (≤ 5 s) and AC-69 offline: unsent records shift balances and "can spend" by their amounts, marked provisional; everything else stays "data as of <time>".
**Rejected:** run the full engine on the client — two places where numbers can disagree, needs the whole history on the phone; show nothing until sync — breaks AC-69.
**Cost:** offline, forecast rows (F₁…F₁₂) do not reflect unsent records until sync.
**Verified by:** scenarios 1, 2.

### D-3: Sync = per-user change log + long-poll
**By:** user, 2026-12-08.
**Why:** UC-26 needs ≤ 1 min propagation and offline catch-up; a monotonic per-user `rev` (serialized by the per-user lock, D-5) gives a gap-free cursor; long-poll needs only HTTP, works on web and through any proxy.
**Rejected:** WebSocket — connection management for no gain at ≤ 10 users; polling every 30 s — wasted requests, slower; CRDT replication — conflicts are already resolved by "last write wins" and "one event once".
**Cost:** one held request per online device; one server instance (`RevNotifier` is in-process).
**Verified by:** scenario 19.

### D-4: All writes are idempotent commands through `POST /v1/commands`
**Why:** Principle 3. Offline records must be applied exactly once (AC-48, AC-135); one endpoint gives one place for scope checks, locking, change log and history.
**Rejected:** REST per resource with an `Idempotency-Key` header — the same checks repeated in ~50 routes.
**Cost:** commands are not cacheable/inspectable as REST resources.
**Verified by:** scenarios 19, 21; `test_every_command_rejects_foreign_ids`.

### D-5: Per-user advisory lock instead of row versions
**Why:** Ingestion reads many rows (balances, open discrepancies, pairing candidates) and writes others; serializing one user's commands removes races between two devices (AC-17) with no retry logic. Load is ≤ 10 users.
**Rejected:** SERIALIZABLE + retry — retries everywhere; per-row optimistic versions — does not protect cross-row rules (transfer pairing, late arrival).
**Cost:** one user's commands run one at a time.
**Verified by:** scenario 21 (parallel `ConfirmPayout` from two devices).

### D-6: Opaque server-side sessions
**Why:** UC-1 needs a device list, termination, 90-day idle expiry and revocation on reset — all server state. Token = 32 random bytes, only its SHA-256 is stored.
**Rejected:** JWT — revocation and idle expiry need the same table anyway.
**Cost:** one indexed lookup per request.
**Verified by:** `test_terminated_session_rejected`, `test_idle_90_days_rejected`.

### D-7: Facts stored, derived values computed, event values frozen
**Why:** Principle 2. Editing or reassigning a transaction (UC-25 table) then changes balances and accumulated amounts "by the difference" automatically; only frozen values (`periods.allocation`, `payouts.*_at_*`, `*_history`, `reserve_entries`, `savings_events`) need explicit writes.
**Rejected:** stored running balances / accumulated columns — every edit must patch them, UC-25 multiplies cases.
**Cost:** the feed reloads the user's state per new rev (small: ≤ 300 transactions / month).
**Verified by:** scenarios 13, 14.

### D-8: Plan items as versioned JSONB documents
**Why:** Ten item kinds share one lifecycle (added / changed / deleted / undo, effective date, reason, "was → became"); one `plan_versions` table implements UC-10 once. Typed validation lives in `PlanItemData` (shared).
**Rejected:** a table per kind with valid-from/valid-to — ten copies of the versioning rules.
**Cost:** no SQL constraints inside `data`; queries by field go through Dart.
**Verified by:** scenario 10.

### D-9: Android capture = Kotlin listener → durable inbox → Dart capture isolate
**Why:** The listener lives while the app UI is closed; the parser and templates are Dart. `RawInbox` makes a notification survive process death between catch and parse.
**Rejected:** parse in Kotlin — second parser implementation; a pub plugin that delivers events only to a running UI — notifications lost.
**Cost:** a second Flutter engine and a shared drift isolate (`IsolateNameServer`).
**Verified by:** scenario 3; manual checklist M-1.

### D-10: Duplicate, transfer and discrepancy logic only on the server; import preview = rolled-back ingest
**Why:** Principle 1; preview must show exactly what confirm will do.
**Rejected:** client-side dedupe against the replica — two implementations.
**Cost:** import preview needs a connection (already required by UC-16).
**Verified by:** scenario 16.

### D-11: Local store = drift (SQLite) on every platform
**By:** user, 2026-12-08.
**Why:** One schema for Android/iOS/desktop/web (web via sqlite3 WASM); streams for UI; transactions for outbox.
**Rejected:** Hive/sembast — no relational queries for history screens; Isar — unmaintained.
**Cost:** build_runner codegen; web needs the WASM assets.
**Verified by:** scenario 2.

### D-12: Templates are regex rules executed by a killable `ParseRunner`
**Why:** UC-17 needs arbitrary bank formats edited by forms and as JSON; templates from files are untrusted (ReDoS). Native platforms kill an isolate; the web has no killable isolates, so it uses a Web Worker.
**Rejected:** keyword-only templates — cannot express all formats; regex on the main isolate / `compute` on web — one bad template freezes the app.
**Cost:** an isolate or worker hop per parse; a separately compiled `parse_worker.dart` for web.
**Verified by:** `test_catastrophic_regex_times_out_as_unrecognized` (native), `test_web_worker_parse_timeout` (`flutter test --platform chrome`).

### D-13: `.p7s` signature verified against the signer certificate in the container only
**By:** user, 2026-12-08.
**Why:** UC-16 asks only "signature invalid / import anyway"; no trust store is defined.
**Rejected:** chain validation to bank roots — needs a trust store per bank, outside the spec.
**Cost:** a self-consistently re-signed file is reported valid.
**Verified by:** `test_tampered_p7s_reports_invalid` (AC-98).

### D-14: Item marks keyed by (item, occurrence date)
**Why:** A payment of the next period can be paid while the payout is delayed (UC-4, AC-141) and a carried item must appear exactly once later (AC-19); neither belongs to a period at marking time.
**Rejected:** marks per period row — needs moving marks when the period opens.
**Cost:** occurrence dates must be stable — computed by `PeriodCalendar` from the version in force.
**Verified by:** scenario 8.

### D-15: Temporary passwords are generated by `vektor-admin`
**By:** user, 2026-12-08.
**Why:** Avoids passwords in shell history; printed once.
**Rejected:** password as a CLI argument.
**Cost:** the admin copies the printed value.
**Verified by:** scenario 24.

### D-16: UI state without a framework; no hooks, no side effects in lifecycle methods
**By:** user, 2026-12-08.
**Why:** The replica in `LocalDb` is already the observable state (drift streams); a state framework would duplicate it. Keeping lifecycle methods free of I/O makes every side effect start from `main()` or a user event (§4.6 rules table).
**Rejected:** Riverpod — a second state graph over the drift streams; Bloc — boilerplate per screen; `flutter_hooks` — excluded by the user's rule.
**Cost:** services are passed explicitly through `AppScope`; futures of one-off actions live in `State` fields.
**Verified by:** scenario 31 (`code_rules_test.dart`).

### D-17: Read-path isolation through `ScopedDb`
**Why:** AC-2 needs every read, not only command ids, scoped to the user. One wrapper that carries the user id, plus a test that raw `Db` is imported only in `store/`, is the smallest mechanism that covers all queries.
**Rejected:** Postgres row-level security — a second policy language and a session variable per transaction for ≤ 10 users; per-query discipline without a wrapper — not checkable.
**Cost:** store functions cannot be called without a `ScopedDb`; `AdminCli` uses `AuthService`, not stores.
**Verified by:** `test_reads_return_only_own_rows`, `test_only_store_imports_raw_db`.

### D-18: TLS with a public CA; the client trusts only the system store
**By:** user, 2026-12-08.
**Why:** Clients on phones and in browsers must verify the server without custom trust; a public certificate (Let's Encrypt via DNS challenge — phase 3) works everywhere.
**Rejected:** self-signed / pinned certificate — `badCertificateCallback` code paths on every platform, impossible on web.
**Cost:** a DNS name and certificate renewal in phase 3.
**Verified by:** CI grep forbids `badCertificateCallback`; `test_client_rejects_http_url`.

## 12. Security

### Assets
| Asset | Why it matters |
|---|---|
| Financial data in Postgres and its backups | Personal; isolation between users is a spec requirement (AC-2); backups keep deleted data until rotation (phase 3) |
| Passwords, temporary passwords, session tokens | Full access to a user's data |
| Original notification texts and template samples (phone) | May contain card fragments and names; must never leave the phone |
| Statement files, PDF passwords (client memory) | Full bank history; must not be stored or sent |
| Pair ledgers | Shared by exactly two users |
| `DATABASE_URL`, release signing key, CI release token | DB access; ability to ship a malicious APK (phase 3 storage) |

### Trust boundaries
Reference: Logical diagram (frames). Physical boundaries — phase 3 (deploy).

| ID | Boundary | Untrusted side |
|---|---|---|
| TB1 | Client ↔ HttpApi | Anything on the network, any client binary |
| TB2 | User ↔ user inside the server | Another authenticated user, incl. a joint payer (only the pair ledger is shared) |
| TB3 | Banking app / statement file / imported template file → client parsers | Notification text, file bytes, template JSON |
| TB4 | Administrator console → server | Operator: may manage users, must not read finances through the CLI |

### Threats (STRIDE)
| ID | STRIDE | Threat | Boundary | Mitigation | Test |
|---|---|---|---|---|---|
| T-S1 | Spoofing | Password guessing | TB1 | argon2id; throttle per login string 5/15 min, also for current-password checks; same error and timing for unknown logins; per-IP limit on `/v1/auth/*` at the proxy (phase 3) | `test_login_lock_after_5` (AC-1), `test_unknown_login_same_response`, `test_wrong_current_password_locks_after_5` |
| T-S2 | Spoofing | Stolen / old session token | TB1 | 256-bit token from `Random.secure`, SHA-256 at rest, 90-day idle, terminate, password change and reset end other sessions; ended sessions kept with the reason (`idle` never purged, others 180 days); token only in `SessionPrefs` | `test_terminated_token_gets_session_terminated`, `test_idle_token_gets_session_expired`, `test_deleted_user_token_gets_session_terminated`, `test_idle_token_after_purge_window_still_session_expired` (FakeClock + 400 days), `test_deleted_user_tombstones_have_no_device_fields`, `test_unknown_token_gets_session_terminated`, `test_temporary_session_ends_with_temp_password`, `test_expired_temp_with_wrong_password_is_wrong_credentials`, `test_no_keyring_keeps_token_in_memory_only`, `test_terminated_session_rejected` (AC-3), `test_reset_revokes_sessions` (AC-50), `test_password_change_ends_other_sessions`, `test_token_not_in_localdb` |
| T-S3 | Spoofing | Sign-up, admin via API, or a leaked temporary password used as a full login | TB1 | No such routes; `TempPasswordGate`; 72 h expiry; `PasswordPolicy` | `test_no_signup_or_admin_routes` (AC-50), `test_temp_session_only_password_and_logout`, `test_temp_password_expires_72h`, `test_weak_password_rejected` |
| T-T1 | Tampering | Command references another user's ids | TB2 | `ScopedDb` on every query; pair rows by membership; foreign id → `notFound` | `test_every_command_rejects_foreign_ids` (AC-2) |
| T-T2 | Tampering | Replayed / duplicated offline record | TB1 | `applied_commands` per command id | scenario 19 (AC-48) |
| T-T3 | Tampering | Modified `.p7s` statement | TB3 | CMS signature check, "import anyway" required | `test_tampered_p7s_reports_invalid` (AC-98) |
| T-T4 | Tampering | Malformed or oversized payload | TB1 | `CommandCodec.decode` limits and validation, unknown fields rejected | `test_codec_rejects_unknown_fields_and_limits` |
| T-R1 | Repudiation | Plan or shared record changed without trace | TB1/TB2 | Only commands write; versions and `shared_history` with author and time; `applied_commands.session_id`; `AuthLog` with trusted-proxy IP | scenario 10, `test_shared_edit_history` (AC-66), `test_auth_log_has_no_secrets`, `test_xff_ignored_from_untrusted_peer`, `test_auth_events_purged_after_90_days` |
| T-I1 | Disclosure | Notification text reaches the server | TB3→TB1 | `RecordNotification` has no text field; `review_items` has no text column; templates carry no samples, `TemplateDraft` strips long literals, server rejects unknown template keys | `test_no_text_in_any_outgoing_command` (AC-63), `test_save_template_payload_has_no_sample_text` (no substring of the sample longer than `maxLiteralRun` and no digit run of the sample in the payload), `test_code_flagged_notification_not_stored`, `test_server_rejects_template_body_with_unknown_keys` |
| T-I2 | Disclosure | Statement file / password leaves the device or is stored | TB3 | Only `ImportLine`s + import details are sent; password is a call argument, never written to `LocalDb` | `test_import_sends_only_lines` (AC-64; also no unparsed lines, headers, footers), `test_password_not_persisted` (AC-36) |
| T-I3 | Disclosure | Pair partner or other user reads data | TB2 | `ScopedDb`; `requireMember`; change log for pair rows only to members; `ReplicaCodec` drops the payer's transaction link for the partner | `test_reads_return_only_own_rows`, `test_pair_isolation` (AC-42, AC-65), `test_partner_replica_has_no_member_transaction_ids` |
| T-I4 | Disclosure | Admin CLI prints finances | TB4 | CLI calls only `AuthService` user functions | `test_admin_output_has_no_financial_columns` (AC-50) |
| T-I5 | Disclosure | Template export leaks personal data | TB3 | `TemplateExport.toPortable` whitelist | `test_portable_template_has_no_personal_fields` (AC-39) |
| T-I6 | Disclosure | Plain HTTP, forged certificate, logs with bodies or secrets | TB1 | Client requires `https://`, system trust store only (D-18); request log without bodies/`Authorization`; PG detail and DB password redacted | `test_client_rejects_http_url`, `test_request_log_has_no_body`, `test_error_log_redacts_db_url` |
| T-I7 | Disclosure | Secret columns leave the server through sync or export | TB1 | `ReplicaCodec` whitelist | `test_sync_and_export_never_contain_secret_columns` |
| T-I8 | Disclosure | Phone data copied by OS backup or another app | device | `allowBackup=false`, extraction rules exclude all, non-exported components, iOS backup exclusion; wipe on sign-out / termination | `test_android_manifest_disables_backup_and_exports`, `test_sign_out_wipes_local_db` |
| T-D1 | DoS | Malicious file or regex hangs/explodes the client | TB3 | Size and line limits, decompression cap, `ParseRunner` timeouts (§8) | `test_catastrophic_regex_times_out_as_unrecognized`, `test_oversized_file_rejected`, `test_decompression_cap` |
| T-D2 | DoS | Huge requests / many long-polls / hash flooding | TB1 | Body limits; one long-poll per session (new one ends the old); hashing semaphore → `loginBusy` | `test_body_limit_413`, `test_hash_semaphore_returns_login_busy` |
| T-D3 | DoS | Locking a known login by failing on purpose (incl. wrong current passwords with a stolen token, V3) | TB1 | Lock is 15 min only; per-IP limit at the proxy (phase 3); admin can reset | `test_login_lock_after_5`, `test_wrong_current_password_locks_after_5` (AC-155) |
| T-E1 | Elevation | Deleted user or broken pair still writes | TB2 | Sessions ended with reason `user_deleted`, kept as tombstones; `authenticate` rejects them; `pairBroken` check in Sharing handlers | `test_deleted_user_cannot_sign_in` (AC-68), `test_broken_pair_rejects_expense` (AC-42) |
| T-E2 | Elevation | A pair member acts for the other | TB2 | `AnswerInvitation` only by the invitee; Sharing handlers write only pair tables; transaction links only to own transactions | `test_inviter_cannot_accept_own_invitation`, `test_partner_edit_does_not_write_member_transactions` |

### Residual risks
| Risk | Why accepted |
|---|---|
| The administrator with DB access can read everything; `reset-password` is a visible takeover path | Self-hosted; spec limits only the console commands (UC-27); the reset ends all sessions, so the user notices |
| `LocalDb` and originals on the phone are not encrypted beyond the OS sandbox | Accepted by the user (2026-12-08): device lock and app sandbox; key management would add a feature not in the spec |
| Web client keeps the token in browser storage | Accepted by the user (2026-12-08): Flutter web renders to canvas (no user HTML); CSP and COOP/COEP headers are phase-3 deliverables; cookies would add CSRF handling |
| `InvitePartner` reveals whether a login exists and its primary currency (AC-104, AC-119) | Required by the spec messages; ≤ 10 users who know each other |
| A joint payer can record and edit amounts that change my everyday spending (UC-23.3, AC-66) | Spec: no confirmation by the second; every edit is in `shared_history` |
| pdfium memory-safety bugs on a malicious PDF | Version pinned and updated by Renovate; parsing in an isolate; the file is one the user picked |
| Deleted data stays in DB backups until rotation | Retention defined in phase 3 |
| A re-signed `.p7s` passes (D-13) | No trust store in scope |
| Short literals (≤ 24 chars) of a notification may remain in a template regex | User decision U5; long fragments are stripped |
| A stolen token can lock its owner out for 15 min by sending wrong current passwords | User decision V3; the lock is short and the owner can terminate the session from another device after it |
| A password change wipes other devices' unsent records and originals without a warning | User decision V2; stated in spec UC-1.6 |
| A lost device that never contacts the server again is never wiped | Wipe happens on the next request; OS device lock is the protection |
| On web, PDF parsing may not be killable (see §14) | Size cap still applies; the user picked the file |
| Android listener behaviour on vendor firmware; AC-31, AC-35 | Not testable in CI; manual checklist M-1 |

### CI security checks
| Check | Tool |
|---|---|
| Lint (no Dart SAST exists) | `dart analyze --fatal-infos` with `lints/recommended` (all packages); optional `semgrep` generic rules; Android `./gradlew lint` |
| Forbidden code | grep: `badCertificateCallback`, `flutter_hooks`; `test_only_store_imports_raw_db` |
| Dependencies | `osv-scanner` on every `pubspec.lock` and the Gradle lockfile (Gradle dependency locking on); `pdfrx` pinned; Renovate for updates |
| Test fixtures | Luhn check fails on any 13–19 digit number that passes Luhn in `**/fixtures/**` (no real card numbers) |
| Secrets | `gitleaks` |
| Image, CI token scope, release signing | Phase 3 (deploy) |

## 13. Scenarios (tests)

Test levels: **unit** (`server/test/engine`, `packages/*/test`, `app/test`) — each calculation AC has a test `ac<n>_<short>` in `server/test/engine`; **integration** (`server/test/integration`, against `TEST_DATABASE_URL`, database must end with `_test`, cleaned before each test); **e2e** (`server/test/e2e`: in-process server on the test DB + two `SyncEngine`s with `MemoryReplicaStore`); **widget** (`app/test`, `flutter test`; web parts with `--platform chrome`). Test doubles: `FakeClock`, `MemoryReplicaStore`, `FakeNotificationChannel`, `FakePdfReader`; contract tests: `LocalDb` and `MemoryReplicaStore` run the same `ReplicaStore` suite; `PdfiumReader` and `FakePdfReader` the same `PdfReader` suite (desktop `flutter test`). No live tests (no external APIs). Every AC of the spec appears in exactly one line below (level in brackets); security tests are named in §12.

1. Provisional offline view [unit] — `ProvisionalFeed` with an unsent −30, an unsent notification balance, an unsent hold — balance and `untilPayout` as in §4.1 (AC-16).
2. Offline gate [unit] — `SyncEngine.submit(ConfirmPayout)` offline — `ConnectionNeeded`, outbox unchanged (AC-69).
3. Notification capture [widget + integration] — fake channel: re-delivery, reused key with a new time, hold then posted, hidden, unparsable — one / two records, posting merge offered, hidden ignored, unrecognized item (AC-32, AC-33, AC-34, AC-148): `test_redelivery_one_record`, `test_repost_same_text_same_when_one_record`, `test_reused_key_two_purchases_two_records`, `test_code_flagged_notification_not_stored`; server-level `test_hold_update_offered_as_posting_merge` (integration, by `notification_key`).
4. Balance snapshots [unit] — AC-57, AC-72, AC-73, AC-74, AC-124, AC-125 fixtures — expected balances and sources.
5. Discrepancy and late arrival [unit] — AC-127, AC-138, AC-139, AC-142, AC-80 — queue and balances as stated.
6. Can spend [unit] — AC-13, AC-14, AC-15, AC-55, AC-131, AC-137, AC-56 — terms and totals.
7. Forecast [unit] — AC-6, AC-7, AC-8, AC-9, AC-10, AC-12, AC-30, AC-52, AC-53, AC-54, AC-77, AC-128 — F₀…F₁₂, corridor, marks, goal dates.
8. Period membership and marks [unit] — AC-141 (three variants), AC-18, AC-19, AC-79 — marks by occurrence, carry-over once, payment match window.
9. Payout confirmation [integration] — AC-156 (schedule change applies after the next payout), AC-17, AC-20, AC-21, AC-58, AC-59, AC-91, AC-92, AC-93, AC-116, AC-117, AC-129 — one period, frozen snapshot incl. `next_forecast` and goal dates.
10. Plan versions [unit] — AC-23, AC-24, AC-25, AC-76, AC-94, AC-95, AC-96 — history and rejections.
11. Contributions and savings [unit] — AC-22, AC-26, AC-27, AC-81, AC-83, AC-84, AC-85, AC-89, AC-130, AC-146 — fixed and catch-up values, statuses.
12. Transfers and rules [unit] — AC-82, AC-113, AC-126, AC-134 — merged once, rule once, `Unassign` returns the cushion value.
13. Edits, spends and reassignment [unit] — AC-28, AC-29, AC-86, AC-88, AC-112, AC-115, AC-121 — derived values by difference, `covered` recomputed, history.
14. Reserve and hints [unit] — AC-11, AC-60, AC-61, AC-78, AC-90 — replenish, coverage order, hint averages.
15. Initial period [unit] — AC-122, AC-140 — no line, no contributions, no closing list.
16. Import [integration] — AC-38, AC-99 via preview and confirm — preview equals result; same file rejected.
17. Duplicates and holds [unit] — AC-40, AC-75, AC-102, AC-103, AC-123; `holdFor` with a statement posting (account, amount with FX tolerance, ± 3 days) and with a notification posting (key rule).
18. Modules and sharing [integration] — AC-41, AC-42, AC-45, AC-46, AC-65, AC-66, AC-104, AC-108, AC-109, AC-119, AC-133.
19. Offline batch [e2e] — device A sends 5 notification records twice (retry after a dropped response) — 5 transactions; device B's long-poll receives them within 1 min; 31-day gap reports "40 records sent", 2-day gap does not; a record for an account deleted on B fails on A and is discardable (AC-48, AC-135, AC-143).
20. Two devices LWW and paging [e2e] — the same setting changed on A then B — B's value everywhere; language applied on the other device; a new device with `since=0` and 2,500 entities gets 3 pages (AC-51, UC-26).
21. Parallel confirmation [e2e] — two devices send different `ConfirmPayout` for the same expected date concurrently — one payout, one period (the concurrent case of scenario 9).
22. Isolation [integration] — every command type with user B's ids under A's session — `notFound`, nothing changed; reads for A, B, C (B+C a pair) return only own and own-pair rows (AC-2).
23. Sign-in and sessions [integration + widget] — AC-1, AC-3, AC-70, AC-149, AC-151, AC-152, AC-155; temporary session limited to password change and logout; end reasons → `sessionExpired` / `sessionTerminated` (§12 T-S2 tests).
24. Admin CLI [integration] — create, duplicate login, reset, list; output has no financial columns (AC-50, AC-145).
25. Account deletion and export [integration] — AC-67, AC-68, AC-120; export passes `ReplicaCodec`.
26. Exchange and debts [unit] — AC-43, AC-44, AC-105, AC-106, AC-107, AC-132, AC-136.
27. Templates [widget + integration] — AC-39, AC-100, AC-101 (re-run creates only new, unrecognized items resolve), AC-157 (dismissed stays dismissed, replaced → duplicate candidate), `TemplateDraft` strips long literals, regex timeout → unrecognized; privacy of sync payload and statement data (AC-63, AC-64).
28. Container unpack [widget] — made-up password PDF with CSV attachment, `.p7s` valid / tampered, oversized file (AC-36, AC-37, AC-98, AC-154); the same PDF cases on web (`--platform chrome`, `test_web_pdf_password_and_attachment`).
29. Entry and setup screens [widget] — expense with defaults in ≤ 3 taps; tomorrow rejected, closed period warns; empty states; setup resumes at the threshold step; second currency only with the module; savings forms need a savings account; "set aside more than is in the account"; manual entry instead of an unrecognized item; time zone change keeps dates (AC-4, AC-5, AC-49, AC-62, AC-71, AC-87, AC-97, AC-114, AC-118).
30. Localization [widget] — every ARB key exists in `app_en.arb` and `app_ru.arb` (all screens of scenario 20's language rule).
31. Flutter code rules [widget] — `code_rules_test.dart` over `app/lib` — no `flutter_hooks`, no side effects in `initState`/`didChangeDependencies` (D-16).
32. Spec defaults and sign-out [widget + e2e] — sign-out warning, wipe on sign-out and on `sessionTerminated` (incl. `RawInbox` cleared, watched packages emptied, capture stopped), data kept on `sessionExpired` (AC-144, AC-150); restore archived; delete a pot with money; archive rules (AC-47, AC-110, AC-111, AC-147, AC-153).
33. Performance [benchmark, CI report only] — `bench_feed_5_years`: 5 years ≈ 20,000 transactions, `FeedBuilder.build` with one scenario ≤ 300 ms on the server; `test_preview_1000_lines_under_10s` on desktop. Phone timings (feed open ≤ 1 s from cache, 1,000-line preview ≤ 10 s, notification → can spend ≤ 5 s) — manual M-2 on the reference phone.

Manual checklists (per release): M-1 Android device — access not granted / granted without restart (AC-31), revoke → banner and 3-day silence → one system notification (AC-35; not CI-testable: needs the system listener and real time), notification caught with the UI closed. M-2 reference phone — NFR latency timings of scenario 33.

## 14. Out of scope · Open questions

Out of scope: everything in spec §9; deployment, TLS termination, backups, physical layout and CI pipeline — phase 3 (`docs/deploy.md`, Physical diagram).

Open questions: **web PDF spike** (first import phase) — can `pdfrx` (pdfium WASM) run inside the `WorkerParseRunner` worker, including password and attachments? If not, on web the PDF step runs without a timeout and only the 20 MiB / 100 MiB caps apply (residual risk in §12). No other open questions. The forks of round 1 (D-2, D-3, D-11, D-16, residual risks for web token and phone storage, one-file design) and the spec-gap defaults (now in `docs/spec.md`: AC-143…AC-147, UC-12, UC-16, UC-25, UC-27) were decided by the user on 2026-12-08.
