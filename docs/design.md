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
| Screens | All UI (every UC except UC-27), RU/EN; reads the local replica and the cached `FeedView`; sends commands via SyncEngine; starts imports; `SignOut` wipes LocalStore | SyncEngine, LocalStore, NotificationIngest, StatementImport |
| NotificationBridge | Android only, Kotlin: `NotificationListenerService` for chosen packages → durable `RawInbox`; wakes the Dart capture isolate; `SilenceWorker` posts the silence system notification (UC-13) | NotificationIngest, Android system |
| NotificationIngest | Drains `RawInbox`: stores the original (90 days), parses it with the bound template, records `RecordNotification`; `NotificationChannel` (access state, watched packages) | LocalStore, SyncEngine, NotificationBridge |
| StatementImport | Unpacks containers, picks a template, parses CSV/PDF, shows the preview to Screens, submits parsed lines (UC-16); files through `FileAccess` | Screens, LocalStore, SyncEngine |
| SyncEngine (`packages/vektor_sync`) | Outbox flush (exactly once), online commands, sign-in, export, long-poll sync of the replica and `FeedView`; wipe on `sessionTerminated` | LocalStore, HttpApi |
| LocalStore | drift/SQLite per (server, login): replica rows, cached `FeedView`, outbox, original notifications, template samples; the session token lives in `SessionPrefs` (OS secure storage), not here | Screens (streams) |
| **Server (Dart, `server/`)** | | |
| HttpApi | shelf router: auth middleware, `TempPasswordGate`, routes of §4.4, body limits, `CommandCodec` decoding; waits on `RevNotifier`, reads `ChangeLog`, streams `Exporter` | AuthService, CommandService, FeedBuilder, Postgres |
| AuthService | Logins, password change, opaque sessions, throttling, temporary-password expiry, account deletion, auth event log (UC-1, UC-25.7, UC-27) | Postgres |
| CommandService | Executes every `Command`: lock, idempotency, dispatch to handlers (incl. Ingestor, AssignmentService), change log, rev bump (`RevNotifier` wakes HttpApi) | Postgres, FeedBuilder (frozen forecasts), HttpApi (rev event) |
| FeedBuilder | The engine: balances, "can spend", periods, contributions, forecast, hints, warnings, suggestions, scenario layers | Postgres (via StateLoader) |
| AdminCli | `vektor-admin create-user / reset-password / list-users` (UC-27) | AuthService |
| Postgres | All user data | — |
| **External** | | |
| Banking app | Posts notifications on the phone | NotificationBridge |
| Statement file | CSV / PDF / `.p7s` picked by the user | StatementImport |
| Android system | Notification-access settings, system tray (silence notification) | — |

"Talks to" lists exactly the outgoing arrows of the Logical diagram.

## 4. Contracts

### 4.1 `packages/vektor_core` (shared by server, app, vektor_sync; pure Dart)

| Type | Contract |
|---|---|
| `Money` | `Money(int minor, Currency c)`; `+`, `-`, `*(int)`, `divCeil(int n)`, `divFloor(int n)`, `isNegative`; mixing currencies throws `CurrencyMismatch`; a result outside ±(2⁵³ − 1) (exact on the web too) throws `MoneyOutOfRange` (a `RangeError`), division by `n ≤ 0` throws `ArgumentError`. Stored as `bigint` minor units (NFR money precision); in JSON (commands and `jsonb`) `{"minor": 1050, "currency": "EUR"}`. The codec knows only that the currency exists; the handler checks that it is the currency of the account, or the primary one for plan items, else `invalidPayload(field)` |
| `Currency` | `code` (ISO 4217), `minorDigits`; const table `currencies` |
| `LocalDate` | calendar date; `SnapshotMoment(DateTime at, int rank)` — rank 0 = statement day end (`at` = start of D+1 in the user's time zone at recording time), 1 = exact; ordering: by `at`, then `rank`; only when both are equal (spec "exactly equal") the later `recordedAt` wins — spec "Account balance" item 2 |
| `Clock` | `DateTime now()`; `SystemClock`, `FakeClock` (tests). The server reads time only from its `Clock` (never `DateTime.now()` or `DateTime.timestamp()`) |
| `RandomSource` | `List<int> bytes(int n)`, `String uuid()`; `SecureRandomSource` (`Random.secure`), `SeededRandomSource`. Used for tokens, temporary passwords, `CommandId`, `sourceRef`, `DeviceId` and the ids of the rows that the server creates. Production entrypoints construct `SecureRandomSource` and `SystemClock` unconditionally; `SeededRandomSource` and `FakeClock` live only in `package:vektor_core/testing.dart`, which no production library imports (static check, T-E3) |
| `DeviceId` | UUID v4 generated at install, kept in `SessionPrefs` (survives sign-out); device identity for sessions, notification sources and review items; the device name is display-only |
| `Command` (sealed) | `CommandId id` (UUID v4 from the client) + payload; table 4.3. `offlineCapable` is true only for `RecordTransaction`, `RecordBalance`, `RecordNotification`. `CommandCodec.decode(json)` → `Command` is the only way the server builds a command: known type, no unknown fields, enums, per-field limits (names, merchant, `whatFor` ≤ 200 chars; reason ≤ 1,000; `statementLine` ≤ 1,000; template body ≤ 20 KiB), `\|minor\|` ≤ 10¹⁵, lines ≤ 10,000, splits ≤ 20 with different targets, then `PlanItemData.validate` / `TemplateValidator`; failure → 422 `invalidPayload(field)` |
| `Assignment` (sealed) | `Everyday`, `PeopleUnexpected`, `LargeOther`, `EventSpend(itemId)`, `PaymentPaid(itemId, occurrence)`, `OwnTransfer`, `ToSavings(List<Split(target, amount)>)`, `FromGoal(goalId)`, `FromCushion(reason)`, `Debt(recordId)`, `Shared(expenseId)`, `Exchange(exchangeId)`, `Payout(payoutId)`, `OtherIncome`, `Settlement(settlementId)` — the UC-14 list |
| `PlanItemData` (sealed) | `IncomeSchedule(day, accountId)`, `ExpectedIncome(usual, cautious: IncomeValue)` (`IncomeValue` = amount or `rate × hours` with decimal rate and hours; `amount()` rounds half-even to the minor unit, AC-160; in JSON `incomeAmount(value)` or `incomeRate(rate, hours, currency)`, rate and hours are strings such as `"10.25"`: up to 12 digits, up to 6 after the point), `MandatoryPayment(name, amount, frequency, accountId, from?, to?)` (`frequency` = `everyPeriod(day)` / `everyNPeriods(periods 2…120, day)`, counted from `from`, which it requires / `onceAYear(month, day)` / `specificDates(dates)`), `EverydaySpending(amount)`, `YearlyEvent(name, date or month, amount, repeats)` (`month` = the 1st of that month as a date, with the year), `PeopleLine(amount)`, `ReserveAccount(accountId)`, `Goal(name, accountId, kind: byDate/asap, target, date?, contribution?)`, `Cushion(accountId, size, contribution)`, `Priorities(List<PriorityRef>)` (`PriorityRef` = `payments` / `everyday` / `events` / `line` / `cushion` / `goal(itemId)`, UC-6.6); `type` → the kind of the item; `validate()` → `List<FieldError>` (e.g. cautious > usual) |
| `PlanItem` | `PlanItem(id, isArchived, versions: List<PlanVersion(id, kind, effectiveFrom, data?)>)` in the order of creation; `made` (those that are not undone), `versions` (those ever in force), `at(LocalDate)`, `contentFrom(LocalDate)`, `deletedFrom` | The rules of UC-10.3, the same for the server and the app |
| `ItemRef` | `ItemRef(itemId, occurrence: LocalDate?)` — one plan item in one period. The occurrence is set for payments and events (D-14); without it the item is everyday spending, the line or a contribution, and its `item_marks.occurrence` is the start date of the period |
| `DeviationChange` (sealed) | `Skip`, `SetAmount(Money)`, `MoveDate(LocalDate)` (events only; the occurrence keeps the original date as its identity), `ExtraContribution(Money)` (goals and the cushion only) — UC-10.5. A goal gets no more than it missed when the period began; an extra contribution also what was taken out of it since. An item has one deviation in a period, a new one replaces it; `MoveDate` of an event stands beside its amount, and brings a skipped event back |
| `ClosingMark` | `ClosingMark(ItemRef, mark: outside/skipped/carried)`; an open item without one becomes `not_marked`; `outside` is not allowed for a contribution and `carried` for a contribution to a by-date goal (`invalidPayload`), nor for a payment or an event that was carried already — UC-9.2 |
| `ScenarioChange` (sealed) | Each has `from: LocalDate`. `IncomeChange(usual, cautious: IncomeValue)` ("no income" = 0); `ExtraExpense(name, amount, repeat: everyPeriod/once)`; `ContributionChange(target, amount)` (the cushion or an asap goal: a by-date contribution is computed); `PlanAmountChange(itemId, amount)` (payment, event or everyday spending; 0 = without it). Not applicable: its item is deleted or archived, its goal has become by-date, or an every-period `ExtraExpense` has no payout schedule to take the account from |
| `FeedView` | `rev`, `computedFor: LocalDate`, `current: CurrentPeriodView` (`kind?`, `start?` — null until the setup is done; the period ends with `canSpend.nextExpectedPayout`; `balances: List<BalanceView(accountId, available, posted?, source, asOf, holds)>` of the active accounts in the primary currency, `asOf` of a statement is the last second of its day, `holds` is the sum with its sign; `reviewCount`; `everydaySpent?`: the actual everyday spending since the start, null without a period; `everydayLeft?`: the unspent part of the everyday spending, null when none is planned; F₀ = `canSpend.untilPayout` − `everydayLeft`; `payments: List<PaymentView(itemId, occurrence, amount, mark: PaymentMark, transactionId?)>`: the mandatory payments that can be marked now, whatever their mark, by date, with the amount of the plan or of the deviation, not negative; while the payout is late, also those of the month ahead: from `canSpend.nextExpectedPayout` on they belong to the next period; the name comes from the replica: the version of the plan item in force on `occurrence`; `reserve: ReserveView?(accountId, amount, line?, lineLeft, expenses: List<CoveredExpense(transactionId, byLine, byReserve)>)`: what is in the contingency reserve now, the line of this period and what is left of it, and what each expense "for people / unexpected" of this period was covered from, by date; the rest of an expense is not covered and lowers "can spend"; null until the line is set or the reserve has entries; `line` is null in the initial period; `allocation: AllocationView?`: the payout that opened the period against its plan, null in the initial period), `canSpend: CanSpendView`, `payouts: List<PayoutView>` (k = 1…12, empty without a payout schedule or an expected income: `expectedDate`, `income: Corridor(usual, cautious)`, `deductions: List<PayoutDeduction(kind, amount, items)>` by group: payments, everyday, events, line, contributions, negative like the terms of `canSpend`, `freeBalance: Corridor` = Fₖ, `marks: List<PayoutMark>` — `Delayed`, `ShortBy(amount)` on the first shortfall only, of the cautious variant, `GoalReached(goalId, accumulated)` and `CushionFull(accumulated)` on the payout with the last contribution by the usual income), `savings: List<SavingsView>`, `warnings: List<Warning>`, `suggestions: List<Suggestion>`, `hints: HintsView`, `layers: List<ScenarioLayer>` (enabled scenarios). The client skips fields, list items and `type`s it does not know, so an older app can read a newer feed; a computed sum may be above the 10¹⁵ limit of a single amount; a field missing in the JSON decodes to its empty value, so a newer app can read an older server or its own cached feed |
| `AllocationView` | `payout: Money`, `deductions: List<PayoutDeduction>` (the plan of the open period with its deviations, negative; of a payment or an event `spent` is what was paid for it before the payout came, of a contribution `planned` is what it was before its deviation), `extra: Money?` (what the transfers of the period have set aside above the contributions, also for a pot that is gone since: an additional contribution, so it lowers `free`; the contributions stay as they are; null without it), `free: Money` (above 0 "not allocated", below 0 "short by"), `cuts: List<AllocationCut(item: ItemRef, from, to)>`: the offer when the payout is short, nothing changes until the user accepts it; an accepted cut is `SetAmount(to)`. `AllocationView.of(payout, deductions, {order, cushionId?, used, extra?, moved})` is pure and here, so that the dialog of UC-9 counts the same before the confirmation. The cuts go from the end of the order of priorities, of the events the latest first by the day it has now (`moved` has the other days, the `ItemRef` keeps the planned one), then the last id, and add up to exactly what is short. What is used already (spent, set aside) is not cut. Mandatory payments are never offered, wherever they are in the order: when the rest is not enough, the cuts are less than what is short, and the user can change a payment by hand. What is still missing then is −`free` − the sum of (`from` − `to`) of the cuts, the app counts it from these fields. What a payment or an event has got from the money before the payout does not make it short (a payment by the day of its transaction; without one, when it was marked before the payout was confirmed, `item_marks.marked_at`; marked again after it, it is from the new money). The numbers follow the plan as it is now; the snapshot `periods.allocation` stays |
| `Warning` (sealed) | `Silence(deviceId, package, appLabel, days)`, `NotOnTrack(goalId)`, `DuplicatesWaiting(List<reviewItemId>)`, `SetAsideMoreThanBalance(accountId, amount)`, `Undeposited(target, amount)`, `LineNotSet`, `SetAsideByRule(transactionId, target, amount)` — from the moment the rule assigned the transfer (`transaction_history.at`) until the period of that moment closes, or until `Unassign` (UC-6.5); one for each part. "Bank notifications are not being read" is not here: the phone itself knows it from `NotificationChannel.accessGranted` |
| `Suggestion` (sealed) | `PayoutToConfirm(expectedDate, transactionId?)`, `PaymentMatch(itemId, occurrence, transactionId)`, `DelayedPayoutCandidate(transactionId)` ("is this the delayed payout?"). `PayoutToConfirm` comes first and there is one at most, see `PayoutMatcher` |
| `SavingsView` | A goal or the cushion of the plan, also one that starts later; not an archived one. `itemId` (the plan item, also of the cushion), `target: SavingsTarget`, `accountId`, `accumulated` (not below 0), `size` (the amount of the goal or the size of the cushion), `date?` (of a goal by a date), `contribution` (planned for the current period with its deviations; 0 in the initial one), `deposited` (the transfers of the current period), `left` (the undeposited part), `payoutsLeft?` (of a goal by a date, with the payout that opened the period), `forecast: ForecastDates?(usual?, cautious?)` (a missing date = not earlier than in 12 payouts, `computedFor` = the contribution of this period is enough or it is reached already; null = there is no forecast), `shortfall: ContributionShortfall?(payout, left, contribution)` (the first payout with too little for a goal by a date, AC-27), `status: SavingsStatus` (building, notOnTrack, reached, deadlinePassed; of the cushion building, full, recovering). First the cushion, then the goals. `GoalDates(before?, after?)` of `ForecastDates` is `plan_versions.goal_dates` |
| `HintsView` | `everyday: Hint`, `line: Hint`, `cushionSize: Money?` (null = not computed); `Hint(amount: Money?, periods: int)` — amount null = "not enough data" |
| `ScenarioLayer` | `scenarioId`, `name`, `payouts: List<(k, usual, cautious)>` (Fₖ), `goalDates: List<(target, usual?, cautious?)>` (null = not earlier than in 12 payouts), `notApplicable: List<int>` (indexes in the scenario's `changes`) |
| `CanSpendView` | `untilPayout`, `terms: List<CanSpendTerm(kind, amount, items)>` (signed: `untilPayout` is their sum; the kinds are balances, reserve, contributions, payments, events, line, and a group with nothing in it is absent; an item is `(id, amount, occurrence?, planned?, spent?)` with the id of the account or the plan item, the name comes from the replica; `planned` and `spent` are those of an event, of the line and of a contribution (its deposited part) in the current period, `amount` is what is left, not below 0), `nextExpectedPayout?` (null without a schedule), `delayed`, `balanceAsOf?` (the oldest counted balance, only when it is older than 3 days; the app finds it in `current.balances` by the same `oldBalanceAfter` of `vektor_core`, because a balance gets old without a connection too); `perDay(LocalDate today)` → `Money?` (null on the expected payout date and when delayed; floor division) |
| `SyncBatch` | `rev`, `changes: List<Change(entity, id, op: upsert/delete, row)>` (≤ 1,000 per answer of the server), `hasMore`, `feed: FeedView?` (only on the last page; absent until the primary currency and the time zone are set), `feedJson`: the same feed as the server has sent it. A feed of a newer server that this version cannot read is only in `feedJson`, `feed` is then null |
| `DomainError` | `code` + `params`; codes in §8; the client localizes them |
| `ImportLine` | `lineNo, amount, occurredOn, occurredAt?, merchant?, externalId?, statementLine` — the only statement data that leaves the device; unparsed lines, headers and footers never do |
| `StatementKey` | `of(accountId, ImportLine, int occurrence)` → `String`: with a bank id: SHA-256(`"id"` ‖ accountId ‖ externalId); else SHA-256(`"line"` ‖ accountId ‖ date ‖ amount + normalized `statementLine` (lower case, whitespace runs → one space, trimmed) + occurrence (0-based index among lines of the same request with equal date, amount and normalized text, by `lineNo`) — UC-18.1, AC-158 |
| `Shares` | `split(Money amount, ShareSpec spec, payer)` → `(payerShare, otherShare)`: equal / percent → the non-payer's share rounded half-even, payer gets the rest; amounts → checked to sum up (`sharesMismatch`) — AC-159 |
| `Template` (sealed) | No sample texts: samples live only in the client's `template_samples`. `NotificationTemplate(package, amount, expenseIf?, incomeIf?, merchant?, balance?, balanceKind, holdIf?, skipIf?, knownWords)`: `knownWords` are up to 50 words that this bank uses and the app does not know, only the user adds them; the others are regex rules, those of a value have a group with its name, `StatementTemplate(fileType, features, encoding, separator, decimal, dateFormat, columns or pdfRegions → fields, sign, balance)`; `TemplateValidator.validate(t)` → `List<FieldError>` (also rejects unknown keys in the body); `TemplateExport.toPortable(t)` (drops ids, account bindings, samples, `knownWords`) / `fromPortable(json)` throws `TemplateUnreadable` |
| `ProvisionalFeed` | `apply(FeedView, List<PendingRecord>)` → `FeedView`: for each unsent transaction on an everyday primary account, balance and `untilPayout` change by its signed amount; an unsent `RecordBalance` or the `parsed.balance` of an unsent `RecordNotification` replaces the balance and shifts `untilPayout` by the difference; an unsent hold counts like a transaction (it reduces the available balance), and an unsent posting with the same `notificationKey` and amount as an unsent or known hold replaces it instead of adding; forecast rows untouched, so `payouts` lack the unsent records: the page of the first payout then starts from F₁ less its income and deductions, not from `untilPayout`; result marked `provisional` (not in the JSON). `PendingRecord` = `PendingTransaction(accountId, amount, occurredAt, isHold, notificationKey?, replacesKnownHold)` or `PendingBalance(accountId, amount, kind, at, source)`; a notification with a balance is both. In the order of creation. As on the server: a transaction not after `asOf` of the balance changes nothing, nor does a balance older than the one of the server, and to a posted balance the holds are added. The term `balances` and `balanceAsOf` follow, so the breakdown still adds up; the balances of savings accounts change too, `untilPayout` does not. No records: the same feed. A sum out of range throws `MoneyOutOfRange` |

### 4.2 `packages/vektor_sync` (pure Dart; used by the app and by e2e tests)

| Class | Methods | Errors |
|---|---|---|
| `ApiClient` | `login(LoginRequest(login, password, deviceId, deviceName))` → `LoginResult`; `changePassword(current, next)`; `logout()`; `command(Command)` → `CommandResult`; `sync(int since, LocalDate feedFor, Duration wait)` → `SyncBatch`; `previewImport(ImportRequest)` → `ImportPreview`; `export()` → `Stream<List<int>>`; `deleteMe(password)`. One client belongs to one session: `ApiClient(serverUrl, httpClient, {token})` (`serverUrl` is an origin without a path), after `login` a new one is made with the token of `LoginResult(token, user, mustChangePassword)`. `sync` has an optional `abort` future that ends the request at once | `ServerUnavailable`, `SessionExpired`, `SessionTerminated`, `DomainError`. Only an answer that is surely from the server counts: 401, 403 and 422 need their JSON code, a success its exact status and body; anything else (a proxy page, a broken body, a redirect) is `ServerUnavailable`. A sync page with `hasMore` whose `rev` is not above `since` is `ServerUnavailable` too, and so is one with a change whose `op` is unknown or whose row is missing: skipped, it would be lost. A feed that cannot be read does not refuse the page. A 413 is `invalidPayload`, a 429 without a known code is `loginBusy`, a 422 with a code of a newer server is `invalidPayload` |
| `ReplicaStore` (interface; `LocalDb` in app, `MemoryReplicaStore` in tests) | `int get rev`; `applyBatch(SyncBatch)`; `enqueue(Command)`; `List<OutboxEntry> pending()`; `markSent(CommandId, int rev)`; `markFailed(CommandId, DomainError)`; `discard(CommandId)`; `DateTime? lastSyncAt` — the moment of the last `applyBatch`, which the store takes from its `Clock`. All methods return futures, `rev` and `lastSyncAt` are read at once. `applyBatch` is all or nothing, a batch without changes only moves `lastSyncAt`. `pending()` is in creation order, without failed and sent entries; `markSent` gets the `rev` of the answer: a store that shows unsent records keeps the entry until its replica has this `rev`, so the numbers never miss a record nor have it twice; `OutboxEntry(command, failure?)`; a command that is already in the outbox is not added again, a failed one stays failed. A store on a disk keeps `rev` and `lastSyncAt` in memory and resets them in `wipe`; when two browser tabs use one database, a change made by one must reach the values of the other: they never differ from the disk | — |
| `SyncEngine` | `submit(Command)` → `CommandResult` (online only; throws `ConnectionNeeded` without sending while `run()` finds no server — UC-26 step 3; a request that fails on the way throws `ServerUnavailable`: the command may have been applied, so only the same one, with its id, may be sent again); `record(Command)` (offline-capable commands: enqueue, then `flush()` without waiting for it); `flush()` → `FlushReport(sent, failed, wasLongOffline)` — sends in creation order, one at a time, until the outbox is empty, a sign-in is needed or `stop()`; a parallel call joins it; the report of every flush that `stop()` has not ended, also of one started by `record`, goes to the optional `onFlushed` of the constructor; the result of every applied command of the outbox goes to the optional `onSent(command, result)`, also of one that ends after `stop()`; an answer to `run()` ends its pause, so records leave as soon as the server is back (an empty answer before the end of the wait and a new record do not); `run()` / `stop()` — long-poll loop; a second `run()` joins the first; it throws `SessionExpired` or `passwordChangeRequired` and ends, the data stays; `stop()` ends the long-poll and the pauses at once, lets the command being sent finish and completes when the store is no longer used; both can be started again, and a new `run()` starts with `online` = true; a `SessionTerminated` in answer to a request from before `stop()` does not wipe: at sign-out `SignOut` does it; the first request of a run, and the first one after a failure, has `wait` = 0, so the status is right at once; the loop collects the pages until `hasMore` is false and gives them to `applyBatch` as one batch, because a page can end in the middle of a command; if a page fails, nothing is applied and `rev` stays; a batch waits for the answer to the command being sent, because it can have that command in it. Only when that answer is lost, the feed has the record twice until the command is sent again; `SessionTerminated` from any other request → the engine is dead for good: `record` and `submit` throw `SessionTerminated`, `flush` and `run` send nothing; after all work has ended, also an `enqueue` that has begun, comes the `onWipe` callback (U3, §8), once; `retryWipe()` repeats a failed one; the constructor takes `onError(error, stack)`, which gets the errors no caller waits for: of a flush started by `record` and of the wipe; `Stream<SyncStatus> status` (`online` = the last sync request was answered, `dataAsOf` = `lastSyncAt`), every listener gets the current one first | `ConnectionNeeded`, those of `ApiClient` |

### 4.3 Commands (`POST /v1/commands`)

Every command: `{id, type, payload}`; `type` is the class name in lowerCamelCase (`recordTransaction`). Values of the other sealed types of §4.1 carry the same kind of `type` field. `CommandCodec` rejects an unknown field at any depth; reading stored data and the replica (`PlanItemData.fromJson` and the like) skips it, all other checks are the same. So a field added later to a stored type is always optional: an older app reads the data without it. The replica keeps the raw JSON of a row; a row with a `type` or enum value the client does not know is skipped when read and becomes visible after an app update. Known limitation: `RevisePlanItem` from an older app sends `data` without a field it does not know, and the new version loses it; to be solved when the first such field is added. Result: `{rev, result}`. Handler group in brackets. Ids in payloads are checked against the caller's scope; a foreign id is `notFound` (AC-2).

| Command (payload) | UC | Errors |
|---|---|---|
| `UpdateSettings(language?, timeZone?, primaryCurrency?, secondCurrency?, thresholds?, modules?, setupStep?)` [Settings] — an absent field does not change; currencies are ISO codes; `thresholds` = `{primary, second?}`; `modules` = all that are on, of `debts` / `secondCurrency` / `sharedExpenses` / `scenarios`; `setupStep` = `language` / `modules` / `accounts` / `threshold` / `income` / `notifications` / `done`, the later one of the saved and the sent step is kept, an earlier one is no error and the rest of the command counts; `done` opens the initial period, once, on the user's today with the first payout of the schedule from that day on (from the start of the schedule if it is planned for later), and needs the primary currency and the time zone, else `invalidPayload(setupStep)`. The primary currency can be set for the first time at any moment, but not changed once any account (archived too) or plan item (deleted too) exists, the second one once an account in it exists; the second one can be set for the first time at any moment while its module is on, else `secondCurrencyModuleOff`; the two must differ. The primary currency cannot be changed while the user has a pair that is active or broken (UC-22); an invitation does not block it, `AnswerInvitation` compares the currencies again. Changing a currency whose threshold is set needs its new threshold in the same command, else `invalidPayload(thresholds)`. Other refusals: `invalidPayload(primaryCurrency / secondCurrency)`; a threshold in another currency is `invalidPayload(thresholds.primary / thresholds.second)`. A value equal to the stored one is not a change | 2, 21, 24 | `secondCurrencyModuleOff` |
| `CreateAccount(name, type, currencyRole, balance)` → `{accountId}` (the server makes the id; `balance` is stored as an available manual snapshot of this moment; its currency is the one of `currencyRole`, else `invalidPayload(balance)`, also when that currency is not set yet) · `ArchiveAccount(accountId, balanceConfirmed)` (rejects while the account is the payout schedule's, a mandatory payment's or a transfer rule's account → `accountInUse(list)`; nonzero balance without `balanceConfirmed` → `balanceNotZero(amount)`; on success sets `account_id = null` on its `notification_sources`; waiting review items and holds are left as they are) · `DeleteAccount(accountId)` (deletes its balance snapshots too and sets `account_id = null` on its `notification_sources`; deleted and cancelled transactions also count as transactions; then the plan: savings pots, the cushion and the reserve on the account → `accountHasSavings(list)`, the payout schedule and mandatory payments → `accountInUse(list)`, `list` = the ids of the plan items. An item counts with its content of today and with what is planned for later; an archived item, one already deleted and what only an undo would bring back do not count) · `RestoreArchived(kind: account/goal/counterparty, id)` [Accounts] — archive/restore change `status`/`archived_at`, not plan versions; archived goals get no contribution | 2, 25 | `secondCurrencyModuleOff`, `accountHasTransactions`, `accountHasSavings(list)`, `accountInUse(list)`, `balanceNotZero` |
| `RecordTransaction(accountId, amount, occurredAt, intent: everyday/review, assignment?, otherAccountId?, replacesReviewItemId?)` → `{transactionId, otherSideId?}` ★ [Ledger] — `otherSideId` is the other side of the transfer that it became, also by itself: the app says so; the user chooses the kind, not the threshold (AC-138): `everyday` stays everyday whatever the amount, `review` goes to the queue as large, also below the threshold or without one; `assignment` only online (applied atomically, by the rules of `Assign`; if it is refused, nothing is recorded; no rule and no item in the review); `replacesReviewItemId` closes an unrecognized item (UC-14.7, AC-118): it becomes `reviewed`; one that does not wait any more is `alreadyReviewed` and nothing is recorded. `futureDate`: the date of `occurredAt` in the time zone of the user is after today by the clock of the server; up to 5 min after this clock (`maxClockSkew`) it is not an error, also over midnight. A moment later than the clock is stored as the current one, see `Ingestor`. An archived account is `notFound`, one in the second currency while its module is off is `secondCurrencyModuleOff`, an amount in another currency is `invalidPayload(amount)`; the same for `RecordBalance`. A moment is ISO 8601 with an existing date and an offset or `Z`, else `invalidPayload` | 15 | `futureDate`, `zeroAmount`, `alreadyReviewed`, `secondCurrencyModuleOff` |
| `RecordBalance(accountId, amount, kind: available/posted, at)` ★ [Ledger] — a difference at or above the threshold becomes a transaction of the kind `discrepancy` with a review item; a smaller one is not stored, everyday spending is computed from the balances | 15 | `futureDate`, `secondCurrencyModuleOff` |
| `RecordNotification(sourceRef, notificationKey, package, postedAt, parsed?: {amount, isHold, merchant?, balance?, balanceKind})` ★ [Ledger] — `sourceRef` = client UUID v4 of the stored original; `postedAt` = `Notification.when` (see §5 client-only); `notificationKey` = SHA-256 of Android `StatusBarNotification.key` (the raw key never leaves the phone; used for hold → posting, AC-148); the device id and name come from the session (`sessions.device_id`, `device_name`), the name is snapshotted into the review item; `parsed == null` → unrecognized item with `reason` `notParsed`; the client sends no reason; the Ingestor itself looks up the source (user, session device, `package`): `account_id` null → `reason` `unbound` whatever the client sent (UC-12, AC-162); clears `warning_hidden` of the source and moves its `last_notification_at` (UC-13.4), only when the `sourceRef` is new. Result null, never a refusal because of what was found: no source for the app on this device → nothing is recorded (AC-174); an amount of 0, or an amount or a balance not in the currency of the account → `notParsed`; a `postedAt` ahead of the server is the moment it comes. The snapshot has its `transaction_id`. Sent again with the `sourceRef` of a transaction (also a deleted one) → nothing; of a waiting unrecognized item → its `reason` becomes that of the last attempt | 12 | — |
| `ImportStatement(fileName, fileHash, period, lines: List<ImportLine>, balance?, templateId, signatureInvalidAccepted)` [Ledger] | 16 | `fileAlreadyImported(date)` |
| `EditTransaction(transactionId, amount?, date?, time?, accountId?)` · `DeleteTransaction(transactionId, otherSideId?)` [Ledger] — a side of a transfer edits the transfer as a whole; snapshot inclusion and period membership follow from the new values (derived). `date` and `time` (`HH:mm`) are in the time zone of the user; without `time` the clock time stays, a later time of today becomes now. Until phase 58 only a posted transaction entered by hand that is not merged and not in a transfer, and is everyday, waiting, "other large" or "other income": any other is `invalidPayload(payload.transactionId)`; an unknown or deleted one is `notFound`. Before phase 58 only a transfer can be deleted besides those, with all its sides, whatever it was for, when each is posted, entered by hand and not merged: what it has set aside or spent is taken back as by `Unassign`, incl. `savingsUsed`, and its item leaves the review. `otherSideId` is the other side that the user has seen: when the transfer has another one or none, `invalidPayload(payload.otherSideId)`, because the two are joined without the user. The same two transactions entered again (accounts, amount and days) are not joined, unless a transfer rule or an assignment says that they are a transfer, see `TransferMatcher`. The inflow of a confirmed payout is `payoutLinked`. An amount does not change what the user has chosen, everyday or review; "other large" and "other income" do not allow another sign, `invalidPayload(amount)`. The new account must be active, the old one may be archived | 25 | `payoutLinked`, `exchangeNeedsBothAmounts` |
| `Assign(transactionId, Assignment, otherAccountId?, expectStatus?)` (review: `expectStatus: waiting` → second tap gets `alreadyReviewed`, treated as success; also change of assignment. Until phase 43 only `LargeOther` for an expense, `OtherIncome` for an inflow, `OwnTransfer`, `ToSavings`, `FromGoal` and `FromCushion`, another one is `invalidPayload(assignment)`; the transaction is not merged and has none, one of these, `Everyday` or `PaymentPaid`, else `invalidPayload(transactionId)`; a transfer with both sides takes only the last four; `LargeOther` and `OtherIncome` with `expectStatus: waiting`, and `MarkEveryday`, make one that waits an `OwnTransfer`: v0.6.0 and older offer nothing else. The same one again changes nothing. `savingsUsed(list)`, the ids of the plan items, also for `Unassign`: what the old `ToSavings` has put into a goal or the cushion is not there any more, it was spent or moved (what the new one puts there counts), or what the old `FromGoal` / `FromCushion` has taken would go back to one that is not in the plan. So no pot is ever below 0. `closedPeriodsNotRewritten`, also for `Unassign`: the transaction has paid a payment of a closed period. `ToSavings`: the parts add up to the amount, else `splitMismatch`; a goal or a cushion that is not in the plan, is archived or has a planned deletion is `notFound`; the goals and the cushion are on one account, the one that gets the money, and for `FromGoal` / `FromCushion` the one that it leaves, all in the primary currency, else `invalidPayload(assignment)`; a blank reason of `FromCushion` is `reasonRequired`. When the other side is not visible, `OwnTransfer` needs `otherAccountId`, another active account in the same currency, else `invalidPayload(otherAccountId)`, an unknown one is `notFound`; with another assignment it is `invalidPayload(otherAccountId)`) · `Unassign(transactionId, assignment)` (`assignment` is the one that the user sees and undoes: when it is another one by now, `alreadyReviewed`, treated as success; one that waits already is a success. It takes what `Assign` can change, incl. "set aside by rule", else `invalidPayload(transactionId)`: what was decided in the review waits there again whatever its amount, anything else ≥ threshold → item to waiting, below → everyday; a transfer with both sides stays one, see `AssignmentService`; visible in history) · `MarkEveryday(reviewItemId)` (a large transaction or a discrepancy, else `notFound`; one that does not wait any more is `alreadyReviewed`, one with others merged into it `invalidPayload(reviewItemId)`; stored as `Everyday`, which is a decision and not a purpose: the transaction stays in the everyday spending) · `DismissUnrecognized(reviewItemId)` · `ResolveDuplicate(reviewItemId, merge/different)` · `Unmerge(transactionId)` · `ResolveHold(transactionId, cancelled/keep)` (`keep` sets `hold_kept_at`) · `CancelWithdrawal(transactionId)` (takes `FromCushion` off, also `FromGoal`: the money is back, the event `cancel` stays in the history, and the transaction waits in the review whatever its amount; a transfer with both sides stays one, as an `OwnTransfer`. One that waits already is a success, another assignment is `alreadyReviewed`, a merged transaction `invalidPayload(transactionId)`, an unknown one `notFound`) [Review] | 11, 14, 18 | `reasonRequired`, `moduleDisabled`, `splitMismatch` |
| `AddPlanItem(kind, data, effectiveFrom, reason?, opening?)` → `{itemId}` (`opening`: a positive amount in the primary currency that is on the account of a new goal or cushion already, else `invalidPayload(payload.opening)`, also when it is more than the balance of the account less what is set aside there; a server without it refuses the field) · `RevisePlanItem(itemId, data, effectiveFrom, reason)` · `DeletePlanItem(itemId, effectiveFrom, reason, moveTo?)` (`MoveTo{kind: goal/cushion/release, goalId?}` required for a goal with money; `goalId` required for `goal` and ≠ the source, else `moveToRequired`; Cushion, ReserveAccount, PeopleLine are not deletable; without money `moveTo` is ignored, a cushion that is not in the plan is `moveToRequired`, another goal that cannot get money is `notFound`, with an item that is not a goal it is `invalidPayload(moveTo)`; the money moves at once, so with money `effectiveFrom` after today is `invalidPayload(effectiveFrom)`) · `UndoPlanVersion(itemId, versionId)` · `SetDeviation(periodId, ItemRef, DeviationChange, reason?)` [Plan] — `SetDeviation` makes no version. The period is the open one: a closed one is `closedPeriodsNotRewritten`, an unknown one `notFound`. The item is in the open period: a payment that is not marked, an event, the everyday spending, and in a regular period also the line, a goal or the cushion in force, else `invalidPayload(item)`; one of a day before the period is `closedPeriodsNotRewritten`. A payment is found by `PeriodCalendar.isSameOccurrence`. `Skip` and `SetAmount` are for all of these, `MoveDate` only for an event that is not carried over, from the first day of the period on, also to a later period: it is then expected there. `ExtraContribution` gives a part of what is not allocated (`AllocationView.free`), for a goal not more than it still misses, else `invalidPayload(change.amount)`, and adds to the contribution as it is, or to what is set aside already when that is more, so two devices cannot give the same money twice; any other amount is a `SetAmount`. A wrong change for the item is `invalidPayload(change)`. For the other commands: `effectiveFrom` is not before the start of the open period, else `closedPeriodsNotRewritten`; without a period (setup) any date. A blank reason is none. `kind` = `data.type`, and a revision keeps it, else `invalidPayload(kind / data.type)`. Payments, events and goals are lists; of every other kind at most one item is in force on any day: a second one is `invalidPayload(kind)`, a revision that starts an item before the end of the one it has replaced is `invalidPayload(effectiveFrom)`. The account of `data` is an active one in the primary currency, else `notFound`; everyday for the reserve, savings for goals and the cushion, else `invalidPayload(data.accountId)`. An item that is archived, whose creation is undone or that is deleted on `effectiveFrom` or earlier is `notFound`; before the date of its deletion it can still be revised. An undo cancels `versionId` (from the replica), which must be the last version of the item that is not cancelled yet: when two devices undo the same version, the second gets `undoUnavailable` and the version before it stays; that one can be undone after it by its own id. It is also `undoUnavailable` when the version was made before the open period began, when the account of the restored version or of one planned after it is gone, or when the item would again be in force on one day with another item of its kind; also for the creation of a goal or of the cushion that has money. A goal or the cushion without any active savings account is `needsSavingsAccount`. The date of a goal before today is `goalDateInPast`, in a revision only when it changes. Adding a schedule while the open period has no `next_expected_date` sets it, to the first payout from today or from `effectiveFrom` if that is later; a payout on or after the deletion of its schedule does not count (nor at the end of the setup), nor one up to the last confirmed payout, which can have come before its day. A schedule that has started keeps the date: its change, its deletion and their undo do not move it. While a schedule has not started, its change or deletion, and the undo of one that puts its start after today again, find the date again by the same rule from all schedules (null without a payout). So does a change that leaves a schedule in force on no day: its creation is undone, or it is deleted on or before the date of its start. In both cases the date stays when another schedule has started and the date is its payout or is not a payout of the changed one. Before the primary currency and the time zone are set, `AddPlanItem` is `invalidPayload(data)` | 3–6, 10 | `reasonRequired`, `closedPeriodsNotRewritten`, `cautiousAboveUsual`, `goalDateInPast`, `needsSavingsAccount`, `undoUnavailable`, `itemNotDeletable`, `moveToRequired` |
| `ConfirmPayout(expectedDate, amount, actualDate, transactionId?, noPayout, closingMarks: List<ClosingMark>, deviations: List<(ItemRef, DeviationChange)>, surplusTo: Split?)` → `{payoutId}` — one atomic command for the whole UC-9 dialog; the deviations belong to the period it opens, and `surplusTo` is stored as an `ExtraContribution` of that period (both are optional). `noPayout` (optional, false) says that there will be none: `amount` is 0, there is no transaction, else `invalidPayload(amount / transactionId)`, and `actualDate` is `expectedDate`, or the first day of the open period when a very late payout has opened it after that, else `invalidPayload(actualDate)`; the rest is the same. The deviations are as in `SetDeviation`, one after another with the same result, each item once and an event once more with its other day, else `invalidPayload(deviations[i].item)`, without `ExtraContribution`; `surplusTo` comes after them, is not above what they leave free, else `invalidPayload(surplusTo.amount)`, and is added to what is carried over to the same contribution. The payout of `expectedDate` is confirmed once: a repeat, also with another amount or other marks, changes nothing and gets the id of the first one; the app shows what the replica says, and `payouts.command_id` says whose it is. When that payout is 0 now and the command has an amount, it is `alreadyReviewed(expectedDate)`: another device has said "no payout", and an inflow below the threshold would not be asked about later; the payout has to be corrected. `expectedDate` is the `next_expected_date` of the open period, else `invalidPayload(expectedDate)`. `amount` is in the primary currency and without `noPayout` above 0, else `invalidPayload(amount)`; it may differ from the transaction. `actualDate` is not after today (`futureDate`) and not before the first day of the open period (`closedPeriodsNotRewritten`), the same day is allowed: two late payouts can be confirmed on one day. The transaction is an inflow on the account of the schedule in force on `expectedDate`, else `invalidPayload(transactionId)`, without a purpose, `Everyday` or `OtherIncome`, else `alreadyReviewed`, and not before the first day of the open period, else `closedPeriodsNotRewritten`; it becomes `Payout(payoutId)`. Without a transaction no money is recorded: the balances stay as they are. A closing mark is of an item that is open at that moment, see `PeriodClosing`, and there is one for each, else `invalidPayload(closingMarks[i].item)`: when another device has paid it meanwhile, the user sees the new list; an unknown item is `notFound`. The initial period takes none: `invalidPayload(closingMarks)` [Payout] | 9 | `closedPeriodsNotRewritten`, `futureDate`, `alreadyReviewed` (repeat → existing payout) |
| `CorrectPayout(payoutId, amount, reason)` · `ReplacePayoutTransaction(payoutId, transactionId, reason?)` · `AnswerDelayedPayout(transactionId, isPayout)` · `MarkPayment(itemId, occurrence, mark: paid/skipped/outside/unpaid, transactionId?)` (`transactionId` only with `paid`). `occurrence` is found with `isSameOccurrence` (D-20): an older date of the same month is the same payment, and there is one mark. Only a payment of `current.payments`: one before the current period is `closedPeriodsNotRewritten`, another date `invalidPayload(occurrence)`; one of the next period, while the payout is late, can only be `paid` or `unpaid`, else `invalidPayload(mark)`. `unpaid` deletes any mark. `paid` with a transaction assigns `PaymentPaid` to it and takes it out of the queue; `unpaid`, another mark or another transaction undoes this: what waited in the queue waits again, what the user had marked as everyday before stays everyday. The transaction is an expense in the primary currency, of any amount, date and account: an inflow is `invalidPayload(transactionId)`, a side of a transfer or one with another assignment than "everyday" is `alreadyReviewed`. The same mark again changes nothing, and `paid` without a transaction keeps the one that is linked. A payment that was carried to the open period is marked in the same way, with its old date; `unpaid` makes it `carried` again. The first three are about the payout that opened the open period: that of a closed one is `closedPeriodsNotRewritten`, an unknown one `notFound`. They change only the payout and what its transactions were for: no period is opened, `periods.allocation` and the contributions stay, and what is missing or not allocated follows the new amount. When the payout was 0 and gets an amount, by any of the three, the cuts of its `noPayout` (`deviations.cut_from`) are deleted and what they have replaced comes back; what was changed after them, larger amounts and the closing marks stay. Each other amount is an entry of `payouts.history`; the same amount changes nothing. `CorrectPayout` always needs a reason; it moves no money. 0 says that the payout has not come after all: only without a transaction, else `invalidPayload(amount)`; then an inflow is asked about as after `noPayout`. The transaction of `ReplacePayoutTransaction` is checked as in `ConfirmPayout`, but with the first day of the open period; the payout gets its amount, and another one than before needs a reason. A payout without a transaction gets its first one in the same way. The old transaction is again what it was before the payout, and one that waited in the review waits there again; it can be corrected and deleted. `AnswerDelayedPayout` is for an inflow of `PayoutMatcher.delayed`, else `invalidPayload(transactionId)`, or `closedPeriodsNotRewritten` for one before the open period. Yes: the payout gets its amount, without a reason. No: it is `OtherIncome` and is not asked about again until the user undoes that. The same answer again changes nothing; another one, or one about a payout that has an amount by now, is `alreadyReviewed` [Payout] | 4, 9 | `reasonRequired`, `closedPeriodsNotRewritten`, `alreadyReviewed` |
| `SaveTransferRule(ruleId?, toAccountId, fromAccountId?, amount, target)` → `{ruleId}` (without `ruleId` a new one; the same rule again returns the one that is there; another target for the same accounts and amount is `invalidPayload(amount)`; `toAccountId` is the account of the target, else `invalidPayload(toAccountId)`; `fromAccountId` is another one, else `invalidPayload(fromAccountId)`; the amount is above 0 and in the primary currency; what is not there is `notFound`) · `DeleteTransferRule(ruleId)` (what it has set aside stays) · `ArchiveGoal(goalId, moveTo?: MoveTo)` (same rules; another item is `itemNotDeletable`) [Savings] | 6, 25 | `itemNotDeletable` |
| `SaveTemplate(templateId?, template)` → `{templateId}` · `DeleteTemplate(templateId)` (sets `template_id = null` on its `notification_sources`: the apps stay chosen, their notifications go to "unrecognized") · `SaveNotificationSource(package, appLabel, templateId?, accountId?, silenceDays, warningHidden)` (all settings of the app; without a template after `DeleteTemplate`, without an account after `ArchiveAccount`; `silenceDays` 1–365) · `DeleteNotificationSource(package)` (device from the session, U2) (past transactions stay, AC-174) [Templates] | 12, 13, 17 | `templateInvalid(fields)` |
| `SaveCounterparty` · `ArchiveCounterparty` · `RecordDebt(counterpartyId, kind, amount, date, expectedDate?, transactionId? \| accountId?)` · `EditDebtRecord` · `DeleteDebtRecord` [Debts] | 20 | `counterpartyHasBalance` |
| `RecordExchange(from{accountId, amount, transactionId?}, to{…}, date)` [Exchange] | 21 | `exchangeNeedsBothAmounts` |
| `InvitePartner(login)` · `AnswerInvitation(pairId, accept)` (invitee only; inviter → `notFound`; accepting compares the primary currencies again, else `invitationRejected(currency)`, and stores the common one in the pair) · `BreakPair(pairId)` · `SetDefaultShares(pairId, shares)` (either member; new records only) · `RecordSharedExpense(pairId, amount, date, payer, shares, whatFor?, transactionId? \| accountId?)` (shares via `Shares.split`) · `EditSharedExpense` · `DeleteSharedExpense` · `RecordSettlement(pairId, amount, date, transactionId? \| accountId?)` · `EditSettlement` · `DeleteSettlement` [Sharing] — handlers write only `pairs`, `shared_expenses`, `settlements`, `shared_history` and the caller's own transaction (created with `accountId`, unassigned on deletion of its record); `accountId` (the caller's own; here and in `RecordDebt`) creates the transaction in the same database transaction; `transactionId` links only the caller's own transaction and is never replicated to the partner; the partner's effects are computed by FeedBuilder | 22, 23 | `userNotFound`, `invitationRejected(self/linked/currency)`, `sharesMismatch`, `pairBroken` |
| `SaveScenario(id?, name, changes: List<ScenarioChange>)` · `ToggleScenario(id, enabled)` · `DeleteScenario(id)` · `ApplyScenario(id, reason)` [Scenarios] — apply is one transaction: `IncomeChange`, `ContributionChange` and `PlanAmountChange` become plan versions of their items effective `from`; `ExtraExpense` becomes a new `MandatoryPayment` on the payout account (every period, on the day of `from`) or a non-repeating `YearlyEvent` (once); all carry the reason; changes that are not applicable are left out. Then `enabled = false`, the scenario stays in the list. If the `from` of an applicable change is before the start of the current period, nothing is applied | 19 | `reasonRequired`, `closedPeriodsNotRewritten` |
| `TerminateSession(sessionId)` [Sessions] | 1 | — |

★ offline-capable. All other commands need a connection; the client shows "server connection needed" without sending (AC-69, AC-195).

### 4.4 HTTP API (HTTPS via the reverse proxy — `docs/deploy.md` §4; JSON; `Authorization: Bearer <token>`)

| Method | Path | Request | Response | Errors | Auth |
|---|---|---|---|---|---|
| POST | `/v1/auth/login` | `{login, password, deviceId, deviceName}` | `{token, user, mustChangePassword}` | 401 `wrongCredentials`, `temporaryPasswordExpired`; 429 `loginLocked{until}`, `loginBusy` | none |
| POST | `/v1/auth/password` | `{current, next}` | 204; ends all other sessions of the user | 422 `wrongPassword` (throttled like login), `weakPassword{reason}` (§8) | session (allowed while temporary) |
| POST | `/v1/auth/logout` | — | 204 | — | session |
| GET | `/v1/sync?since=&feedFor=&wait=` | — | `SyncBatch` page; `since=0` replays the compacted change log (full replica for a new device); returns at once if `rev > since` or `feedFor` is another day than in the last answer to this session, else after a change or `wait`; every last page, an empty one too, has the feed, unless a sum in it is out of range (§4.5). `feedFor` (`YYYY-MM-DD`, the day of the device) only ends the wait: "today" of the feed is the one in the time zone of the user. Without `feedFor` there is no feed, a wrong one is 422 `invalidPayload(feedFor)`; starts to listen for changes before it reads `rev`, so a commit in between is not missed. `since` and `wait` are required whole numbers ≥ 0, else 422 `invalidPayload(since / wait)`; `wait` is in seconds, more than 25 is cut to 25. `rev` of the answer is the end of the page and the `since` of the next request; without changes it equals `since`. The keys of `row` are the column names of `ReplicaCodec` (`device_id`), moments are ISO 8601 in UTC; a deleted entity has no `row`. The session is checked again after the wait: one that has ended gets 401, not data. One long-poll per session: a new sync request ends the wait of the old one, which is answered at once. The server notices a closed connection only when the wait ends (≤ 25 s). A page can end in the middle of a command: the client shows nothing before the last page | 401 `sessionExpired` / `sessionTerminated`; 422 `invalidPayload` | session |
| POST | `/v1/commands` | `Command` | `CommandResult` | 422 `DomainError`; 403 `passwordChangeRequired` | session |
| POST | `/v1/import/preview` | `ImportRequest` (as `ImportStatement`) | `ImportPreview(lines: new/known/duplicate/hold, total, alreadyImportedAt?)`; the client adds its own unparsed lines | 422 | session |
| GET | `/v1/export` | — | `vektor-export-<date>.json`: `{formatVersion: 1, exportedAt, <one list per entity of UC-25.6, always present>}` (AC-171) | — | session |
| DELETE | `/v1/me` | `{password}` | 204 | 422 `wrongPassword` (throttled like login) | session |
| GET | `/health` | — | `{status: up}` 200 / `{status: down}` 503; PostgreSQL checked with a 2 s timeout, the reason only in the log | — | none |

Body limit: 16 MiB for `/v1/import/preview` and `ImportStatement` (10,000 `ImportLine`s of 1,000 characters are about 10 MB of JSON, S-16h), 1 MiB otherwise. `/v1/commands` therefore reads at most 16 MiB; if the body is over 1 MiB and its `type` is not `importStatement`, the answer is 413 before `CommandCodec.decode`. The bytes are counted as they arrive, not only `Content-Length`; a 413 has no body. An error is `{"code", "params"}` (`params` is `{}` when there are none). `user` in the sign-in answer is `{id, login}`; the settings come with the first sync. `TempPasswordGate` (middleware): a session created with a temporary password may call only `/v1/auth/password` and `/v1/auth/logout`; everything else → 403 `passwordChangeRequired`. `HttpApi` serves the web build from the same origin, no CORS; paths and security headers — `docs/deploy.md` §3.

### 4.5 Server classes (`server/lib/src`)

| Class | Methods | Notes |
|---|---|---|
| `AuthService` | `login(login, password, deviceId, deviceName, {ip})` → `(Session, token)`; `authenticate(token, {ip})` → `AuthContext(userId, sessionId, mustChangePassword, ip?)` or throws `SessionExpired` (row ended with reason `idle`) / `SessionTerminated` (any other end reason, or unknown token — V1); `changePassword(ctx, current, next)`; `logout(ctx)`; `createUser(login)` → temp password, also lifts a lock of the login; `resetPassword(login)` → temp password, also lifts the sign-in lock of the login; `listUsers()` → `List<(login, lastSignInAt)>`; `deleteMe(ctx, password)` (throttled like login; under the user's advisory lock deletes all user rows, turns sessions into tombstones, nulls `pairs.user_*`, deletes `auth_events`) | Throttle per login string (existing or not; the key is its SHA-256) 5 fails → 15 min, shared with current-password checks; stale `login_throttle` rows purged daily (§8); login order: throttle → `verify` (dummy hash for unknown logins) → temporary-password expiry, so a wrong password on an expired temporary password is `wrongCredentials`. Temporary password: 16 chars from `RandomSource` (production `SecureRandomSource`), alphabet index by rejection sampling, expires 72 h after create/reset; token: 32 bytes from `RandomSource`. The failed-attempt count resets after a successful sign-in and when a lock ends (AC-187). `changePassword` checks `PasswordPolicy` and ends the user's other sessions. `AuthLog` writes `auth_events` (user_created, login ok/failed, locked — only the first refusal of each lock, sign-in or password change; wrong current password, password changed, session ended with reason, reset) with login, user id, session id, device, client IP — never passwords or tokens, and no login when no user has it: a password may have been typed there; `loginBusy` and the other refusals are only in the request log; client IP = `X-Forwarded-For` only when the peer address is `VEKTOR_TRUSTED_PROXY`, else the peer address; rows older than 90 days purged daily. A session created with a temporary password ends at `temp_password_expires_at`. Every start or end of a session runs under the user's advisory lock and calls `ChangeLog.record` for `sessions` with a rev bump, so the device list of the other devices follows (UC-1.5); an update of `last_seen_at` does so only when it moves to another day of the user, else it does not bump the rev |
| `PasswordHasher` | `hash(String)` → `String`; `verify(String, String)` → `bool` | argon2id (pointycastle), m = 19 MiB, t = 2, p = 1; runs in `Isolate.run`; at most `maxConcurrentHashes` = 2, a request waits ≤ 2 s for a slot, else 429 `loginBusy` |
| `CommandService` | `execute(AuthContext, Command)` → `CommandResult`; `previewImport(AuthContext, ImportRequest)` → `ImportPreview` | One PG transaction: `pg_advisory_xact_lock(userKey)` (pair commands lock both users in id order) → `applied_commands` lookup (stores `session_id`) → `CommandHandler` from `HandlerRegistry` → `ChangeLog.record` with a new rev for every change → insert `applied_commands` → commit → `RevNotifier.bump`. Preview runs the same `Ingestor` path and rolls back |
| `CommandHandler<C>` (interface) | `handle(ScopedDb, C)` → `Object?` | One class per group of table 4.3; `HandlerRegistry.of(Command)` → `CommandHandler` |
| `ScopedDb` | `ScopedDb(Tx, UserId, {ip})` (`ip` for the sign-in log); `record(entity, id, op)` writes the change and its rev; `isSessionOpen(id)`, `endSession(id, reason, log, at)` (own sessions only, logged through `AuthLog`); `query(sql, params)` (parameters only, never interpolated SQL; `@internal` as documentation only) — called only by named store functions in `store/` that add `user_id` themselves (every upsert has `user_id` in its conflict target); `sql` is a constant string without interpolation (rule `sql_not_constant`); pair rows via `requireMember(pairId)` | Handlers and loaders call store functions, never `query`; rule `scoped_db_query_outside_store` in `tool/code_rules.dart`: any use of `ScopedDb.query` outside `server/lib/src/store/`, any export of `store/db.dart`, or an import of `store/db.dart` outside `server/lib/src/store/`, `server/bin/` and `server/test/`, fails (D-17) |
| `ReplicaCodec` | `encode(entity, row)` → `Map`; `forUser` is added with the pair rows (UC-22) | Per-entity column whitelist used by `ChangeLog.since` and `Exporter`: `users` → login + settings; `sessions` → id, device_id, device_name, created_at, last_seen_at; the ledger and plan tables → all columns except `user_id` and `rev`; a payer's transaction link is omitted for the partner |
| `Ingestor` | `recordTransaction(ScopedDb, Incoming)` → `TransactionId`; `recordSnapshot(ScopedDb, IncomingSnapshot)` | Order (spec UC-18.6): 1 dedupe by `sourceRef` (transactions) or `StatementKey` (statement lines; unique per user in `transactions.statement_key`); a parsed `RecordNotification` whose `sourceRef` matches an unrecognized review item creates the transaction and resolves the item (re-run, UC-17.6); a dismissed item is not revived (no transaction); an item replaced by a manual entry goes on to the duplicate check → 2 hold/posting match and 3 duplicate candidate (`DuplicateMatcher`): a match creates a review item and supersedes the large check (the new side is not counted until decided) → 4 `TransferMatcher` + 5 `TransferRules` → 6 threshold on the resulting (merged) event: with a savings account and ≥ threshold one item for both sides, any other pair is `OwnTransfer`. The second side of a transfer with one takes its assignment, no rule and no item. The second side of a transfer that a rule has set aside chooses the rule again: one that names the account of the debit replaces one for any account, unless that money is spent already (`savingsUsed`); what the user has assigned stays. A rule is applied once: not to a pair whose `ToSavings` was cancelled, and not while its goal is gone or on another account. An expense that was called everyday in the review is not a side for a rule: another one of the same amount is looked for → 7 `DiscrepancyResolver.lateArrival` reduces a phantom; the late transaction itself keeps its own classification from step 6 (AC-138, AC-142). A snapshot that becomes freshest → `DiscrepancyResolver.compare` (item 7). Step 6: an entry by hand has the kind the user chose; without a threshold every other transaction is everyday and no difference is an unknown one. A moment after the clock of the server becomes the current one, or 1 µs after the last exact balance of the account if that is not earlier: with the clock of a phone ahead, a batch keeps its order (a balance of 1,000, then −50 → 950; −50, then a balance of 950 → 950) |
| `TransferMatcher` | `pair(UserState, Transaction t, {String? otherAccountId, apart, withoutEveryday})` → `Transaction?` | Opposite side on another own active account, same amount, ± 3 d; also the only side of an existing transfer, if that does not wait for another account (`transfers.other_account`). With `otherAccountId` only on that account. `Ingestor` passes in `apart` the accounts and days of the other sides of deleted transfers with a side like this one (account, amount, day): these stay two transactions, the user has seen that they were joined. That does not hold for a transaction that is one side of a transfer already, by a rule or by the user: it takes its other side. And when a rule fits a side alone, `Ingestor` looks on the account of the rule for the side that was kept apart and makes one transfer of both, or applies no rule when the one of that side was cancelled: one pair is never set aside twice, in any order of the entries. An expense that was kept apart and that the user calls everyday, in the entry or in the review, is stronger than a rule: no rule takes it, it is not joined, and the inflow that fits a rule for any account is set aside alone, once. A first pair, which the user has not taken apart, is still joined whatever the entry says: there "everyday" is chosen beforehand. Everyday in the review is an answer of the user, so it is stronger than a rule for a first pair too: the expense stays, and only an inflow that fits a rule for any account is set aside. Without a rule such a pair is joined. Not a transaction that the user assigned ("everyday" is no obstacle) and not an unknown one of a balance. Of several matches, here and in `DuplicateMatcher`: the nearest amount, the nearest day, the earlier day, the smaller id |
| `TransferRules` | `match(List<TransferRule>, {Transaction? debit, Transaction? credit})` → `TransferRule?` | Exact amount; source account optional (UC-6.5). A rule with a source needs the debit to be known; a debit alone fits only such a rule, and none when the rules lead to several accounts. A rule with a source goes first, then the first of the list |
| `DuplicateMatcher` | `candidate(UserState, Transaction t)` → `Transaction?`; `holdFor(UserState, Transaction posting)` → `Transaction?` | Other source, ± 3 d, 10 % for notification vs statement (both bounds inclusive, dates in the account's time zone); also a statement line of another import with the same account, date and amount but another `StatementKey` (re-issued statement); skips `dismissed_pairs`, an unknown transaction of a balance, and a transaction that is merged with or waits with another record of the same source (and import): two equal lines go to two purchases; `holdFor`: a statement posting matches a hold by account, amount (10 % FX tolerance) and ± 3 days; a notification posting matches by `package` + `notification_key` + amount (UC-18.3) |
| `DiscrepancyResolver` | `compare(UserState, BalanceSnapshot s)` → `Money?` (null when `s` is not the freshest); `lateArrival(UserState, Transaction t)` → `Transaction?` | Spec "Account balance" item 7. The state is the one before `s` or `t`. `t` is a part of the difference of the earliest snapshot, by moment, with `t` in it (of equal moments the one recorded first), so only its unknown transaction is reduced. Example: a balance of 1,000 at 12:00 without a difference, 700 at 14:00 with an unknown expense of 300; a late expense of 300 from 10:00 was already in the 1,000, so the unknown 300 stays in the queue, and the balance stays 700. This does not depend on which of the two balances arrived first. Known limitations: (1) nothing is compared again, so an order in which the expense arrives before the 1,000 gives another queue, with the same balance of 700: 700, expense, 1,000 or expense, 700, 1,000 → empty; expense, 1,000, 700 → +300 and −300; (2) a late expense larger than the unknown one reduces it to 0, and the rest is not queued (spec: not below 0); (3) a typo in a balance and its correction give two items, for example −300 and +300 |
| `AssignmentService` | `choose(ScopedDb, txId, Assignment, {otherAccountId?})` (checks what the user has chosen); `assign(ScopedDb, txId, Assignment)`; `setTransfer`, `attach` (for `Ingestor`); `unassign(ScopedDb, txId)`; `cancelWithdrawal(ScopedDb, txId)`; `undoPayment(ScopedDb, txId)` | The only way to change an assignment, also for `MarkPayment`. A transaction that stops being `PaymentPaid` takes the mark of its payment off. `undoPayment` is for a payment that is not paid any more: the assignment before it, which is none or `Everyday`, comes back. Unassign: a merged transfer returns to `OwnTransfer` (history), never everyday, or waits again if the user had decided about it in the review; a single unpaired side ≥ threshold returns to the queue (a review item is created if none existed, e.g. rule-assigned), below threshold → everyday. Reverts the old assignment's side records, applies the new one, writes `transaction_history` (UC-14.5, UC-25 table). The assignment lives on `transfers` if the transaction is part of one, else on `transactions`. `OwnTransfer`, `ToSavings`, `FromGoal` and `FromCushion` of a transaction without a pair make a transfer with one side: a side that is there already joins at once (an `OwnTransfer` does not replace what the side that is there was for, so the order does not matter), a later one when it comes, and the accumulated amount does not change. Another assignment takes such a transfer apart. Spend above accumulated (UC-11): `FromGoal`/`FromCushion` stores `covered` = min(amount, accumulated without this transaction and without undone spends at the end of its day, accumulated now) in a `savings_events` row, frozen; the rest counts as a large expense; one that has covered nothing is undone without an event, also when its goal is gone; only an edit of this transaction recomputes `covered` (with history). A withdrawal also stores `recovery_date`: the first payout after which the cushion is full again, by the forecast of that moment; null when it is full still, or not within the forecast |
| `StateLoader` | `load(ScopedDb, {CurrencyRole role = primary})` → `UserState?` (null until the currency of `role` and the time zone are set) | Immutable aggregate of all the user's rows (+ rows of their pairs), one query for each table; accounts of `role` only: the feed is in the primary currency, `Ingestor` loads the currency of the account |
| `FeedBuilder` | `feedFor(ScopedDb, DateTime now)` → `FeedView?` (loads via `StateLoader`, cached; null as in `StateLoader`); `build(UserState, DateTime now)` → `FeedView` (pure; used by tests and by `CommandService` inside a transaction) | Uses `PlanResolver`, `PeriodCalendar`, `BalanceCalculator`, `EverydaySpending`, `SavingsLedger`, `ContributionPolicy`, `CanSpendCalculator`, `Forecaster`, `Hints`; cache `(userId, rev, today)`, 64 entries; an entry ends when a balance becomes older than 3 days, and nothing is cached in a transaction with changes: it can be rolled back. A sum beyond ±(2^53 − 1) is a `MoneyOutOfRange` of `Money`: `/v1/sync` logs it and answers without `feed`, so the changes still arrive; any other error is a 500. Not drawn: `PlanResolver.planAt(UserState, LocalDate)` → `Plan` (skips archived items); `EverydaySpending.actual(UserState, PeriodRef)` → `Money`; `SavingsLedger.reserve(UserState, LocalDate today)` → `ReserveView?`, `accumulated(UserState, SavingsTarget, {LocalDate? before})` → `Money` (the splits of the transfers and the events with their signs, not below 0), `reserve` and `pots` take `{LocalDate? before}` too, for the end of a period; `pots(UserState, LocalDate today)` → `List<SavingsPot>`, `status(UserState, SavingsPot, ContributionShortfall?)`, `aboveBalance(UserState, List<SavingsView>, ReserveView?)`; `YearlyEvents.between(UserState, LocalDate from, LocalDate to)` → `List<CanSpendItem>` (an expense names the event, not the year: it is for the nearest date of a repeating one, the earlier of two equally near); `Hints.compute(UserState, LocalDate today)` → `HintsView` (`cushionSize`: 3 × (everyday + the line) and a quarter of the mandatory payments of the next 12 whole months, whatever their frequency, rounded up; everyday and the line: the average of the last 6 closed regular periods, half to even; the everyday one can be negative after refunds; that of the line has no amount when none of them has an expense "for people / unexpected"). `LineNotSet` is in `warnings` when there is a forecast and no line in it |
| `BalanceCalculator` | `current(UserState, accountId)` → `AccountBalance?(available, posted?, source, asOf, holds)`; `calculatedAt(…, SnapshotMoment, {importId})` → `Money?`; null without a snapshot (`importId` comes with the import). A transaction with `discrepancy_of_snapshot` has the moment of that snapshot, whatever its `occurred_at`: it is included in this snapshot and in every later one | Spec "Account balance" items 1–7 |
| `PeriodClosing` | `PeriodClosing(UserState, PayoutDates)`: `openItems()` → `List<OpenItem(ref, amount, canBeCarried, carriedFrom?)>`, `reserve`, `missedGoals()`, `firstOfNext` | What the payout leaves in the period it closes. The payments and events are divided by the earlier of the two dates of the payout, the transfers and expenses by the actual one, whenever they were recorded; the plan is that of the day before the earlier date. Open are the payments without a mark, the events without an expense, the undeposited contributions, and what was carried to this period and is not settled. `missedGoals`: goals by a date whose date is before the expected date of this payout and not before that of the one that opened the period, with too little at its end: each gets one `deadline_passed` event |
| `PayoutMatcher` | `suggestion(UserState, LocalDate today)` → `PayoutToConfirm?`; `delayed(UserState)` → `List<Transaction>`; `accountOf(UserState, LocalDate expected)` | UC-9: before the payday an inflow of the open period on the account of the schedule that waits in the review as large or as a difference of a balance, so a small refund does not ask for a confirmation; of several the nearest to the payday. From the payday on the largest inflow there without an assignment, also a small one, that came at most 3 days before the expected date or later, or none: an older one would open the period in the past. When none came in these days, the one that was offered before the payday stays, up to 7 days before it. Once the user has said what it was, it is not offered; only while the payout of the open period is 0 an inflow that is `OtherIncome` counts from the payday on as one without an assignment, after a large one that waits in the review: "it is not the delayed one" does not say that it is not the next one. `delayed`: while the payout of the open period is 0, the inflows of this period on the account of that payout that wait in the review as large or as a difference of a balance and are in no transfer, by date, of one day the largest first. Each is a `DelayedPayoutCandidate`; until the next payday none of them is offered as the next payout, from then on the one of `PayoutToConfirm` is not asked about |
| `PeriodCalendar` | `firstExpected(schedule, from)`; `firstPayout(Iterable<PlanItem> items, today)` → `LocalDate?` (of a user who had no schedule); `expectedDates(items, from, count)` (`from` is the next payout and keeps its date; each later one follows the schedule in force on its date, one a month; fewer when the schedule ends); `countPayouts(items, next, {from, to})` → `int` (the same payouts, for the contributions of a goal, however far its date is); `periodOf(UserState, LocalDate)`; `occurrences(item, from, to)` (without `to`; the version in force on a date gives its amount; one date a month when the day of a payment changes — D-20); `belongsToNew(itemDate, payout)`; `isSameOccurrence(item, a, b)`; `carried(UserState)` (the payments and events that were carried to the open period); `eventDates(UserState, item, from, to)` (a moved event is there by its new day and keeps its planned date); `changeOf(UserState, item, date)`, `deviationOf(UserState, itemId)`; `isFrom(UserState, ItemRef, date)` (by the day that the item has now) | "Belonging to a period". Calendar of the user: `TimeZone` (package `timezone`) |
| `CanSpendCalculator` | `compute(UserState, DateTime now)` → `CanSpendView`; `markablePayments(UserState, LocalDate today)` → `List<PaymentView>` | UC-8. A payment has the amount of the version in force on its date; without a payout schedule the payments and events of the month ahead are subtracted |
| `Forecaster` | `everydayLeft(UserState, LocalDate today)` → `Money?`; `forecast(UserState, CanSpendView, Money? everydayLeft, LocalDate today)` → `(List<PayoutView>, List<SavingsView>)`; `allocation(UserState, LocalDate today)` → `List<PayoutDeduction>` (the plan of the open period, also what is paid or set aside already; the amounts are negative as in the forecast); `allocationView(UserState, LocalDate today)` → `AllocationView?`; `{Scenario?}` comes with its phase | UC-7 F₀…F₁₂, goal dates. The income, everyday spending and other amounts of a period are those in force on the expected date of its payout, or today when that date has passed and the payout is not confirmed (UC-3); a payment has that of its own date; a payment already marked does not count again, nor does what is already spent on an event. The current period has the everyday amount and the line in force today, or on the day before the payout when that is not confirmed yet. A period without a payout after it takes a month. Fₖ is without the whole contributions of the plan in both variants. The dates of the goals and of the cushion come from the money: in each variant what is free after the payout before and the income go to the plan items in the order of priorities, and a contribution is made only as far as there is money for it, so a cautious date can be later. "Not on track" looks at the cautious income of each payout alone, without what is free before it (AC-27). What is not in the order of priorities comes after it, in the order payments, everyday, events, line, cushion, goals by id |
| `PaymentMatcher` | `suggestions(UserState, CanSpendView, LocalDate today)` → `List<PaymentMatch>` | UC-4.3: an expense on the account of the payment, without an assignment or "everyday" and not in a transfer (an unknown one of a balance too: UC-18 offers to merge its late record), within 5 % of its amount and ± 3 days, for the payments in "can spend", for those marked as paid without a transaction, and while the payout is late for those after it. One for each payment and each transaction: the nearest amount first, then the nearest day |
| `ContributionPolicy` | `byDate(target, accumulated, remainingPayouts)` → `Money` (`divCeil`, clamp 0…missing); `asap(contribution, missing)` | UC-6. The contribution of a goal by a date is the one in `periods.allocation`: a spend, a balance, a late transfer or another amount or date of the goal changes only the next period; a goal that was added within the period is not there and is computed. Any other contribution of the open period is counted from what was accumulated before its first day, so nothing within the period changes it; a transfer is of the day of its debit, when that is visible. "Deadline passed" follows from the dates: the payout that opened a regular period is expected after the date of the goal. "Set aside more than is in the account" does not count a transfer of which only the debit is visible and that is not older than the day of the balance: the account does not show it yet |
| `RevNotifier` | `bump(userId, rev)`; `wait(userId, since, timeout, ended)` → `Future<void>`; `close()` | In-process Observer; single server instance. `wait` completes with a `rev` above `since`, after `timeout`, when the future `ended` completes (a new request of the same session) or with `close`, called on SIGTERM so that the waiting requests are answered. `bump` comes after the commit; `wait` listens from the moment it is called, and the caller reads `rev` from the database only after that |
| `ChangeLog` | `record(Tx, List<UserId>, entity, id, op)`; `since(ScopedDb, rev, limit)` → `SyncBatch` | Pair rows are logged for both members. `record` raises the rev itself: every change has its own, so a page can end at any of them. Compacted: `record` deletes older entries of the same (user, entity, id), so the log holds one entry per live entity or tombstone and `since=0` is a full replica. The session check, the page, `hasMore` and the rows are read in one read-only `REPEATABLE READ` transaction (`Db.snapshot`), so an answer is one state of the database; no transaction or connection is held during the wait |
| `Exporter` | `export(ScopedDb)` → JSON stream | All UC-25.6 entities through `ReplicaCodec`; no originals exist server-side |
| `AdminCli` | `run(List<String> args)` → exit code | Calls `AuthService.createUser / resetPassword / listUsers`; prints only logins, dates and generated temporary passwords |

Logging: request log = method, path, status, ms, user id; never bodies or `Authorization`. Errors log the exception type and a code, never PG `detail`; `DATABASE_URL` is printed with the password redacted.

### 4.6 Client classes (`app/lib/src`)

| Class | Methods | Notes |
|---|---|---|
| `LocalDb` (drift, implements `ReplicaStore`) | replica tables mirroring §5, `feed_cache`, `outbox`, `original_notifications`, `template_samples`; `saveOriginal(OriginalNotification)`; `watchFeed()`, `watchRows(table, read)`, … streams; `countUnsent()`; `watchRefused()`; `watchLastAccount()`, `saveLastAccount(accountId)`; `wipe()`; static `checkStorage()`, `deleteUnopened(serverUrl, login)` | One file per `sha256(serverUrl + "\n" + login)`. `rev` and `lastSyncAt` are kept in memory and change only in `applyBatch` and `wipe()`; `applyBatch` compares `rev` with the file, so two browser tabs never move it back. `applyBatch` writes `feedJson` to `feed_cache` in the same transaction, also when this version cannot read it: the changes are applied, the app asks for an update instead of showing old numbers, and the updated app reads the saved feed. A batch without a feed empties `feed_cache`, because the old numbers are not those of the new `rev`; a batch older than the file changes neither. `watchFeed()` gives `CachedFeed(feed, unsent)`: the JSON of the feed and the commands it does not have yet, without the refused ones, from one query. An entry leaves the outbox in the transaction that writes a feed with its `sent_rev`. `wipe()` empties every table of the file in one transaction, also those of a newer app version, then runs `VACUUM` and deletes the file; it fails only when data can still be on the disk, and can then be repeated. On the web the emptied database stays, because the browser cannot delete it while another tab has it open. A browser that has no lasting storage (neither OPFS nor IndexedDB) gets `NoStorage` from `LocalDb.open`, not a database in memory: at the start with a saved session; at the sign-in `checkStorage()` finds it before the password is sent. An outbox entry that this version cannot read is kept and left out of `pending()`; `countUnsent()` counts it, and the failed ones too. `deleteUnopened` deletes the file of a user whose database cannot be opened. Android: opened through one drift isolate registered in `IsolateNameServer` as `vektor_db`, shared by the UI and capture engines; web: drift's own web worker, one engine. iOS: its directory and the one of the preferences marked `NSURLIsExcludedFromBackupKey` at each start. App update: `applyBatch` skips entities it does not know; when the drift schema version grows, new tables are added and `rev` = 0, so the next sync is a full replica. Until then the old replica and `feed_cache` stay, so the app can be used without a connection right after an update; a batch applied at `rev` 0 replaces the whole replica, also rows that the server no longer has; `outbox`, `original_notifications` and `template_samples` are migrated, never dropped. Each new or changed replica table raises the version |
| `SessionPrefs` | `token`, `serverUrl`, `login`, `deviceId`, `mustChangePassword` (read); `saveSession({serverUrl, login, token, mustChangePassword})`; `savePasswordChangeNeeded()`; `savePasswordChanged()`; `saveSignIn({serverUrl, login})`; `clearToken()` | `flutter_secure_storage` (Keychain / Keystore / libsecret; browser storage on web); without a keyring (Linux) the token is kept in memory for this run only, never in a file. The token is saved with a random id of its session, and the same id is in the plain file; without equal ids the token is not used. The id is removed before anything else changes, and written back last, so a token that the keyring refuses to delete or replace is dead after a restart, and never goes to another server. A `deviceId` that cannot be read is created again. iOS: readable on this device only; macOS: the login Keychain, because the data protection Keychain needs a paid developer signature. `serverUrl` is `https` and an origin only: an address with a path, a query, a login or a port outside 1–65535 is refused; a domain in other letters than ASCII is entered in its `xn--` form. `serverUrl`, `login`, `deviceId` and `mustChangePassword` (not secret) go to a plain preferences file. `mustChangePassword`: a restart without a connection asks for the new password too (AC-149). `deviceId` survives sign-out. The token is never written to `LocalDb`, outbox or logs; `serverUrl` + `login` prefill sign-in (AC-70); `saveSignIn` keeps them after a sign-in that found no server, and only then: after a refusal a password typed into the wrong field would stay on the device. On the web the address is the origin of the page and is not asked for |
| `ThemeSetting` | `value` (`ThemeMode`), a `ValueNotifier`; `read()`; `choose(mode)` | The theme of this installation: the key `theme` (`system` / `light` / `dark`) in the plain preferences file of `SessionPrefs`. It is not personal, so a sign-out and the end of a session keep it (the wipe of T-I9 is about the data of the user). Read once in `main()`, so the first frame has it, and held by `AppScope`. A missing or unknown value or a broken file is the theme of the system; when it cannot be saved, it is used for this run |
| `Auth` | `state`, `states` (`AuthState`: `StartFailed`, `SignedOut`, `PasswordChangeNeeded`, `SignedIn`, `SignOutStopped`, `SigningOut`, `WipeFailed`); `open()`; `signIn({serverUrl, login, password, deviceName})`; `changePassword(current, next)`; `signOut({confirmedUnsent})`; `staySignedIn()`; `pause()` / `resume()` | One for the app, made in `main()`. Opens, syncs and closes the data of one user at a time; `SignedIn` and `PasswordChangeNeeded` hold the `Session`: `LocalDb`, `SyncEngine`, the stream of devices, `endSession(sessionId)`, and `data` (`UserData`). The call that has set `SigningOut` is the only one that leaves it: a second sign-out, or the end of the session found by another request, changes nothing meanwhile. A token without a readable address or login → `SignedOut`. The state decides which screen the app shows, a new one closes the screens above it. While a session is open, also in `PasswordChangeNeeded` and `SignOutStopped`, the app is in the language of the account. A language chosen in the setup changes its own screen, and those opened from it, at once; it is saved with the step, else forgotten with the screen. In the settings a tap changes and saves it at once: `UpdateSettings(language)`; when that fails, the saved language is shown again with the refusal, and a repeat after a lost answer sends the same command id. `run()` that ends with `SessionExpired` → `SignedOut`, the data stays; `passwordChangeRequired` → `PasswordChangeNeeded`; a start with `mustChangePassword`, and `staySignedIn()` back to that screen, ask the server once: a success opens the app, 403 or no connection leaves the screen as it is; an error of the store → `StartFailed`. A second sign-in from the same device keeps both sessions, the list shows one row for each `deviceId` |
| `UserData` | `settings`, `accounts`, `feed`, `balances`, `lastAccount`, `refused`, `planItems`, `planHistory`, `periods`, `reserveEntries`, `transactions`, `transactionChanges`, `savingsEvents`, `transferRules`, `transfers`, `reviewItems` (streams); `sentAfterLongOffline`, `addSent(FlushReport)`; `confirmedPayment`; `joined`, `addResult(Command, CommandResult)`, `hideJoined(id)`; `takeBack(CommandId, SetAsideByRule)`, `takenBack`, `hideTakenBack()`; `now()`; `newCommandId()`; `entryAccount()`; `submit(Command)`; `record(Command)`; `discard(CommandId)` | What the feed, the entry, the setup, the accounts and the settings read and send. `record` is `SyncEngine.record`; the account of a transaction is saved as `lastAccount`, the default of the next one on this device. `entryAccount` is that default, else the first everyday account; it is read once, by the handler that opens the entry, so a shown account does not change by itself. `transactions` has those that count, the last one first: without deleted, cancelled and merged ones and without explained discrepancies; `transactionChanges` is "was → became" of the edited ones. `refused` is the failed outbox entries with their reasons, until `discard`. `sentAfterLongOffline` counts what was sent by the flushes with `wasLongOffline`, for "N records sent"; it is only in memory and 0 again after `Auth.pause()` and after a new `record`. `confirmedPayment` is the last `MarkPayment` with a `transactionId`, for its "Undo" in the feed; also only in memory, and null after `Auth.pause()` and when another `record` or `submit` starts, but not its own undo. `joined` are the transactions entered on this device, without an assignment, that came back with an `otherSideId`; only in memory, until the user opens or hides the message, so a next entry does not hide it. `takeBack` is the `Unassign` of what a rule has set aside; `takenBack` is the last one, for the block that says where the money is now; only in memory, null after `Auth.pause()`. `feed` is `(view: FeedView?, isUnreadable, hasUnsent)`: without a `view` the server could not compute it, or, with `isUnreadable`, the saved one is of a newer version than the app; the feed and the breakdown then show no number, but why. The `view` has the unsent records in it (`ProvisionalFeed`); without one they wait in the outbox and are sent as usual. `submit` is `SyncEngine.submit` and then waits until the replica has the `rev` of the result; without a connection, or after 10 s, it throws `ServerUnavailable`, and the same command can be sent again; `DeleteAccount`, `DeleteTransaction`, `DeletePlanItem` or `DeleteTransferRule` with `notFound` counts as done, `MarkEveryday`, `Unassign` and `Assign` with `expectStatus` also with `alreadyReviewed`. Balances are only those of `feed`. `planItems` are the items with their versions (`PlanItem`, `PlanVersion` of `vektor_core`), read by the same rules as on the server; a version of a kind that the app does not know is left out. `planHistory` has the same versions with their reason, what was before and the moment, the last one first; an undo is offered for the last version of an item that is not undone and was made after the last `closedAt` of `periods`. `reserveEntries` are the entries of the contingency reserve, the last one first. The payout day and the income are set up on one screen: `AddPlanItem` for each, in the setup then `UpdateSettings(setupStep: done)`; after a failure only what is not saved yet is sent. While `Settings.openStep` is not `done`, a signed-in user sees the setup at that step: the saved `setupStep`, but never past a step whose currency, time zone or threshold is missing. "Back" (the arrow, the back button of the system, Esc) shows the step before with its saved values and sends nothing; it does nothing while a step is being saved. An earlier step is saved without `setupStep`, so an interrupted setup always goes on at the last step that was reached. Another primary currency asks for its threshold in the same command when one is saved. After a lost answer the same command id is sent again; the fields of a new account are locked until then, because other values would be another account, and leaving the form asks first. A busy server, a lock or a missing connection does not end this. The refusal for a missing connection goes away when the connection is back. An account can be deleted in the setup too, with the same question as in "Accounts". Once there is an account, the setup shows the main currency as fixed, like the settings. The list of currencies has the names of CLDR 48 in both languages (`currency_names.dart`, a search finds both); first come the currency whose code starts with the region of the device (ISO 4217), EUR and USD, then the rest by name. The list of time zones starts with the chosen one and the one of the device |
| `SignOut` | `run({required bool confirmedUnsent, bool Function()? start})`; `wipeAfterTermination()` | With unsent records and without `confirmedUnsent` throws `UnsentRecords(count)`, count null when it is not known, and changes nothing. Then `start` (the state becomes `SigningOut`: from here on nothing records or sends; false: another sign-out or the server was first) → `SyncEngine.stop()` → counts again; a record made meanwhile → `SignOutStopped(count)` with the same warning, nothing is sent until the answer (`staySignedIn()` or a confirmed sign-out); if the session has ended by then, it is closed as ended → `ApiClient.logout()` → `LocalDb.wipe()` (deletes the file incl. originals, outbox, samples) → Android: `NotificationChannel.setWatchedPackages([])`, silence config emptied, `RawInbox` cleared, capture engine stopped → clear `token`. A logout that fails (no connection) does not stop the rest: the session stays on the server without its token until it is terminated in the device list or idle for 90 days. A wipe that fails → `WipeFailed` with "Try again", the token is kept until the data is gone. `SessionTerminated` (401 from another device's termination or an admin reset) → same wipe without logout. `SessionExpired` (90-day idle) keeps the data |
| `NotificationChannel` | `Stream<void> caught` (something waits for `drain()`; one listener, a call from before it is kept); `Stream<RawNotification> drain()` — `RawNotification(package, key, text, postedAt)`, the oldest first, one by one: each is deleted from `RawInbox` when the next one is asked for, so the one that was being handled when the process died comes again; `bool isAccessGranted()`; `Stream<bool> accessGranted` (now, and re-checked on resume); `openAccessSettings()`; `List<AppInfo> listApps()` — `AppInfo(package, appLabel)` of every other app with a launcher icon, by name; `setWatchedPackages(List<String>)` (deletes what was caught from a package that is not in the list; an empty list also stops the capture engine); `setSilenceConfig(SilenceConfig)` — `SilenceConfig(language, List<SilenceItem(package, appLabel, silenceDays, chosenAt, warningHidden)>)`, both are sent when the replicated sources of this device change (also after the first sync following a sign-in, and when a source is deleted), the silence config also when the language changes; the first non-empty config makes the Android side request `POST_NOTIFICATIONS` (Android 13+), a refusal changes nothing else | MethodChannel `vektor/notifications`; `FakeNotificationChannel` in tests |
| `NotificationIngest` | `drainOnce()` | Per raw notification: skip if `(package, key, textHash, postedAt)` exists (re-delivery); parse with `NotificationParser` via `ParseRunner` (1 s), with the local day of `postedAt` as `postedOn`; code-flagged → dropped, never stored; else `LocalDb.saveOriginal` with `sourceRef` = new UUID v4; `SyncEngine.record(RecordNotification)` with `parsed` or `parsed: null` — never a `reason` (unknown fields are rejected by `CommandCodec`; the server decides `unbound`); purge originals older than 90 days by `postedAt` date; preview and re-run also filter by age when reading, so a purge not yet run never exposes older texts (AC-175) |
| `NotificationParser` | `parse(NotificationTemplate, String text, Currency, {LocalDate? postedOn})` → `ParsedNotification?`; `unknownWords(NotificationTemplate, String text)` → `List<String>` | A wrong amount or sign is worse than none, so a text is recognized only when everything in it is understood. What the rules take (the amount and the balance with their signs and currencies, the shop) and what is known by its form (a date, a time, a card, an account) is set aside; then every word left has to be in the dictionary of the banks in the five languages (`bank_words.dart`) or in `knownWords` of the template, and any number, `?`, `%` or picture left stops the reading: a commission, a second sum, a limit. The sign: that of the number (also `-€5`), else exactly one of `expenseIf` and `incomeIf`, with no word of the other kind in the text, not "to your account" for an expense or "from your card" for an income. Not an amount: a part of a longer number, a number joined to letters, a number that a plain space can divide in two (`Route 66 150.00`) unless a sign, a currency or a word of the bank is right before it, another currency. A rule can match many numbers: the first one that is not explained by a word of a balance is the amount, the first one that is explained by it is the balance. A text with a date after `postedOn`, the local day of `postedAt`, is a reminder and is not recognized; a date without a year is the nearest one, digits are the day and then the month (an American `12/01/2026` is read as January 12), and without `postedOn` (a sample) dates are not checked. Whatever the template says, a word of a refusal, a cancellation, a negation, a plan, an offer or a code anywhere, also in the name of a shop, stops the reading; the text is not skipped, the user decides. The shop ends at a mark, a line, a word of the bank, a card or a sum; right after a word such as `at` every word of it begins with a capital letter or is a site (`example.com`), so `at Shop bounced` is not recognized. Anywhere else (right after the amount, in a line or a sentence of its own) it is all in capitals, in a text that is not: `5.00 EUR, Contested` looks the same as a shop, and no list has all such words. `Счёт` or `Рахунок` as a title, without a number, is an invoice and stops the reading. The share of the usual texts of a bank that the draft of one purchase reads, on made-up texts: 31 % of the texts that the dictionary has not seen (11 of 36; 36 %, 13 of 36, before the capitals after the amount were required), 64 % (81 of 127) of the texts that it was extended by; no wrong amount or sign in either. Texts above 2,000 characters are not recognized. Also used for preview and re-run (UC-17.3, 17.6); re-run reuses the stored `sourceRef` |
| `TemplateDraft` | `fromText(String text)` → `NotificationTemplate` | "Create a template from this text", by the same reading as `NotificationParser`. Only the known words of the banks and the currency get from the text into the rules, so no name, shop or number does. The rules are general for the bank and not for the kind of the text, so the draft of a purchase also reads a withdrawal, an income and a hold: the amount and the balance are any number with the currency of the sample, and the parser tells them apart. The draft needs exactly one number that can be an amount and is not a balance; the shop is after a word before a name (`at`, `from`, `to`), and also right after the amount if it is there in the sample; when the text has known words of one kind, `expenseIf` and `incomeIf` get all known words of their kinds; words of both kinds or of none → both stay empty; nothing clear → the amount stays empty. The words that are not known are given by `NotificationParser.unknownWords`; the draft never fills `knownWords`: a word can be a name; the text itself goes only to `template_samples` |
| `PayoutPlan` | `openItems`, `toReserve`, `allocation(amount, {carried, edited})` → `AllocationView?`, `roomOf(view, allocation)`, `order` | The dialog of UC-9 before the confirmation: what `PeriodClosing` and `Forecaster` of the server will say for the chosen day, from the feed and the replica, counted by `AllocationView.of`. Null without a forecast of this payout. The server decides: after `invalidPayload(closingMarks[i].item)` that item leaves the list and the other answers stay. The file has nothing of Flutter: `server/test/integration/payout_plan_test.dart` compares it with the real server, see §13 |
| `ConfirmPayoutScreen` | — | Keeps the steps to itself and sends one `ConfirmPayout`; after a lost answer only the same one. What it shows does not change while it is sent. The server answers a second confirmation like the first, so the screen compares the payout, the period and the marks of the replica with what it has sent, and else says that another device was first |
| `ParseRunner` (interface) | `run<T>(ParseTask<T>, Duration timeout)` → `T` (throws `ParseTimeout`, `ParseFailed` without the text); a task and its result cross as JSON and the contents of files next to it, a worker shares no memory with the page; the time goes from the moment when everything is loaded (web) | `IsolateParseRunner` (native: `Isolate.spawn`, killed on timeout). A call of pdfium cannot be interrupted, the kill works only after it: the caller gets `ParseTimeout` at once, and the next PDF waits for the end of that call, not longer than its own timeout. pdfium is never called from two isolates at a time. `WorkerParseRunner` (web: Web Worker compiled from `app/web/parse_worker.dart`, `terminate()` on timeout stops pdfium too; a worker that has not loaded after 1 min → `ParseFailed`) |
| `ContainerUnpacker` | `unpack(bytes, {password})` → `Unpacked(files, signature)`; `files`: `PlainFile(name, bytes)` or `PdfFile(name, pages)`, the outer one first; `signature`: `SignatureCheck(state: none/valid/unverified/invalid, reason)` | Runs via `ParseRunner` (30 s). Limits, each → `Unreadable(tooLarge)`: file 20,000,000 bytes, all attachments together 100 MiB, the text of all pages together 2,000,000 characters (10,000 lines of 200; counted for a page before its characters are read), 100 attachments of one PDF, 4 containers one in another. A signature with more than 100,000 values or with a number above 1 KB → `damaged`. Signed attributes shown as the signed file → `invalid`. `.p7s` (CMS, DER or BER): content + signature checked against the signer certificate inside (D-13); attached PDFs are opened with the same password; other attachments stay as they are, also a signed one, because its signature is not that of the statement. Throws `WrongPassword`, `Unreadable(tooLarge / timeout / damaged / unsupported / noContent / failed)`: `noContent` is a signature without the signed file, `failed` is not about the file (the reader did not load or crashed). An error has nothing from the file; the password is overwritten in the memory of pdfium after its call, nothing is written to disk |
| `FileAccess` (interface; `PlatformFileAccess` over `file_picker` / `file_saver`, `FakeFileAccess` for tests) | `pick(types)` → `PickedFile?`; `save(name, Stream<List<int>> bytes)` | The only way StatementImport reads a picked file and the export (UC-25.6) is saved; the user chooses the location — the saved export is plaintext outside the sandbox (§12 residual risk) |
| `PdfReader` (interface; `PdfiumReader`, `FakePdfReader` for tests) | `open(bytes, {password})` → `PdfDoc(pages: text runs with boxes, attachments)` | PDFium via `pdfium_dart` and `pdfium_flutter` (versions pinned, §14), on the web `pdfium.js` and `pdfium.wasm` from our server, loaded only for a PDF or a `.p7s`. Boxes are in points from the top left corner of the page as it is shown |
| `StatementParser` | `parse(StatementTemplate, Unpacked)` → `ParsedStatement(lines, unparsed(lineNo, reason), period, balance?)` | Via `ParseRunner`, 30 s; `TemplateMatcher.pick(templates, Unpacked)` → `Template?` |
| `StatementImport` | `preview(file, password?)` → `ImportPreview`; `confirm(preview, {importAnyway})` | Online only; rejects files > 20,000,000 bytes or > 10,000 lines before parsing (`fileTooLarge`, AC-169); `fileHash` = SHA-256 of file bytes; password kept in memory for one call; sends only `ImportLine`s |

Application id on Android, iOS and macOS: `app.vektor` (the user, 2026-12-23; it cannot change after the first release). macOS entitlements, in debug and release: `com.apple.security.network.client` and `com.apple.security.files.user-selected.read-write` (`FileAccess`).

Android (Kotlin, `app/android/app/src/main/kotlin/app/vektor/`): `VektorListenerService` (protected by `BIND_NOTIFICATION_LISTENER_SERVICE`; filters by watched packages; drops notifications with hidden content before writing; writes `RawInbox` SQLite, rows deleted when drained; starts/pings the capture engine with entrypoint `captureMain`), `RawInbox`, `SilenceWorker` (WorkManager, every 6 h: one system notification per silence episode, episode = last caught time from `RawInbox`, or `chosenAt` if nothing was caught; the last notified episode is kept per package; texts are Android string resources in en and ru with plurals, chosen by `SilenceConfig.language`; without the permission nothing is posted and only the feed banner remains). Manifest: `INTERNET` in the main manifest (the Flutter template has it only for debug and profile), `POST_NOTIFICATIONS`, a `<queries>` element with the launcher intent (`MAIN` / `LAUNCHER`) for `listApps()` and no `QUERY_ALL_PACKAGES`, `allowBackup=false`, `dataExtractionRules` and `fullBackupContent` exclude everything, every other component `exported=false`.

What `VektorListenerService` saves: `text` is the title and the full text (the big one if there is one) on separate lines; a notification without a text is not saved; hidden content is recognized by the text that Android 15 puts in its place. `postedAt` is `Notification.when`, or the time of the system without it. Every update of a notification is a row of its own, an exact repeat is not saved while the first one waits. Nothing from before the package was chosen is saved. After the clock was put back before the choice, that counts from 10 s before now, and nothing with a time that is still to come is saved. One gap is left until phase 51: a notification from before the choice whose time is still to come can be saved when the corrected clock reaches it (the clock was fast, the choice at 5:00, the notification at 4:00, the clock corrected to 3:00). The summary of a group is not saved while a notification of this group with a text is shown: the text is in that one. A summary that is alone, or that comes before the others, is saved. When Android binds the service again (a new process, a restart of the phone, the access given back), it also saves what is still shown and came since the last caught one, that one included, so the reader must expect repeats; a notification that was dismissed before that is lost. The text never goes to the log, a failed write logs only the class of the error.

On Android `LocalDb` runs in one drift isolate for both engines, registered in `IsolateNameServer` as `vektor_db/<file name>`: each user has an isolate of their own, so the capture engine never writes the data of the last user into the file of the next one. The isolate lives until the file is deleted or the process ends, also after the engine that started it is gone. `wipe()` closes it for both engines: what the other engine still asks for fails.

UI state: screens subscribe to `LocalDb` streams (`StreamBuilder`) and call `SyncEngine`; services are provided by one `AppScope` InheritedWidget, through its `Auth`; it also has `deviceTimeZone`, read once in `main()` (null when unknown, and for `UTC` on Linux, where the plugin says it also when it has not found the zone: the user chooses; an old name is replaced with the current one). Both lists are in `app/lib/src/local/time_zones.dart`, from tzdb 2026f: `timeZones` = the names of `zone.tab` and `UTC`; `renamedTimeZones` = the links of `backward` and `etcetera` that are not in `zone.tab`, each with the name in its `#=` comment, else with the end of the link, and `UTC` for the zero offset names. They are updated by hand from a new tzdb release (iana.org/time-zones), after the `timezone` package and the PostgreSQL image of the server have it. `feed_test.dart` of the server checks that the server takes every name of `timeZones` and that each old name leads to one of them. Days and times are those of the time zone of the account (`Settings.timeZone`), not of the device: `inTimeZone(moment, name)` in `app/lib/src/local/time_zone.dart`, with the package `timezone` of the same version as on the server, so both have the same day. `loadTimeZones()` reads its data once in `main()`. The data is `latest_all`: the smaller sets `latest` and `latest_10y` lack 107 of the names in `timeZones`, among them `Europe/Amsterdam` and `UTC`. A name that only a newer server knows is shown in the time zone of the device. The feed is drawn again with every `SyncEngine.status`, also of a failed try, so "today" and "per day" move on without a timer. No other state framework (D-16).

**Flutter code rules (user, 2026-12-08).** No `flutter_hooks`. `initState`, `didChangeDependencies` and `build` have no side effects: `initState` may only call `super.initState()` and create widget-local objects (`TextEditingController`, `AnimationController`, `FocusNode`), released in `dispose`. Where each would-be side effect goes instead:

| Would-be side effect | Where it goes |
|---|---|
| Subscribe to data (feed, review queue, history, sync status) | A stream exposed as a field of a service in `AppScope` (`LocalDb.watchFeed()` result cached by `LocalDb`, `SyncEngine.status`), consumed by `StreamBuilder` — never created in `build` |
| Start/stop sync, flush outbox, purge originals | `main()` / `captureMain()` before `runApp`; app lifecycle via an `AppLifecycleListener` created in `main()` and owned by `AppScope` |
| Check notification access after returning from settings | `NotificationChannel.accessGranted` stream (re-emitted on resume by the lifecycle listener) + `StreamBuilder` |
| One-off async work (import preview, export, payout confirmation, sign-in) | The event handler (`onPressed`) starts the `Future` and stores it with `setState`; `FutureBuilder` shows progress and result |
| Navigation or snackbar after a result | In the same event handler after `await` (guarded by `context.mounted`) |
| Per-day number for "today" | Computed in `build` from `CanSpendView.perDay(today)` (pure). Without a connection the payout day and the delay follow from `today` and `nextExpectedPayout` too, not only from `delayed` of the last feed |

Check (static, lefthook and CI): `dart run tool/code_rules.dart` (package `analyzer`) fails if any `pubspec.yaml` depends on `flutter_hooks`, or if an `initState`/`didChangeDependencies` body contains anything other than the `super` call of the same method and assignments of constructor calls; those create no `Future`, `Timer` or `Stream` and call no function in their arguments (callback bodies are not checked).

## 5. Data (PostgreSQL)

All tables have `user_id uuid not null` (except pair tables) and `rev bigint` of the last change; money is `bigint` minor units; local dates are `date`, moments `timestamptz`. Ids are UUID v4. The primary key of a table of user data is `(user_id, id)`, and a foreign key between two such tables has `user_id` in it, so a row cannot refer to a row of another user. Migrations: `server/migrations/NNN_name.sql`, applied at start by `Migrator` (`schema_migrations`): all pending ones in one transaction; migrations unknown to this version are ignored, so the previous image starts after a rollback; add-only rule — `docs/deploy.md` §3. A column that references a table created later (`import_id` → `imports`) is added, nullable and with its foreign key, by the migration that creates that table.

| Table | Key columns | Notes |
|---|---|---|
| `users` | login unique, password_hash, password_temporary, temp_password_expires_at, language, primary_currency, second_currency?, time_zone, threshold_primary, threshold_second?, modules text[], setup_step, rev, last_sign_in_at | Personal: login. No financial data |
| `login_throttle` | login_hash pk (SHA-256), failed_count, last_failed_at, locked_until, lock_logged | Also for unknown logins; `lock_logged`: the lock is in the sign-in log; purged by age (§8) |
| `auth_events` | at, kind, login? (null when no user has it), user_id?, session_id?, device_id?, ip | Personal (IP); 90-day retention; deleted with the user |
| `sessions` | token_hash unique (SHA-256), user_id? (null after user deletion), device_id, device_name, temporary (bool), created_at, last_seen_at, ended_at?, end_reason? (logout/terminated/password_changed/reset/idle/user_deleted/temp_expired) | `last_seen_at` written at most every 10 min, a change for the other devices once a day, so idle expiry can come up to 10 min early (AC-166 edges keep a 1 h margin); ended rows kept so the device learns why: `idle` rows are never purged (a device back after any time still gets `sessionExpired`, AC-150), other reasons purged after 180 days (an unknown token is `sessionTerminated` anyway). On user deletion the rows become tombstones with only `token_hash`, `end_reason = user_deleted`, `ended_at` (user and device fields nulled), and the user's `auth_events` are deleted at once; replicated via `ReplicaCodec` (no `token_hash`) for the device list (UC-1.5) |
| `applied_commands` | (user_id, command_id) pk, session_id, rev (of the user after the command), result jsonb, applied_at | Exactly-once; a repeated command gets the stored `{rev, result}` |
| `change_log` | (user_id, rev) index, unique (user_id, entity, entity_id), op | Sync cursor source; compacted (one row per entity) |
| `accounts` | name, type, currency_role, status (active/archived), archived_at? | |
| `balance_snapshots` | account_id, amount, kind, source, moment, moment_rank, recorded_at, transaction_id?, import_id? | |
| `transactions` | account_id, amount (signed), occurred_at?, occurred_on, source, source_ref (unique per user), notification_key? (SHA-256 of the key), external_id?, statement_key? (unique per user), status (hold/posted/cancelled), hold_kept_at?, kind (everyday/large/discrepancy), assignment jsonb (null when `transfer_id` is set — the transfer holds it), transfer_id?, merged_into?, discrepancy_of_snapshot?, remaining? (for discrepancy, with the sign of `amount`), import_id?, merchant?, statement_line?, deleted_at? | Financial |
| `transaction_history` | transaction_id, at, field (`amount`, `occurredAt`, `accountId`, `assignment`, `deleted`), was, became | "was → became", a row for each changed field; an amount is `{minor, currency}`, an assignment its JSON or null |
| `transfers` | debit_tx?, credit_tx?, other_account?, assignment jsonb, by_rule | One event, two sides. `other_account`: of the side that is not visible yet, when it is known. Its assignment is null while it waits in the review |
| `review_items` | kind (large/unrecognized/duplicate/discrepancy), reason? (unrecognized: notParsed/unbound), status, transaction_id? (of a duplicate: the later one), other_transaction_id? (the one that came first and counts), package?, device_id?, device_name (snapshot at creation, for "text on device <name>"), source_ref? (unique per user), posted_at? (`postedAt` of an unrecognized notification: the item has no transaction to take its date from) | No text column (AC-63) |
| `dismissed_pairs` | tx_a, tx_b, at | |
| `imports` | file_name, file_hash (unique per user), period_from, period_to, line_count, template_id, imported_at | |
| `templates` | kind, body jsonb (no samples), version | `version` grows with every change |
| `notification_sources` | (user_id, device_id, package) unique — one phone can hold sources of several users (U2, AC-184), device_name, app_label (the app's name on that phone, shown on every device), template_id? (null after `DeleteTemplate`), account_id? (null after `ArchiveAccount` or `DeleteAccount`), chosen_at, last_notification_at, silence_days (3), warning_hidden | |
| `transfer_rules` | to_account, from_account?, amount, target jsonb | `target` is the JSON of `SavingsTarget` |
| `plan_items` / `plan_versions` | item: kind, status (active/archived/deleted), archived_at?; version: seq, kind (added/changed/deleted/undo), effective_from, reason?, data jsonb, was jsonb, goal_dates jsonb?, created_at | Plan at date D = of the versions that are not undone and have `effective_from ≤ D`, the one with the latest `effective_from`, of equal ones the one with the larger seq (UC-10.3); an undo cancels the last made one. A deletion is final from its date: a version planned for later does not bring the item back. `was` and `data` of a version are the content before and after it on its `effective_from` at the moment of the event, never changed later; an undo is a version with the `effective_from` of the one it cancels. `goal_dates` is `GoalDates` of the goal or the cushion that the version changes, with today's numbers at the moment of the event, written with the version; null for other items and without a forecast. Status `deleted` = the item has a deletion, also one planned for later, or its creation is undone |
| `periods` | kind (initial/regular), status, start_date, end_date? (the first day of the next period), payout_id?, allocation jsonb, next_expected_date, next_forecast jsonb (whole k = 1 `PayoutView`: corridor + F₁), goal_dates jsonb (before → after), closed_at | Snapshot fields frozen (AC-21, AC-59), written once by `ConfirmPayout`; null in the initial period. `allocation` is a list of `PayoutDeduction` (payments, everyday, events, line, contributions; with the deviations; also the zero contribution of a goal by a date that is in force; a contribution with a deviation has `planned`, the one without it, which is what stays fixed; what was paid before the payout is `spent`), `goal_dates` an object of `GoalDates` by plan item: the forecast just before the confirmation and just after it. The actual everyday spending of a closed period is not stored: a record with a date in it changes that number only (AC-97). A period can end on its first day. `next_expected_date` fixes the identity of the next payout when the period opens; a schedule change applies from the payout after it; with no schedule yet (initial period, UC-2), the first schedule sets `next_expected_date` at once |
| `payouts` | expected_date (unique per user), actual_date, amount, transaction_id?, expected_at_confirm jsonb, forecast_at_prev_open jsonb, no_payout, command_id?, history jsonb | `no_payout`: the amount is 0 now. `command_id`: the `ConfirmPayout` that has created it, null before migration 013. The server keeps the first confirmation whatever the next one says, so a device knows only by it whether the payout is its own; the amounts do not tell it. `history`: null or a list of `{at, was: Money, became: Money, reason?}`, the oldest first, without a reason for a delayed payout. Both forecasts are a `Corridor(usual, cautious)` of the income: `expected_at_confirm` from the feed at the moment of the confirmation, null without an expected income; `forecast_at_prev_open` from `next_forecast` of the closed period, null for the first payout |
| `item_marks` | (item_id, occurrence) unique, period_id? (null while the period of a payment paid in advance is not open), mark (paid/skipped/outside/carried/not_marked), transaction_id?, carried_to? (period), marked_at? (when it was set; null for a mark of an older server, which counts as set before the payout) | Keyed by occurrence, not period (AC-141). When a period opens, the marks of its dates get its `period_id`: of what was paid in advance, or marked before a payout that came early. A carried payment or event keeps one row: `period_id` stays the period of its date, where it is shown as carried, and `mark` says what became of it in `carried_to`. A contribution has the first day of its period as the occurrence; a period that ends on its first day has no marks of contributions |
| `deviations` | period_id, item_id, occurrence?, change jsonb, reason?, after_transactions? jsonb, cut_from? jsonb | Once each: the next period has the plan again. An item has one, which a new one replaces, besides the other day of an event; but each `ExtraContribution` is a row of its own, in the order of `rev`. `after_transactions` has the transactions of the transfers to the pot that were there when it was added: the contribution is max(contribution so far, what these transfers still set aside in the period) + the extra amount. So a transfer that is undone or deleted takes its part of the contribution away, and a later transfer does not raise it. The same amount entered again as a new transaction is not one of them and counts for the whole contribution. `cut_from` is read only by the server, the app does not need it: a deviation of `ConfirmPayout` with `noPayout` that asks for less than the item had is a cut, and keeps here the deviations that it has replaced (a list, also empty). A new deviation of the item and the move to the next period take the mark away. When a payout opens a period, the deviation of a payment or an event that is on its first day of items or later goes there with it (a payout that came early, an event that was moved, a payment whose day has changed). A payment or an event that is carried over keeps its amount: the new period gets a copy. `MarkPayment` deletes the `Skip` of the payment, so an unpaid one is counted again. A contribution that is carried over is an `ExtraContribution` of the new period with what was left of it |
| `reserve_entries` | kind (replenish/consume/correction), amount (with its sign: `became` − `was`), period_id?, was, became, at | Closed periods frozen; current period's coverage computed |
| `savings_events` | target (goal/cushion), kind (opening/spent/withdrawal/cancel/move/deadline_passed), amount (with its sign: `became` − `was`), reason?, was, became, recovery_date?, transaction_id?, at | Everything that changes an accumulated amount except the transfers to it, those are computed from their splits. A move is a row for each side; the cancellation of a withdrawal has its `transaction_id` and the opposite amount; a passed deadline is 0; an opening amount belongs to no period, so it is no contribution, and an undo of the creation adds one with the opposite amount; the creation cannot be undone after any other event of the pot or a contribution to it (`undoUnavailable`) |
| `counterparties`, `debt_records` | name, status, archived_at? · kind, amount, date, expected_date?, transaction_id? | Third-party names |
| `exchanges` | from_account, from_amount, to_account, to_amount, date, from_tx?, to_tx?, history jsonb | |
| `pairs` | user_a?, user_b?, status, invited_by, currency, default_shares | `user_*` null after account deletion |
| `shared_expenses`, `settlements`, `shared_history` | pair_id, amount, date, payer_user_id?, shares jsonb, what_for? (shared_expenses), deleted · history: by_user_id?, by_label, at, was, became | Visible to both members |
| `scenarios` | name, enabled, changes jsonb | |

Derived, never stored: current balances, accumulated amounts (Σ assigned transfers − spends ± moves + reserve entries), actual everyday spending, statuses "reached / full / recovering / not on track", "can spend", forecast.

Client-only (drift): `original_notifications(id = sourceRef, package, key, text_hash, text, posted_at, parse_status)`, unique `(package, key, text_hash, posted_at)` where `posted_at` (`postedAt` in Dart, everywhere) = `Notification.when` (set by the bank app and unchanged when the same notification is re-delivered or re-posted; `StatusBarNotification.postTime` changes on every re-post), falling back to `postTime` when `when` is 0 — 90-day purge; `template_samples(template_id, text)`; `outbox(seq autoincrement, command_id unique, command json, failure json {code, params}?, sent_rev?)`: in the order of `seq`, a sent entry gets the `rev` of its answer and is deleted when the replica has it, one with a `failure` is not sent again; `last_account(account_id)`; `feed_cache`; `sync_state(rev, last_sync_at?)`.

## 6. Flows

Generated from `docs/scenarios.json` (`flow: true`) by `scenarios.py flows`; do not edit between the markers. S-1 is the Logical diagram's numbered run. S-10 in words: the client collects the whole UC-9 dialog locally (cancel = nothing sent); the Payout handler returns the existing payout if `payouts(expected_date)` exists (AC-17), else closes the open period (marks, `not_marked` for the rest, reserve entries unless initial, deadline-passed marks), inserts the payout with `expected_at_confirm` and `forecast_at_prev_open`, opens the period with fixed by-date contributions and `next_forecast` = F₁ — one transaction. S-17: the server repeats the preview path on confirm and commits; file bytes and password are dropped from memory.

<!-- flows:begin -->

### S-1: A bank notification updates "can spend" (UC-12, UC-8)

```mermaid
sequenceDiagram
    participant svc as VektorListenerService
    participant inbox as RawInbox
    participant ch as NotificationChannel
    participant ni as NotificationIngest
    participant pr2 as ParseRunner
    participant np as NotificationParser
    participant db as LocalDb
    participant engine as SyncEngine
    participant replica as ReplicaStore
    participant prov as ProvisionalFeed
    participant apiclient as ApiClient
    participant httpapi as HttpApi
    participant auth as AuthService
    participant cs as CommandService
    participant handler as CommandHandler<C>
    participant ing as Ingestor
    participant dr as DiscrepancyResolver
    participant dm as DuplicateMatcher
    participant tm as TransferMatcher
    participant tr as TransferRules
    participant log as ChangeLog
    participant rev as RevNotifier
    participant fb as FeedBuilder
    participant loader as StateLoader
    participant sdb as ScopedDb
    participant csc as CanSpendCalculator
    participant bal as BalanceCalculator
    participant scope as AppScope
    alt app removed from the chosen apps (S-1g)
        Note over svc: no original, no transaction, no queue item; earlier transactions and originals remain
    else item viewed on a device that did not catch it (S-1j)
        Note over svc: item without text, "text on device <name>" with the catching device's name
    else app not chosen (S-1k)
        Note over svc: no saved text, no transaction, no queue item
    else UI closed, phone rebooted (M-1.2) (S-1n)
        Note over svc: notification still caught and recorded; reason: process death and reboot behaviour differ per vendor firmware
    else reference phone (M-2.3) (S-1o)
        Note over svc: can spend changes within 5 s; reason: the spec number is defined on the reference phone
    else otherwise
        svc->>inbox: listener stores it
        ch->>inbox: drained over MethodChannel
        ni->>ch: drain()
        alt same notification again, reused key, hold then posting (S-1e)
            Note over svc: re-delivery: one transaction; same key with another time: two (client capture harness)
        else original older than 90 days (S-1h)
            Note over svc: 90 days old: in preview and re-run; 91 days: deleted, its transaction remains
        else otherwise
            ni->>pr2: parse, 1 s timeout
            ni->>np: parse()
            alt template did not match, or hidden content (S-1d)
                Note over svc: unrecognized item in the queue, full text only on this phone; a hidden-content notification creates nothing
            else otherwise
                ni->>db: saveOriginal()
                ni->>engine: RecordNotification
                engine->>replica: enqueue()
                alt no connection (S-1a)
                    prov->>prov: ProvisionalFeed over the cached feed
                    Note over svc: record stays in the outbox; feed shows "can spend" 30 lower, marked provisional; sent once later (S-28)
                else offline: unsent hold 45, then unsent posting with the same key (S-1b)
                    prov->>prov: posting replaces the unsent hold
                    Note over svc: provisional balance 45 lower once: the unsent posting replaces the unsent hold
                else otherwise
                    engine->>apiclient: POST /v1/commands
                    alt what reaches the server (S-1i)
                        Note over svc: no notification text in any outgoing command, review item or template (capture harness with a recording test server)
                    else otherwise
                        httpapi->>auth: authenticate()
                        httpapi->>cs: execute()
                        cs->>handler: Ledger handler
                        handler->>ing: recordTransaction()
                        alt amount at or above the threshold (S-1c)
                            Note over svc: review item "large", no everyday transaction; balance from the text recorded; exactly 200.00 queued, 199.99 everyday; same edge for a snapshot discrepancy
                        else notification carries a balance (S-1f)
                            handler->>ing: recordSnapshot()
                            ing->>dr: snapshot vs calculated balance
                            Note over svc: balance 950 in both cases, not 900
                        else posting after a hold (notification or statement) (S-1l)
                            Note over svc: merge "hold -> posting" offered; balance changes by 45 once until decided
                        else snapshot differs from the calculated balance (S-1m)
                            Note over svc: unknown 250 queued, 50 everyday; 50 + 50 everyday; unknown inflow 300; open hold counted: no item
                        else otherwise
                            ing->>dm: 2 hold -> posting
                            ing->>dm: 3 duplicate
                            ing->>tm: 4 own transfer
                            ing->>tr: 5 transfer rule
                            ing->>dr: 7 phantom
                            cs->>log: record()
                            cs->>rev: bump()
                            engine->>apiclient: GET /v1/sync (long-poll)
                            httpapi->>rev: wait()
                            httpapi->>log: since()
                            httpapi->>fb: feedFor()
                            fb->>loader: load()
                            loader->>sdb: query()
                            fb->>csc: compute()
                            csc->>bal: current()
                            engine->>replica: applyBatch()
                            scope->>db: screens rebuild
                        end
                    end
                end
            end
        end
    end
```

### S-10: Confirm a payout: close the period, allocate (UC-9)

```mermaid
sequenceDiagram
    participant engine as SyncEngine
    participant apiclient as ApiClient
    participant httpapi as HttpApi
    participant auth as AuthService
    participant cs as CommandService
    participant handler as CommandHandler<C>
    participant loader as StateLoader
    participant cp as ContributionPolicy
    participant fb as FeedBuilder
    participant log as ChangeLog
    participant rev as RevNotifier
    alt confirmation cancelled midway (S-10a)
        Note over engine: nothing sent, period not opened, feed shows "payout awaiting confirmation"
    else linked transaction replaced or amount corrected (S-10g)
        Note over engine: same amount: snapshot unchanged; different amount or correction needs a reason, "2,000 -> 1,800", short by 200
    else otherwise
        engine->>apiclient: ConfirmPayout
        httpapi->>auth: authenticate()
        httpapi->>cs: execute()
        cs->>handler: Payout handler
        alt same payout confirmed again (double tap, two devices at once, statement repeat) (S-10b)
            handler->>loader: payout of this expected date exists
            Note over engine: existing payout returned; one payout, one period
        else items left open at closing (S-10c)
            Note over engine: skipped / not marked stay in N; carried appears only in N+1; undeposited asap: skip / carry / transfer happened
        else payout below the plan (S-10d)
            Note over engine: "short by 300", cut offer from the end; nothing cut without confirmation
        else payout above the plan (S-10e)
            Note over engine: 200 not allocated; "to the cushion" adds a planned contribution only
        else no payout, inflow later (S-10f)
            Note over engine: payout 0 on the expected date; "is this the delayed payout?" only for a large non-transfer inflow; yes = 0 -> 1,900
        else first payout after the initial period (S-10h)
            Note over engine: no closing list, no reserve, no undeposited or line in the initial period; no forecast -> fact
        else otherwise
            handler->>loader: state inside the transaction
            handler->>cp: fixes by-date contributions
            handler->>fb: F1 -> next_forecast
            cs->>log: record()
            cs->>rev: bump()
            alt expected income changed after confirmation (S-10i)
                Note over engine: closed snapshot unchanged: "forecast 1,800-2,400 -> fact 2,100"
            else withdrawal or balance change within the period (S-10j)
                Note over engine: by-date contribution fixed at period open does not change
            end
        end
    end
```

### S-17: Import a statement (UC-16)

```mermaid
sequenceDiagram
    participant si as StatementImport
    participant fa as FileAccess
    participant cu as ContainerUnpacker
    participant pr as PdfReader
    participant tmatch as TemplateMatcher
    participant sp as StatementParser
    participant apiclient as ApiClient
    participant httpapi as HttpApi
    participant cs as CommandService
    participant handler as CommandHandler<C>
    participant ing as Ingestor
    participant dm as DuplicateMatcher
    participant engine as SyncEngine
    participant dr as DiscrepancyResolver
    participant log as ChangeLog
    alt file too large (S-17d)
        Note over si: 25 MB / 12,000 lines rejected before preview; exactly 20,000,000 bytes and 10,000 lines accepted
    else reference phone (M-2.2) (S-17m)
        Note over si: 1,000-line preview within 10 s; reason: the spec number is defined on the reference phone
    else otherwise
        si->>fa: file picker (FileAccess)
        si->>cu: unpack()
        alt PDF needs a password (S-17a)
            Note over si: wrong: "wrong password", nothing sent; right: parsed; password never stored, asked again
        else .p7s container (S-17b)
            Note over si: unpacked and parsed without external tools
        else .p7s signature invalid (S-17c)
            Note over si: "signature invalid"; nothing sent without "import anyway"
        else container expands beyond 100 MiB (S-17l)
            Note over si: "could not read the file: too large", nothing sent
        else otherwise
            cu->>pr: PDF
            si->>tmatch: pick()
            alt file not recognized or corrupted (S-17e)
                Note over si: "could not read the file: <reason>", nothing sent
            else otherwise
                si->>sp: parse()
                alt imported on the web (S-17j)
                    Note over si: password PDF with attachment parsed in the Web Worker (flutter test --platform chrome)
                else parsing takes longer than 30 s (S-17k)
                    Note over si: "could not read the file: timeout", nothing sent
                else otherwise
                    si->>apiclient: previewImport()
                    httpapi->>cs: previewImport()
                    cs->>handler: Ledger handler, rolled back
                    handler->>ing: per line
                    alt same file again or an overlapping statement (S-17f)
                        Note over si: same file: "already imported on <date>"; overlap adds only new lines; identity without ids by account, date, amount, description, occurrence; re-issued description -> candidate; the same bank id on two accounts: both recorded
                    else otherwise
                        ing->>dm: holdFor()
                        ing->>dm: candidate()
                        si->>engine: ImportStatement
                        engine->>apiclient: command()
                        httpapi->>cs: execute()
                        cs->>handler: handle()
                        handler->>ing: recordTransaction()
                        handler->>ing: statement balance
                        ing->>dr: compare()
                        alt statement balance with lines of the snapshot day (S-17h)
                            ing->>dr: compare()
                            Note over si: line not included in the 12:00 snapshot; no unknown; 300 counted once
                        else line settles an unknown of the same day (S-17i)
                            Note over si: unknown 300 -> 0; statement compared as 1,000; no unknown inflow; the line queued as large
                        else otherwise
                            cs->>log: record()
                            alt what reaches the server (S-17g)
                                Note over si: only ImportLines, snapshot and import details; no unparsed lines, header or footer
                            end
                        end
                    end
                end
            end
        end
    end
```

<!-- flows:end -->

## 7. States

| Entity | From | Event | To | Who triggers |
|---|---|---|---|---|
| Period | — | setup completed (`UpdateSettings(setupStep: done)`) | open (initial) | user |
| Period | open | `ConfirmPayout` of the next payout | closed | user |
| Payout | expected | expected date passes (computed) | delayed | clock |
| Payout | expected / delayed | `ConfirmPayout` | confirmed | user |
| Payout | confirmed | `CorrectPayout`, `ReplacePayoutTransaction`, `AnswerDelayedPayout(yes)` | confirmed (+history) | user |
| ReviewItem | waiting | `Assign` / `MarkEveryday` / `ResolveDuplicate` / `DismissUnrecognized` / manual entry instead | reviewed / dismissed | user |
| ReviewItem | waiting | `DeleteTransaction` of its transaction | resolved | user |
| ReviewItem (discrepancy) | waiting | late-arriving transaction reduces remaining to 0 | resolved | Ingestor |
| ReviewItem | reviewed | `CancelWithdrawal` | waiting | user |
| ReviewItem | reviewed | `Unassign` of a transaction ≥ threshold, or of a decision made in the review | waiting | user |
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
| Session | active / temporary | `TerminateSession` / password change elsewhere / admin reset / user deleted / temporary password expires | ended → client gets `sessionTerminated`, wipes LocalDb; a session idle for 90 days by then ends as `idle` (`sessionExpired`, see below), except when its temporary password expires | user / admin / clock |
| (any) | request with an unknown token (e.g. DB restored from backup) | — → `sessionTerminated`, client wipes | — |
| Session | active | 90 days idle | ended → `sessionExpired`, client keeps LocalDb | clock |
| Temporary password | valid | 72 h after create/reset | expired (`temporaryPasswordExpired`) | clock |

## 8. Errors and limits

| Step | Behaviour | Default |
|---|---|---|
| Sign-in | Same `wrongCredentials` for login and password; lock after N fails in a row; count reset on success and when the lock ends | N = 5, lock 15 min |
| Session | 401 `sessionExpired` (idle) → sign-in, LocalDb and outbox kept; 401 `sessionTerminated` (any other end reason or an unknown token) → `SignOut.wipeAfterTermination` | 90 days |
| Temporary password | Expires; new one only via `reset-password` | 72 h |
| Password hashing | `Isolate.run`, semaphore; wait for a slot, else 429 `loginBusy` | 2 concurrent, 2 s |
| New login | `createUser`: no spaces or control characters, case-sensitive, else `invalidPayload(login)` | 1–200 chars |
| New password | `PasswordPolicy`: length, ≠ login, ≠ temporary, else `weakPassword{reason: tooShort / tooLong / sameAsLogin / sameAsTemporary}`. A longer password at sign-in or as the current one is answered and counted as a wrong one, without hashing | 10–1,000 chars |
| Outbox flush | Network error, 5xx, 429 or an unreadable answer → retry the same command with backoff; 401 or 403 `passwordChangeRequired` → stop until sign-in, the entry stays; 422 or 413 → entry `failed` and stays on the device, the next ones are sent; user sees reason, can discard | 2 s, ×2, max 60 s |
| Long-poll | Server holds request; returns empty after the wait; client restarts at once after a batch or an empty answer at the end of the wait (S-28g), and 2 s after an empty answer that came earlier: two browser tabs share one session and would end each other's wait in a loop. After an error the client retries with the backoff of the outbox | 25 s; 2 s |
| Client request | No complete answer within the timeout → `ServerUnavailable`; a sync request gets its `wait` on top | 30 s |
| Long offline | `FlushReport.wasLongOffline` when `now − lastSyncAt > 30 d` → "N records sent" | 30 days |
| Sign-out | With unsent outbox: confirmation "N unsent records will be lost"; then LocalDb wiped (U3) | — |
| Clock of the device | The time of a record entered by hand may be ahead of the server by this much, also when it falls on tomorrow; further ahead, a date after today is `futureDate` | 5 min |
| Sync paging | Changes per page; client collects pages while `hasMore`, then applies all of them in one transaction | 1,000 |
| Payload | `CommandCodec` limits → 422 `invalidPayload` | names/merchant 200, reason 1,000, statement line 1,000, template 20 KiB, \|minor\| ≤ 10¹⁵, 10,000 lines, 20 splits, every 120 periods; `effectiveFrom` and the `from` of a payment up to the year 9998 |
| Request body | 413 above limit (S-16f); the largest legal preview passes (S-16h). Before the 413 the server reads and drops the rest of the body, else the client gets a connection reset instead of the answer; past the bounds the connection is closed | 16 MiB import routes, 1 MiB others; the rest: 16 MiB, 5 s |
| Import file | `fileTooLarge` on the client before parsing; decompressed container output capped | 20,000,000 bytes (spec "20 MB"), 10,000 lines; 100 MiB |
| Throttle rows | `login_throttle` rows purged daily: with `locked_until` older than 1 day; without a lock, when `last_failed_at` is older than 90 days, so the count starts again | 1 day; 90 days |
| Daily purge on the server | `AuthService` rows (`auth_events`, `login_throttle`, ended sessions) are purged at server start and then by a timer in `bin/server.dart` | 24 h |
| Parsing | `ParseRunner` (isolate / web worker) killed on timeout → notification "unrecognized" / import "could not read the file: timeout" | 1 s / 30 s |
| Originals on phone | Purged on capture start and daily | 90 days |
| Matching windows | Transfers, duplicates, payment match; FX tolerance; payment amount tolerance — all bounds inclusive, calendar dates in the account's time zone; stale hold from the 15th day after its date while `hold_kept_at` is null — "keep" removes the mark for good and changes no balance, the hold can still be merged or cancelled by deletion | ± 3 days; 10 %; 5 %; > 14 days |
| Staleness | Balance "updated N days ago" and silence banner when the age is more than the threshold: exactly 72 h → no, 72 h + 1 min → yes (AC-185, AC-186); silence counted from the last notification or from `chosen_at` | 3 days; 3 days |
| DB | A request fails on a PG error, a lost connection or no free connection within 2 s → 503 without a body, client retries the same command id as a network error (S-28f). Deliberately also for an error that will repeat every time, such as a constraint violated by a bug in the code: the record stays in the outbox and is not lost until the server is fixed, and the log has the error with its SQLSTATE; startup waits for the DB, then migrates (S-29d), one server at a time (advisory lock) | 3 attempts, 2 s apart; 2 s to connect or answer a ping; pool of 10 |
| Server stop | SIGTERM, also during the start: no new requests, open ones may finish, then connections are cut and the process exits | 5 s for requests, 3 s for the database |
| Rounding | Contributions `divCeil` to the minor unit, capped at missing; per day `divFloor`; hints, rate × hours and shares (`Shares.split`, remainder to the payer) half-even; exchange rate kept as the pair of amounts | — |

Error codes (`DomainError.code`): `wrongCredentials`, `loginLocked`, `passwordChangeRequired`, `wrongPassword`, `weakPassword`, `notFound`, `reasonRequired`, `closedPeriodsNotRewritten`, `cautiousAboveUsual`, `futureDate`, `zeroAmount`, `goalDateInPast`, `needsSavingsAccount`, `undoUnavailable`, `accountHasTransactions`, `accountHasSavings`, `itemNotDeletable`, `moveToRequired`, `alreadyReviewed`, `invalidPayload`, `loginBusy`, `temporaryPasswordExpired`, `sessionExpired`, `sessionTerminated`, `counterpartyHasBalance`, `payoutLinked`, `exchangeNeedsBothAmounts`, `splitMismatch`, `sharesMismatch`, `userNotFound`, `invitationRejected`, `pairBroken`, `moduleDisabled`, `secondCurrencyModuleOff`, `templateInvalid`, `fileAlreadyImported`, `accountInUse`, `balanceNotZero`, `savingsUsed`. Client-only: `connectionNeeded`, `serverUnavailable`, `signatureInvalid`, `couldNotReadFile`, `fileTooLarge`.

## 9. Configuration

`server/.env.example`:
```
DATABASE_URL=            # postgres://user:password@host:5432/vektor?sslmode=disable  (secret; from Infisical in deploy; sslmode is always explicit)
VEKTOR_HTTP_PORT=8080    # plain HTTP behind the TLS reverse proxy
VEKTOR_LOG_LEVEL=info    # info | debug; bodies are never logged
VEKTOR_TRUSTED_PROXY=    # address of the reverse proxy; X-Forwarded-For is used only from it (docs/deploy.md §7)
TEST_DATABASE_URL=       # integration tests only; database name must end with _test
```
Limits of §8 are constants in `server/lib/src/limits.dart` and `packages/vektor_core/lib/src/limits.dart`, not configuration. The client has no configuration file: the server address is entered at sign-in (UC-1); `https://` is required except `http://localhost` in debug and profile builds (the profile build measures M-2.1 and M-2.2 over `adb reverse` against a throwaway server with made-up data); a release build accepts only `https://`.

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
    lib/src/engine/             StateLoader, UserState, PlanResolver, PeriodCalendar, BalanceCalculator, EverydaySpending, SavingsLedger, YearlyEvents, ContributionPolicy, CanSpendCalculator, Forecaster, Hints, FeedBuilder
    lib/src/store/              Db (postgres v3, imported only here; pool of 10 connections), ScopedDb, ReplicaCodec, ChangeLog, RevNotifier, Migrator, SQL per area
    lib/src/export/             Exporter
    lib/src/admin/              AdminCli
    migrations/                 NNN_*.sql
    test/                       engine/ (unit), integration/ (PG), security/ (HTTP), e2e/ (server binary + two SyncEngines)
  app/
    lib/main.dart               UI entrypoint
    lib/capture_main.dart       background entrypoint for NotificationIngest (Android)
    lib/src/ui/                 screens per UC group; AppScope
    lib/src/local/              LocalDb (drift), SessionPrefs, SignOut
    lib/src/capture/            NotificationChannel, NotificationIngest
    lib/src/parse/              NotificationParser, StatementParser, TemplateMatcher, TemplateDraft, ParseRunner (+ Isolate/Worker)
    web/parse_worker.dart       Web Worker entry for WorkerParseRunner; web/pdfium.js, web/pdfium.wasm: PDFium for it
    lib/src/import/             FileAccess, ContainerUnpacker, PdfReader, PdfiumReader, StatementImport
    lib/testing.dart            FakeNotificationChannel, FakeFileAccess, FakePdfReader (tests only, T-E3)
    lib/l10n/                   app_en.arb, app_ru.arb
    android/app/src/main/kotlin/app/vektor/   VektorListenerService, RawInbox, SilenceWorker
    test/                       unit: parsers, unpacker, ProvisionalFeed, widgets; integration/: capture harness
    integration_test/           e2e: Flutter integration_test (desktop) and Patrol (Android emulator)
  tool/                         code_rules.dart and other static checks; generate_history.dart (made-up 5-year account for the manual performance check)
```

## 11. Decisions

### D-1: Monorepo as a Dart pub workspace with four packages
**Why:** The user chose Dart on the server to share models (STATE 2026-12-08). Commands, `FeedView` and templates must be one type on both sides; `vektor_sync` is pure Dart so end-to-end sync tests run without Flutter.
**Rejected:** melos — extra tool for what pub workspaces do; one shared package with the sync engine inside — pulls HTTP client code into the server.
**Cost:** four `pubspec.yaml` files.
**Verified by:** S-28, S-28d (e2e with real `SyncEngine`s).

### D-2: Clients never compute the plan; offline they show a provisional delta
**By:** user, 2026-12-08.
**Why:** Principle 1 and the user's decision "the server is the source of truth". `ProvisionalFeed` covers AC-16 (≤ 5 s) and AC-69 offline (behaviour at the SyncEngine boundary, S-28c; the texts on screen: widget test S-28h, AC-195): unsent records shift balances and "can spend" by their amounts, marked provisional; everything else stays "data as of <time>".
**Rejected:** run the full engine on the client — two places where numbers can disagree, needs the whole history on the phone; show nothing until sync — breaks AC-69.
**Cost:** offline, forecast rows (F₁…F₁₂) do not reflect unsent records until sync.
**Verified by:** S-1a, S-1b (`ProvisionalFeed`), S-28c (offline at the UI boundary).

### D-3: Sync = per-user change log + long-poll
**By:** user, 2026-12-08.
**Why:** UC-26 needs ≤ 1 min propagation and offline catch-up; a monotonic per-user `rev` (serialized by the per-user lock, D-5) gives a gap-free cursor; long-poll needs only HTTP, works on web and through any proxy.
**Rejected:** WebSocket — connection management for no gain at ≤ 10 users; polling every 30 s — wasted requests, slower; CRDT replication — conflicts are already resolved by "last write wins" and "one event once".
**Cost:** one held request per online device; one server instance (`RevNotifier` is in-process).
**Verified by:** S-28, S-28d.

### D-4: All writes are idempotent commands through `POST /v1/commands`
**Why:** Principle 3. Offline records must be applied exactly once (AC-48, AC-135); one endpoint gives one place for scope checks, locking, change log and history.
**Rejected:** REST per resource with an `Idempotency-Key` header — the same checks repeated in ~50 routes.
**Cost:** commands are not cacheable/inspectable as REST resources.
**Verified by:** S-28, S-10b, S-16c, S-2l.

### D-5: Per-user advisory lock instead of row versions
**Why:** Ingestion reads many rows (balances, open discrepancies, pairing candidates) and writes others; serializing one user's commands removes races between two devices (AC-17) with no retry logic. Load is ≤ 10 users.
**Rejected:** SERIALIZABLE + retry — retries everywhere; per-row optimistic versions — does not protect cross-row rules (transfer pairing, late arrival).
**Cost:** one user's commands run one at a time.
**Verified by:** S-10b (parallel `ConfirmPayout` from two devices).

### D-6: Opaque server-side sessions
**Why:** UC-1 needs a device list, termination, 90-day idle expiry and revocation on reset — all server state. Token = 32 random bytes, only its SHA-256 is stored.
**Rejected:** JWT — revocation and idle expiry need the same table anyway.
**Cost:** one indexed lookup per request.
**Verified by:** S-2g, S-2i, `test_session_end_reasons`.

### D-7: Facts stored, derived values computed, event values frozen
**Why:** Principle 2. Editing or reassigning a transaction (UC-25 table) then changes balances and accumulated amounts "by the difference" automatically; only frozen values (`periods.allocation`, `payouts.*_at_*`, `*_history`, `reserve_entries`, `savings_events`) need explicit writes.
**Rejected:** stored running balances / accumulated columns — every edit must patch them, UC-25 multiplies cases.
**Cost:** the feed reloads the user's state per new rev (small: ≤ 300 transactions / month).
**Verified by:** S-26f (one table-driven test over every row of the UC-25 table, AC-112, AC-180…AC-183, AC-196), S-6f, S-12a–S-12d, S-15c.

### D-8: Plan items as versioned JSONB documents
**Why:** Ten item kinds share one lifecycle (added / changed / deleted / undo, effective date, reason, "was → became"); one `plan_versions` table implements UC-10 once. Typed validation lives in `PlanItemData` (shared).
**Rejected:** a table per kind with valid-from/valid-to — ten copies of the versioning rules.
**Cost:** no SQL constraints inside `data`; queries by field go through Dart.
**Verified by:** S-11, S-11b.

### D-9: Android capture = Kotlin listener → durable inbox → Dart capture isolate
**Why:** The listener lives while the app UI is closed; the parser and templates are Dart. `RawInbox` makes a notification survive process death between catch and parse.
**Rejected:** parse in Kotlin — second parser implementation; a pub plugin that delivers events only to a running UI — notifications lost.
**Cost:** a second Flutter engine and a shared drift isolate (`IsolateNameServer`).
**Verified by:** S-1, S-1d, S-1g (Patrol); M-1.

### D-10: Duplicate, transfer and discrepancy logic only on the server; import preview = rolled-back ingest
**Why:** Principle 1; preview must show exactly what confirm will do.
**Rejected:** client-side dedupe against the replica — two implementations.
**Cost:** import preview needs a connection (already required by UC-16).
**Verified by:** S-17, S-17f.

### D-11: Local store = drift (SQLite) on every platform
**By:** user, 2026-12-08.
**Why:** One schema for Android/iOS/desktop/web (web via sqlite3 WASM); streams for UI; transactions for outbox.
**Rejected:** Hive/sembast — no relational queries for history screens; Isar — unmaintained.
**Cost:** build_runner codegen; web needs the WASM assets.
**Verified by:** S-28c; `ReplicaStore` contract suite.

### D-12: Templates are regex rules executed by a killable `ParseRunner`
**Why:** UC-17 needs arbitrary bank formats edited by forms and as JSON; templates from files are untrusted (ReDoS). Native platforms kill an isolate; the web has no killable isolates, so it uses a Web Worker.
**Rejected:** keyword-only templates — cannot express all formats; regex on the main isolate / `compute` on web — one bad template freezes the app.
**Cost:** an isolate or worker hop per parse; a separately compiled `parse_worker.dart` for web.
**Verified by:** S-18f, `test_catastrophic_regex_times_out_as_unrecognized`, `test_web_worker_parse_timeout` (`flutter test --platform chrome`).

### D-13: `.p7s` signature verified against the signer certificate in the container only
**By:** user, 2026-12-08; the state `unverified` — orchestrator, 2026-12-25, to be confirmed by the user.
**Why:** UC-16 asks only "signature invalid / import anyway"; no trust store is defined.
**`valid` proves:** the content is, byte for byte, the one that was signed with the key of the certificate inside of the same file. All signers are checked, the worst result counts.
**It does not prove:** that the bank made the file, that the certificate is genuine, not expired or not revoked, when the file was signed. The screens must not say more than "the file has not been changed since it was signed", not "from the bank".
**Checked:** RSA (PKCS #1 v1.5) and ECDSA (P-256, P-384, P-521) with SHA-256, SHA-384 or SHA-512, with and without signed attributes. **`unverified`** with the reason, when the check is not possible: `unknownAlgorithm` (such as DSTU 4145 of Ukrainian banks, RSA-PSS, Ed25519), `weakAlgorithm` (MD5, SHA-1), `noCertificate`, `notSigned`. It needs "import anyway", like `invalid`.
**How:** `pointycastle` 4.0.0 (MIT, publisher `bouncycastle.org`) for the signatures, `crypto` for the digests; own code (`der.dart`) only reads the structure.
**Rejected:** chain validation to bank roots — needs a trust store per bank, outside the spec; `pkcs7` 1.0.6 — checks against trusted certificates that the app does not have; the ASN.1 reader of `pointycastle` — silently accepts values that are cut off.
**Cost:** a self-consistently re-signed file is reported valid.
**Verified by:** S-17c, T-T3 tests of `signed_file_test.dart`.

### D-14: Item marks keyed by (item, occurrence date)
**Why:** A payment of the next period can be paid while the payout is delayed (UC-4, AC-141) and a carried item must appear exactly once later (AC-19); neither belongs to a period at marking time.
**Rejected:** marks per period row — needs moving marks when the period opens.
**Cost:** occurrence dates must be stable — computed by `PeriodCalendar` from the version in force.
**Verified by:** S-5d, S-10c.

### D-15: Temporary passwords are generated by `vektor-admin`
**By:** user, 2026-12-08.
**Why:** Avoids passwords in shell history; printed once.
**Rejected:** password as a CLI argument.
**Cost:** the admin copies the printed value.
**Verified by:** S-29.

### D-16: UI state without a framework; no hooks, no side effects in lifecycle methods
**By:** user, 2026-12-08.
**Why:** The replica in `LocalDb` is already the observable state (drift streams); a state framework would duplicate it. Keeping lifecycle methods free of I/O makes every side effect start from `main()` or a user event (§4.6 rules table).
**Rejected:** Riverpod — a second state graph over the drift streams; Bloc — boilerplate per screen; `flutter_hooks` — excluded by the user's rule.
**Cost:** services are passed explicitly through `AppScope`; futures of one-off actions live in `State` fields.
**Verified by:** static check `tool/code_rules.dart` (§13).

### D-17: Read-path isolation through `ScopedDb`
**Why:** AC-2 needs every read, not only command ids, scoped to the user. One wrapper that carries the user id, plus a code rule that `ScopedDb.query` is used only in `store/` and `store/db.dart` is never exported and is imported only there, in `server/bin/` (the entrypoints create `Db`) and in `server/test/`, is the smallest mechanism that covers all queries.
**Rejected:** Postgres row-level security — a second policy language and a session variable per transaction for ≤ 10 users; per-query discipline without a wrapper — not checkable.
**Cost:** store functions cannot be called without a `ScopedDb`; `AdminCli` uses `AuthService`, not stores.
**Verified by:** S-2l; `tool/code_rules.dart` rule `scoped_db_query_outside_store` (§12 Forbidden code, §13).

### D-18: TLS with a public CA; the client trusts only the system store
**By:** user, 2026-12-08.
**Why:** Clients on phones and in browsers must verify the server without custom trust; a public certificate works everywhere. In the homelab clients see Cloudflare's certificate, and nginx behind it has a Let's Encrypt one (DNS challenge, `docs/deploy.md` §4).
**Rejected:** self-signed / pinned certificate — `badCertificateCallback` code paths on every platform, impossible on web.
**Cost:** a DNS name and certificate renewal.
**Verified by:** CI grep forbids `badCertificateCallback`; `test_client_rejects_http_url`.

### D-19: The UI is built on `material_ui`
**Why:** `package:flutter/material.dart` is deprecated in Flutter 3.50, and `dart analyze --fatal-infos` fails on it. The Flutter team publishes the same widgets as the package `material_ui`; its version is pinned like every other dependency.
**Rejected:** the deprecated library with the lint ignored — it will be removed from the SDK, and the move gets larger with every screen.
**Cost:** Material updates come as package updates, apart from the Flutter SDK.
**Verified by:** `dart analyze --fatal-infos` (§13).

### D-20: A change of the day of a payment leaves one occurrence a month
**By:** the build orchestrator, 2026-12-24; the spec does not define it.
**Why:** With each version giving its own dates, 8 → 20 from December 10 gives two payments in December, and 20 → 8 gives none. In the month of the change: the old date stays if it is before the start of the new version; else the new date counts if it is not before that start (and is dropped if the payment is not valid on it); else the old date stays. So 20 → 8 leaves December 20, then the 8th; 8 → 20 leaves December 8, then the 20th. The amount is that of the version in force on the date itself. The same holds for every N periods and once a year; specific dates and events keep the dates of each version. The old date is dropped when the new version is not valid on it or has no payment in that month.
**Cycle of every N periods:** a version with the same N and `from` as the one before it keeps the month that the cycle is counted from, whatever its day: every 3 from January 10, day 20 → 8 from October 10 gives July 20, October 20, January 8. Another N or `from`, or a version of another frequency in between, begins a new cycle from the first payment of the new version. The cycle also begins anew when the change is made before the first payment and the new day in its month is earlier than `from`: that payment would be lost.
**Marks:** a mark or a deviation of such a payment belongs to its month: a payment paid for the 8th stays paid when a change moves that month to the 20th. Both dates must be of versions due once a month: with a change from the 8th to the specific date December 15, the mark of the 15th does not settle the 8th.
**Rejected:** the dates of each version on their own — a payment counted twice or lost in "can spend".
**Cost:** `ItemRef.occurrence` can differ from the date shown now; compare with `PeriodCalendar.isSameOccurrence(item, a, b)`. A payout period can have two payments (20 → 8) or none (8 → 20).
**Verified by:** `server/test/engine/period_calendar_test.dart`, `feed_builder_test.dart`.

## 12. Security

### Assets
| Asset | Why it matters |
|---|---|
| Financial data in Postgres and its backups | Personal; isolation between users is a spec requirement (AC-2); backups keep deleted data for up to 15 days (`docs/deploy.md` §8) |
| Passwords, temporary passwords, session tokens | Full access to a user's data |
| Original notification texts and template samples (phone) | May contain card fragments and names; must never leave the phone |
| Statement files, PDF passwords (client memory) | Full bank history; must not be stored or sent |
| Pair ledgers | Shared by exactly two users |
| `DATABASE_URL`, release signing key, CI release token | DB access; ability to ship a malicious APK (storage — `docs/deploy.md` §7) |

### Trust boundaries
Reference: Logical diagram (frames). Physical boundaries — Physical diagram, `docs/deploy.md` §2.

| ID | Boundary | Untrusted side |
|---|---|---|
| TB1 | Client ↔ HttpApi | Anything on the network, any client binary |
| TB2 | User ↔ user inside the server | Another authenticated user, incl. a joint payer (only the pair ledger is shared) |
| TB3 | Banking app / statement file / imported template file → client parsers | Notification text, file bytes, template JSON |
| TB4 | Administrator console → server | Operator: may manage users, must not read finances through the CLI |
| TB5 | App sandbox ↔ other apps, OS backup, shared storage (device) | Other apps on the phone, backup services, files the user saves outside the app |
| TB6 | GitHub (source, CI, releases, GHCR) → devices and the deploy job | Outside contributors, dependencies and actions, anyone who can write a release or a package |
| TB7 | Cloudflare / nginx → server | Request headers; direct requests from the application VLAN |
| TB8 | Deploy job → Proxmox, Infisical | Other jobs on the same runner |
| TB9 | Shared PostgreSQL and its dumps | Roles of other applications; anyone with a copy of a dump |

### Threats (STRIDE)
| ID | STRIDE | Threat | Boundary | Mitigation | Test |
|---|---|---|---|---|---|
| T-S1 | Spoofing | Password guessing | TB1 | argon2id; throttle per login string 5/15 min, also for current-password checks; same error and timing for unknown logins; per-IP limit on sign-in, password change and account deletion at the proxy (`docs/deploy.md` §4) | S-2a, S-2d, `test_unknown_login_same_response` |
| T-S2 | Spoofing | Stolen / old session token | TB1 | 256-bit token from `RandomSource` (production `SecureRandomSource`), SHA-256 at rest, 90-day idle, terminate, password change and reset end other sessions; ended sessions kept with the reason (`idle` never purged, others 180 days); token only in `SessionPrefs` | `test_session_end_reasons` — one table: logout, terminated, password changed, reset, purged after 180 days (→ unknown token), user deleted (tombstone without device fields), temporary password expired, unknown token → `sessionTerminated`; idle, also after 400 days → `sessionExpired`; expired temporary + wrong password → `wrongCredentials`; S-2g, S-2h, S-29; `test_no_keyring_keeps_token_in_memory_only`, `test_token_not_in_localdb`, `test_raw_token_never_stored` (only SHA-256 in `sessions`) |
| T-S3 | Spoofing | Sign-up, admin via API, or a leaked temporary password used as a full login | TB1 | No such routes; `TempPasswordGate`; 72 h expiry; `PasswordPolicy` | `test_no_signup_or_admin_routes`, S-2e, S-2f, S-2i |
| T-T1 | Tampering | Command references another user's ids | TB2 | `ScopedDb` on every query; pair rows by membership; foreign id → `notFound` | S-2l |
| T-T2 | Tampering | Replayed / duplicated offline record | TB1 | `applied_commands` per command id | S-28 |
| T-T3 | Tampering | Modified `.p7s` statement | TB3 | CMS signature check, "import anyway" required | S-17c |
| T-T4 | Tampering | Malformed or oversized payload | TB1 | `CommandCodec.decode` limits and validation, unknown fields rejected | `test_codec_rejects_unknown_fields_and_limits` |
| T-R1 | Repudiation | Plan or shared record changed without trace | TB1/TB2 | Only commands write; versions and `shared_history` with author and time; `applied_commands.session_id`; `AuthLog` with trusted-proxy IP, also for wrong current passwords (`password_failed`) | S-11, S-24a, `test_auth_log_has_no_secrets`, `test_xff_ignored_from_untrusted_peer`, `test_auth_events_purged_after_90_days` |
| T-I1 | Disclosure | Notification text reaches the server | TB3→TB1 | `RecordNotification` has no text field; `review_items` has no text column; templates carry no samples, `TemplateDraft` takes only words of the dictionary of the banks from a text, server rejects unknown template keys | S-1i, `test_save_template_payload_has_no_sample_text` (no word of the sample outside of the dictionary and no digit run of the sample in the payload), `test_code_flagged_notification_not_stored`, `test_server_rejects_template_body_with_unknown_keys` |
| T-I2 | Disclosure | Statement file / password leaves the device or is stored | TB3 | Only `ImportLine`s + import details are sent; password is a call argument, never written to `LocalDb` | S-17g, S-17a |
| T-I3 | Disclosure | Pair partner or other user reads data | TB2 | `ScopedDb`; `requireMember`; change log for pair rows only to members; `ReplicaCodec` drops the payer's transaction link for the partner | S-2l, S-23d, `test_partner_replica_has_no_member_transaction_ids` |
| T-I4 | Disclosure | Admin CLI prints finances | TB4 | CLI calls only `AuthService` user functions | S-29 (output has no financial columns) |
| T-I5 | Disclosure | Template export leaks personal data | TB3 | `TemplateExport.toPortable` whitelist, without `knownWords`: the user can put a name there | `test_portable_template_has_no_personal_fields` |
| T-I6 | Disclosure | Plain HTTP, forged certificate, logs with bodies or secrets | TB1 | Client requires `https://`, system trust store only (D-18); request log without bodies/`Authorization`; PG detail and DB password redacted | `test_client_rejects_http_url`, `test_request_log_has_no_body`, `test_error_log_redacts_db_url` |
| T-I7 | Disclosure | Secret columns leave the server through sync or export | TB1 | `ReplicaCodec` whitelist | `test_sync_and_export_never_contain_secret_columns` |
| T-I8 | Disclosure | (merged into T-I9) | TB5 | — | — |
| T-D1 | DoS | Malicious file or regex hangs/explodes the client | TB3 | Size and line limits, decompression cap, `ParseRunner` timeouts (§8) | `test_catastrophic_regex_times_out_as_unrecognized`, `test_oversized_file_rejected`, `test_decompression_cap` |
| T-D2 | DoS | Huge requests / many long-polls / hash flooding | TB1 | Body limits; one long-poll per session (new one ends the old); hashing semaphore → `loginBusy` | `test_body_limit_413`, `test_hash_semaphore_returns_login_busy` |
| T-D3 | DoS | Locking a known login by failing on purpose (incl. wrong current passwords with a stolen token, V3) | TB1 | Lock is 15 min only and does not end sessions; repeating it is a residual risk | S-2a, S-2d |
| T-E1 | Elevation | Deleted user or broken pair still writes | TB2 | Sessions ended with reason `user_deleted`, kept as tombstones; `authenticate` rejects them; `pairBroken` check in Sharing handlers | S-27c, S-23c |
| T-T5 | Tampering | SQL injection through command fields | TB1 | Parameters only: `ScopedDb.query(sql, params)`; `tool/code_rules.dart` (rule `sql_not_constant`) requires a constant `sql`; semgrep rule fails on interpolation into the `sql` argument | code rules and semgrep (CI), S-16g, `test_sql_metacharacters_stored_verbatim` (merchant, statement line and name with `'); drop table …` stored and synced back unchanged) |
| T-S4 | Spoofing | Another user signed in on the same phone takes over a notification source (same `DeviceId`) | TB2 | Device taken from the session; `notification_sources` unique per (user, device, package); upserts include `user_id` in the conflict target | S-13b |
| T-I9 | Disclosure | Another app or a backup reads the local DB, originals or the token | TB5 | OS sandbox; `allowBackup=false`, extraction rules exclude all, non-exported components, iOS backup exclusion; token in secure storage; wipe on sign-out / termination | `tool/check_android_sources.sh` (source manifest and extraction rules, fast), merged-manifest check (CI), `test_token_not_in_localdb`, S-2j, S-2k, S-2m |
| T-I10 | Disclosure | A component exported by a dependency or a test library in the release APK | TB5 | Merged release manifest checked against an allowlist: `VektorListenerService` with `BIND_NOTIFICATION_LISTENER_SERVICE`, WorkManager services guarded by `BIND_JOB_SERVICE`/signature; any patrol/test component fails | merged-manifest CI job on the release APK |
| T-I13 | Disclosure | Test code of the `patrol` plugin (`PatrolServer`) in the release macOS or iOS app: Flutter leaves dev plugins out of release builds only on Android | TB5 | Release builds for macOS and iOS are made from a temporary copy without `patrol` in `app/pubspec.yaml` | the built binaries contain no `Patrol` symbols (phases 24, 71) |
| T-E3 | Elevation | Test seams (`SeededRandomSource`, `FakeClock`) reach production and make tokens predictable | TB1 | They live only in `testing.dart` libraries; no file under `server/lib`, `server/bin`, `app/lib`, `packages/*/lib` imports a `testing.dart` (except the `testing.dart` files themselves) | static check (§13) |
| T-S5 | Spoofing | A forged image is deployed, or a forged app is downloaded | TB6 | Keyless signature bound to `release.yml` and a `v*` tag, checked before the deploy; signed APK and checksums (`docs/deploy.md` §5, §6) | S-31c |
| T-I11 | Disclosure | The APK signing key is stolen by a build dependency | TB6 | Key only in the `sign` job, which runs no project code; approval; `sign` and `publish` take the files of other jobs by artifact id, and only the expected ones | `static` CI job: `ANDROID_*` only in `sign`, which has only its known steps |
| T-S6 | Spoofing | A client forges its address for the sign-in log or the limit | TB7 | nginx sets `X-Forwarded-For`; the server trusts only nginx | `test_xff_ignored_from_untrusted_peer`, `docs/deploy.md` §10 |
| T-E4 | Elevation | Someone else starts a deploy or takes the deploy secrets | TB8 | Private project with one member, protected branch, identity bound to it | `docs/deploy.md` §10 (unprotected branch, job log) |
| T-D4 | DoS | A failed or killed deploy leaves no working version | TB8 | Both images on the node before the destroy, `last_good` in the container description | S-31a, S-31d |
| T-I12 | Disclosure | Another application's role reads the database, or `vektor` reads others | TB9 | `CONNECT` revoked, `pg_hba.conf` per role, database and address | `docs/deploy.md` §10 |
| T-T6 | Tampering | A cut dump replaces good ones; a restore brings back deleted accounts or old passwords | TB9 | Full read before rotation; restore steps 2, 5 and 6 | S-32a, S-32c |
| T-E2 | Elevation | A pair member acts for the other | TB2 | `AnswerInvitation` only by the invitee; Sharing handlers write only pair tables; transaction links only to own transactions | `test_inviter_cannot_accept_own_invitation`, `test_partner_edit_does_not_write_member_transactions` |

### Residual risks
| Risk | Why accepted |
|---|---|
| The administrator with DB access can read everything; `reset-password` is a visible takeover path | Self-hosted; spec limits only the console commands (UC-27); the reset ends all sessions, so the user notices |
| `LocalDb` and originals on the phone are not encrypted beyond the OS sandbox | Accepted by the user (2026-12-08): device lock and app sandbox; key management would add a feature not in the spec |
| Web client keeps the token in browser storage | Accepted by the user (2026-12-08): Flutter web renders to canvas (no user HTML); CSP and COOP/COEP headers — `docs/deploy.md` §3; cookies would add CSRF handling |
| `InvitePartner` reveals whether a login exists and its primary currency (AC-104, AC-119) | Required by the spec messages; ≤ 10 users who know each other |
| A joint payer can record and edit amounts that change my everyday spending (UC-23.3, AC-66) | Spec: no confirmation by the second; every edit is in `shared_history` |
| pdfium memory-safety bugs on a malicious PDF | Version pinned, on the web updated by hand (§14); built without JavaScript and XFA; on the web inside the WebAssembly sandbox; the file is one the user picked |
| A malicious PDF takes the memory: pdfium unpacks an attachment before its size is known, up to its own limit of 1 GB (a file of 3 KB took 1.9 GB on macOS), and builds all objects of a page before their number is known (2 KB with 8 million texts took 2.1–2.8 GB, also with the limit of characters; two million, which are still accepted, 1.0–1.3 GB). Then `tooLarge`, or the file opens when the texts lie on each other; a phone can end the app | The file is one the user picked; nothing is lost, records are in the outbox |
| On a device a call of pdfium cannot be interrupted, and a killed one leaves its memory until the app is closed | The user gets the timeout, the next PDF does not hang (§4.6 `ParseRunner`); if the call never ends, PDFs open again after a restart of the app |
| Deleted data stays in DB backups until rotation | 14 daily dumps, gone within 15 days while backups succeed (`docs/deploy.md` §8); the user is told (AC-199) |
| A stranger who knows a login can keep its sign-in locked (T-D3) | User decision, 2026-12-23: signed-in devices keep working; hard-to-guess logins |
| Cloudflare can read the traffic and keeps connection metadata, including client addresses | User decision, 2026-12-23: public access without a VPN |
| The export file is plaintext JSON wherever the user saves it (TB5) | Required by the spec (UC-25.6: readable without the app); the user picks the location (user decision U3) |
| `notification_key` is an unsalted SHA-256 of a low-entropy Android key | It only links hold and posting of one user; the key reveals no text (accepted) |
| An authenticated user can repeat 10,000-line previews | Body and line limits, one user's commands serialized by the lock; ≤ 10 users |
| No Dart SAST beyond the analyzer and semgrep rules | None exists for Dart; rules below are mandatory |
| A re-signed `.p7s` passes (D-13) | No trust store in scope |
| Short literals (≤ 24 chars) of a notification may remain in a template regex | User decision U5; long fragments are stripped |
| A stolen token can lock its owner out for 15 min by sending wrong current passwords | User decision V3; the lock is short and the owner can terminate the session from another device after it |
| A password change wipes other devices' unsent records and originals without a warning | User decision V2; stated in spec UC-1.6 |
| A lost device that never contacts the server again is never wiped | Wipe happens on the next request; OS device lock is the protection |
| Android listener behaviour on vendor firmware | Emulator covers the logic (S-1, S-13, S-14); real firmware only by M-1 |

### CI security checks
| Check | Tool |
|---|---|
| Lint and semgrep (no Dart SAST exists) | `dart analyze --fatal-infos` with `lints/recommended` and `avoid_dynamic_calls` (all packages); `semgrep` with local rules, mandatory: no interpolation in the `sql` argument, `badCertificateCallback`; Android `./gradlew :app:lint` (only our module: lint of the whole project also checks the `patrol` plugin and fails on its code) |
| Forbidden code | grep: `badCertificateCallback`, `flutter_hooks`, `package:postgres` imports outside `server/lib/src/store/`; `tool/code_rules.dart` incl. `scoped_db_query_outside_store` (D-17), `sql_not_constant` (T-T5), `system_clock_or_random` (system clock and `Random` in `server/lib`); `tool/check_android_sources.sh` on the source manifest and the extraction rules: `allowBackup="false"`, `fullBackupContent="false"`, `dataExtractionRules` excluding every domain from cloud backup and device transfer, `exported="false"` except the launcher activity and the listener |
| Dependencies | `osv-scanner` on every `pubspec.lock`, the Gradle lockfile (Gradle dependency locking on) and the npm lockfile of the web check; `pdfium_dart` and `pdfium_flutter` pinned; Renovate for updates |
| Test fixtures | Luhn check fails on any 13–19 digit number that passes Luhn in `**/fixtures/**` (no real card numbers) |
| Secrets | `gitleaks` on the files and on every commit of the pull request |
| Merged release manifest | CI job on the release APK (`apkanalyzer manifest print`) against the allowlist of T-I10; package `app.vektor`; `INTERNET`, `POST_NOTIFICATIONS` (from phase 48), `allowBackup="false"` and extraction rules present; no permission besides these two and the own one of `androidx.core` (so no `QUERY_ALL_PACKAGES`), no `debuggable`, `testOnly` or cleartext traffic |
| Test seams | No file under `server/lib`, `server/bin`, `app/lib`, `packages/*/lib` imports a `testing.dart` (except the `testing.dart` files themselves) |
| Image, CI token scope, release signing | Trivy, per-job token permissions, protected environment `release` — `docs/deploy.md` §5 |

## 13. Scenarios (tests)

Steps of every row are in `docs/scenarios.json`; each row is one test whose name starts with its ID (`test('S-17f: same file again …')`); `scenarios.py tests app server packages` must find every e2e / integration ID. Every AC of the spec is in exactly one row (one level per AC). Security tests of §12 carry no AC tag: the row owns the AC.

**Levels and runners.**
- **e2e** — against the real `server` binary on the test database. UI flows: Flutter `integration_test` (`app/integration_test/`, Linux desktop build under xvfb in CI). Android notification path (S-1, S-1d, S-1g, S-1k, S-2m, S-13, S-14): Patrol on an Android emulator; S-14 seeds `last_notification_at` on the server (the banner) and the last caught time in the `RawInbox` file on the phone (the system notification), and runs the periodic WorkManager job that starts `SilenceWorker` through the WorkManager test driver; notification access is granted/revoked with `adb shell cmd notification allow_listener / disallow_listener`, `POST_NOTIFICATIONS` with `adb shell pm grant`, notifications are posted by a test helper app. Multi-device and offline flows (S-28*): two `vektor_sync` clients with `MemoryReplicaStore` (`server/test/e2e/`). UC-27 (S-29*): runs `vektor-admin` and checks output and exit code.
- **integration** — `server/test/integration/`: `CommandService` / HTTP routes against PostgreSQL `TEST_DATABASE_URL` (name must end with `_test`; tables truncated before each test). Client capture harness `app/test/integration/`: `FakeNotificationChannel` → `NotificationIngest` → in-memory drift `LocalDb` → `SyncEngine` → the test server (S-1e, S-1h, S-18d, S-26c); with a recording test server it also proves what leaves the device (S-1i, S-17g).
- **unit** — pure logic: `server/test/engine/` (`FeedBuilder.build`, calculators, matchers on `UserState` fixtures), `packages/*/test/`, `app/test/` (parsers, unpacker, `ProvisionalFeed`, widget tests for empty states and dialogs), `app/android/…/test/` (JVM test of the `SilenceWorker` episode rule).
- **security** — `server/test/security/` (HTTP against the test server) and the §12 test names; S-1i and S-17g (what leaves the device) run in the client capture harness with a recording test server.
- **ops** — release, deploy, backup and monitoring: proven by the checks of `docs/deploy.md` §10, not by application tests.
- **static** — build-time checks with no runtime (S-3f and the static checks below).
- **manual** — M-n below, each with the reason it cannot be automated.

**Doubles and contract tests.** Doubles only at external boundaries: `FakeClock`, `SeededRandomSource`, `FakeNotificationChannel`, `FakePdfReader`, `FakeFileAccess`, `MemoryReplicaStore` (seams in `package:vektor_core/testing.dart` and per-package `testing.dart`, never imported by production entrypoints). Each has a contract suite that the real implementation also passes: `ReplicaStore` suite (`LocalDb`, `MemoryReplicaStore`); `PdfReader` suite (`PdfiumReader` on desktop `flutter test`, `FakePdfReader`); `FileAccess` suite (`PlatformFileAccess` in `integration_test` on desktop, `FakeFileAccess`); `NotificationChannel` suite (`FakeNotificationChannel` in `flutter test`, the MethodChannel implementation in Patrol on the emulator).

**The same numbers on both sides.** `PayoutPlan` counts on the device what the server counts after the confirmation. `server/test/integration/payout_plan_test.dart` gives it the rows and the feed of the real server on random plans (chains of 6 payouts with transfers made early, purchases from the pots and the cushion and their cancellation, goals that are closed, changed amounts, carried items, marks, another day of the payout, cuts and what is left over), confirms what the app would send, and compares the open items, what is not allocated, the cuts and the room of each goal. It lives with the server because only there are the clock and the database under control; it imports the pure files of the app. What changes the rules of `Forecaster`, `PeriodClosing` or `SavingsLedger` is added to these chains. Expenses on events (`EventSpend`) are not in them yet: no command makes them; the phase that adds one adds them here.

**Determinism.** Time only from `Clock` (server and client; `FakeClock` in tests, the e2e server takes a fixed `Clock` only through test seeding of rows, never through configuration). E2e tests of the app seed through `server/test/support/seed_server.dart`: a helper process on 127.0.0.1, started next to the server under test and never part of the image, that creates users through `AuthService` (`POST /users`, its address is `VEKTOR_SEED_URL`), fills the reserve (`POST /reserve-entries`) and writes rows through store functions with `ChangeLog.record` and a rev bump — without the bump the server would answer from its feed cache. Clients see the rows at their first sync or at the next long-poll (≤ 25 s). Randomness only from `RandomSource` (`SeededRandomSource` in tests); each test creates its own users and data; no `sleep` — tests wait for a condition (a sync batch with `rev ≥ n`, a widget finder) with a timeout; a flaky test is a bug, fixed, not retried.

**Static checks** (lefthook and CI): `dart format --set-exit-if-changed`, `dart analyze --fatal-infos`, `tool/code_rules.dart` (no `flutter_hooks`, no side effects in `initState` / `didChangeDependencies`, D-16), rule `scoped_db_query_outside_store` (D-17), no import of a `testing.dart` from any production library (T-E3), ARB completeness (`flutter gen-l10n` with an untranslated-messages file that must be empty — S-3f, AC-176), the §12 CI security checks; the merged release manifest check runs in CI on the release APK (T-I10).

**Performance with a budget.** Only spec numbers: S-1 asserts "can spend" changes within 5 s on the emulator (AC-16); S-28 asserts B sees the records within 1 min (AC-48); `bench_preview_1000_lines` (desktop, CI) fails above 10 s. Phone numbers on the reference phone are M-2.

**Where and when.** Pre-commit (lefthook): format, analyze, static checks, unit tests of changed packages. CI on every MR: everything else — unit, integration and e2e (each job has its own PostgreSQL service container), security, contract, the preview benchmark, golden tests after the UI phase; Patrol on the Android emulator (GitHub-hosted runner with KVM). Jobs — `docs/deploy.md` §5. Live tests: none (no external APIs). No pre-push hook.

| ID | Scenario | Level | AC | Expected |
|---|---|---|---|---|
| S-1 | A bank notification updates "can spend" (UC-12, UC-8) | e2e | AC-16 | expense 30 below the threshold recorded as everyday; "can spend" on screen is 30 lower within 5 s; review queue unchanged |
| S-1a | ↳ no connection | unit | — | record stays in the outbox; feed shows "can spend" 30 lower, marked provisional; sent once later (S-28) |
| S-1b | ↳ offline: unsent hold 45, then unsent posting with the same key | unit | — | provisional balance 45 lower once: the unsent posting replaces the unsent hold |
| S-1c | ↳ amount at or above the threshold | integration | AC-32, AC-163 | review item "large", no everyday transaction; balance from the text recorded; exactly 200.00 queued, 199.99 everyday; same edge for a snapshot discrepancy |
| S-1d | ↳ template did not match, or hidden content | e2e | AC-33 | unrecognized item in the queue, full text only on this phone; a hidden-content notification creates nothing |
| S-1e | ↳ same notification again, reused key, hold then posting | integration | AC-34, AC-148 | re-delivery: one transaction; same key with another time: two (client capture harness) |
| S-1f | ↳ notification carries a balance | unit | AC-72, AC-73 | balance 950 in both cases, not 900 |
| S-1g | ↳ app removed from the chosen apps | e2e | AC-174 | no original, no transaction, no queue item; earlier transactions and originals remain |
| S-1h | ↳ original older than 90 days | integration | AC-175 | 90 days old: in preview and re-run; 91 days: deleted, its transaction remains |
| S-1i | ↳ what reaches the server | security | AC-63 | no notification text in any outgoing command, review item or template (capture harness with a recording test server) |
| S-1j | ↳ item viewed on a device that did not catch it | unit | AC-177 | item without text, "text on device <name>" with the catching device's name |
| S-1k | ↳ app not chosen | e2e | AC-190 | no saved text, no transaction, no queue item |
| S-1l | ↳ posting after a hold (notification or statement) | integration | AC-178 | merge "hold -> posting" offered; balance changes by 45 once until decided |
| S-1m | ↳ snapshot differs from the calculated balance | integration | AC-127 | unknown 250 queued, 50 everyday; 50 + 50 everyday; unknown inflow 300; open hold counted: no item |
| S-1n | ↳ UI closed, phone rebooted (M-1.2) | manual | — | notification still caught and recorded; reason: process death and reboot behaviour differ per vendor firmware |
| S-1o | ↳ reference phone (M-2.3) | manual | — | can spend changes within 5 s; reason: the spec number is defined on the reference phone |
| S-2 | Sign in with a temporary password and set a new one (UC-1) | e2e | — | only the password change is allowed until a valid new password; then the feed (or setup) opens and the device is in the device list |
| S-2a | ↳ wrong password 5 times | integration | AC-1 | same "wrong login or password" for both; the 6th attempt within 15 min is rejected even with the correct password, retry time shown |
| S-2b | ↳ server unavailable or wrong address | e2e | AC-70 | "server unavailable", no session; reopened sign-in shows the address and login |
| S-2c | ↳ server busy hashing other passwords | integration | — | 429 "server busy, try again later"; attempt not counted |
| S-2d | ↳ wrong current password 5 times (password change or account deletion) | integration | AC-155 | sign-in and these actions locked 15 min; 6th attempt with the correct password rejected; "server busy" not counted |
| S-2e | ↳ new password too weak | integration | AC-149 | 9 chars, = login, = temporary rejected with the reason; 10 chars accepted; until then every other request gets "change the password first" |
| S-2f | ↳ temporary password older than 72 h | integration | AC-152 | "temporary password expired, ask the administrator"; works after a new reset |
| S-2g | ↳ session terminated in the device list or idle 90 days | integration | AC-3 | next request from that device requires sign-in |
| S-2h | ↳ password changed on another device | integration | AC-151 | B's next request requires sign-in; A stays signed in |
| S-2i | ↳ exactly at a time limit | integration | AC-166 | lock: 14:59 rejected, 15:00 accepted; temporary password: 71:59 works, 72:00 expired; idle: 89 d 23 h works, 90 d sign-in; auth log rows > 90 days purged; throttle rows purged 1 day after the lock |
| S-2n | ↳ failed-attempt count after success or after a lock | integration | AC-187 | count resets after a successful sign-in, after a correct current password (password change, account deletion) and after the lock ends |
| S-2j | ↳ user signs out with unsent records | e2e | AC-144 | "3 unsent records will be lost"; cancel keeps them and they are sent later; no warning without unsent records |
| S-2k | ↳ session ended elsewhere or expired | e2e | AC-150 | signed out or terminated: local data, originals and outbox gone; idle expiry: data kept and sent after sign-in |
| S-2m | ↳ session ended on Android | e2e | — | RawInbox cleared, watched packages empty, capture engine stopped (Patrol) |
| S-2l | ↳ A's session uses B's ids | security | AC-2 | notFound for every command type (list derived from the sealed Command type; a type without a foreign-id fixture fails the test); reads return only A's and A's pair rows; nothing changed |
| S-3 | Initial setup (UC-2) | e2e | — | language, currency, time zone, modules, accounts with balances and the threshold saved; the feed opens in the initial period |
| S-3a | ↳ setup interrupted after the accounts | integration | AC-5 | next sign-in resumes at the threshold step; accounts kept |
| S-3b | ↳ no accounts, or no income yet | unit | AC-4 | one empty state "add an account and the current balance"; with an account but no income: balances, can spend, "set up payouts" |
| S-3c | ↳ second currency without the module | integration | AC-71 | CreateAccount rejected (secondCurrencyModuleOff); after enabling: allowed, second threshold field appears |
| S-3d | ↳ language changed on one device | integration | AC-51 | the other device's next sync batch carries the language (ARB completeness: S-3f) |
| S-3e | ↳ time zone changed | integration | AC-87 | dates of closed periods and transactions unchanged; days until payout recalculated |
| S-3f | ↳ a text missing in one language | static | AC-176 | build fails (flutter gen-l10n untranslated-messages file not empty) |
| S-4 | Set the payout schedule and expected income (UC-3) | e2e | AC-6 | every payout from date D shows the corridor 1,800-2,400 |
| S-4a | ↳ effective date in the past, payout delayed | integration | AC-76 | delayed payout and later ones change, confirmed snapshot does not; date before the period: "closed periods are not rewritten" |
| S-4b | ↳ income 0 from a date | unit | AC-7 | 0 on later payouts; first cautious Fk < 0 marked "short by N" |
| S-4c | ↳ payout day changed | integration | AC-156 | next expected payout keeps its date, the one after moves; first schedule applies at once |
| S-4d | ↳ payout day on a weekend | integration | AC-52 | expected date stays the 15th; confirming on the 17th starts the period on the 17th |
| S-4e | ↳ payout day 31 or an item on the payout date | unit | AC-168 | Jan 31, Feb 28 (29), Mar 31, Apr 30; a payment on the payout date is in the new period |
| S-4f | ↳ income as rate x hours | unit | AC-160 | 10.25 x 0.5 = 5.12, 10.35 x 0.5 = 5.18 (half to even) |
| S-4g | ↳ one-off other income | unit | AC-53 | balance and can spend grow; no new period; not in the forecast |
| S-4h | ↳ cautious above usual | unit | — | cautiousAboveUsual: "cautious income cannot be greater than usual", nothing saved (PlanItemData.validate) |
| S-5 | Add a mandatory payment and mark it paid (UC-4) | e2e | — | the payment is subtracted from can spend until marked paid, then it is not |
| S-5a | ↳ a matching transaction appears | unit | AC-79, AC-164 | offered within 5 % and +-3 days (both ends included), not beyond; transfer and duplicate windows likewise; unpaid until confirmed |
| S-5b | ↳ period's actual everyday spending | unit | AC-78 | 800; a transfer between everyday accounts changes nothing |
| S-5c | ↳ everyday spending hint | unit | AC-54, AC-140, AC-192 | 900 reduces every Fk; hint = average of closed periods, "not enough data" with only the initial one closed |
| S-5d | ↳ next period's payment paid while the payout is delayed | integration | AC-141 | after confirmation it is paid in the new period and not everyday spending; unpaid one is not in the closing list (late and early payout) |
| S-5e | ↳ skipped payment brought back | integration | AC-197 | unpaid and subtracted from can spend again; rejected in a closed period |
| S-6 | Yearly events, the "people and unexpected" line and the reserve (UC-5) | e2e | AC-90 | reserve account chosen among everyday primary accounts (payout account by default); the reserve reduces can spend |
| S-6a | ↳ event given by month | unit | AC-10 | falls into the period with the 1st of the month; only that Fk drops by 300 |
| S-6b | ↳ line hint | unit | AC-11 | hint 200; line unchanged until accepted |
| S-6c | ↳ line not set | unit | AC-12 | warning about an overstated forecast |
| S-6d | ↳ period closes with unspent line | integration | AC-60 | reserve +180, cushion unchanged |
| S-6e | ↳ large expense above the line | unit | AC-61 | line 300 used, reserve 100, 80 left; coverage visible |
| S-6f | ↳ covered expense of a closed period deleted | integration | AC-115 | closed snapshot unchanged; reserve +120 with was -> became |
| S-6g | ↳ expense larger than line and reserve | unit | AC-188 | line 300 and reserve 100 used; uncovered 100 reduces can spend; cushion unchanged |
| S-7 | Create a savings pot and deposit a contribution (UC-6) | e2e | AC-81 | can spend 300 lower as undeposited until the transfer; the assigned transfer adds 300 and the line disappears |
| S-7a | ↳ no savings account | integration | AC-114 | needsSavingsAccount: "savings pots and the cushion need a savings account"; form available after creating one |
| S-7b | ↳ contribution of a "by a date" or asap pot | unit | AC-84, AC-146, AC-130 | 400 / 600; 333.34 x 2 then 333.32, per day 33.33; 0 when reached, asap capped at missing |
| S-7c | ↳ pot not on track | unit | AC-27 | marked "not on track"; date and amount unchanged |
| S-7d | ↳ deadline passes unreached | integration | AC-85 | delayed last payout still counted; next confirmation marks "deadline passed, 800 of 1,200", contribution 0 |
| S-7e | ↳ asap goal far away | unit | AC-30 | dates usual and cautious; "not earlier than in 12 payouts" |
| S-7f | ↳ cushion full | unit | AC-89 | contribution continues, accumulated passes the size |
| S-7g | ↳ transfer matches a rule or merges | integration | AC-82, AC-113, AC-126 | assigned once by the rule, "cancel assignment" restores; merged sides counted once; merged own transfer not everyday |
| S-7h | ↳ one transfer split between pots | integration | AC-134 | X +300, Y +200, balance counted once |
| S-7i | ↳ set aside more than in the account | unit | AC-62 | "set aside more than is in the account: 200" |
| S-7j | ↳ goal date in the past | integration | — | goalDateInPast, nothing saved |
| S-8 | Open the payout feed (UC-7) | e2e | AC-8 | 12 payouts, each with the income corridor, deductions by group and Fk usual and cautious |
| S-8a | ↳ forecast arithmetic | unit | AC-77, AC-9 | F0 = 100, F1 = 300, F2 = -200 "short by 200"; a large 200 lowers every Fk |
| S-8b | ↳ payout delayed | unit | AC-128 | delayed payout is k = 1 with 11 after it; F1 from its expected income |
| S-8c | ↳ balance older than 3 days | unit | AC-186 | exactly 72 h: no mark; 72 h 1 min: "updated N days ago", "enter balance" and "by the balance as of" |
| S-8d | ↳ reference phone, 5-year account (M-2.1) | manual | — | feed with one scenario opens within 1 s from cache; reason: the spec number is defined on the reference phone |
| S-9 | See "can spend" and its breakdown (UC-8) | e2e | AC-13 | "until payout 400, per day 80"; the breakdown lists the four terms |
| S-9a | ↳ result negative | unit | AC-15 | negative number shown, not 0 |
| S-9b | ↳ expected payout not confirmed | unit | AC-14 | can spend unchanged by a cent |
| S-9c | ↳ payout delayed | unit | AC-55, AC-137 | payday itself: no per day, "until payout: X" without "delayed"; from the next day: no per day, "payout delayed, until payout: X"; items after the expected date in payout 1 |
| S-9d | ↳ events and payments partly settled | unit | AC-131 | 180 / 0 for the event; paid payment not subtracted |
| S-9e | ↳ debts | unit | AC-56 | my debt -150; repayment to me only in F1 |
| S-9f | ↳ snapshots of different kinds and sources | unit | AC-57, AC-124, AC-125, AC-74 | freshest snapshot wins (statement = end of day); holds subtracted once; statement lines up to the snapshot day change nothing |
| S-9g | ↳ balance older than 3 days | unit | — | "by the balance as of <date>" (edge: AC-186) |
| S-10 | Confirm a payout: close the period, allocate (UC-9) | e2e | — | previous period closed with marks; new period open with the allocation and fixed contributions; feed shows it |
| S-10a | ↳ confirmation cancelled midway | e2e | AC-92 | nothing sent, period not opened, feed shows "payout awaiting confirmation" |
| S-10b | ↳ same payout confirmed again (double tap, two devices at once, statement repeat) | integration | AC-17 | existing payout returned; one payout, one period |
| S-10c | ↳ items left open at closing | integration | AC-18, AC-19, AC-83 | skipped / not marked stay in N; carried appears only in N+1; undeposited asap: skip / carry / transfer happened |
| S-10d | ↳ payout below the plan | integration | AC-20 | "short by 300", cut offer from the end; nothing cut without confirmation |
| S-10e | ↳ payout above the plan | integration | AC-58 | 200 not allocated; "to the cushion" adds a planned contribution only |
| S-10f | ↳ no payout, inflow later | integration | AC-91, AC-116, AC-129 | payout 0 on the expected date; "is this the delayed payout?" only for a large non-transfer inflow; yes = 0 -> 1,900 |
| S-10g | ↳ linked transaction replaced or amount corrected | integration | AC-117, AC-93 | same amount: snapshot unchanged; different amount or correction needs a reason, "2,000 -> 1,800", short by 200 |
| S-10h | ↳ first payout after the initial period | integration | AC-122 | no closing list, no reserve, no undeposited or line in the initial period; no forecast -> fact |
| S-10i | ↳ expected income changed after confirmation | integration | AC-21, AC-59 | closed snapshot unchanged: "forecast 1,800-2,400 -> fact 2,100" |
| S-10j | ↳ withdrawal or balance change within the period | integration | AC-22 | by-date contribution fixed at period open does not change |
| S-11 | Revise a plan item with a date and a reason (UC-10) | e2e | AC-23 | the history shows date, reason, was -> became |
| S-11a | ↳ effective date before the current period | integration | AC-95 | "closed periods are not rewritten" |
| S-11b | ↳ latest version undone | integration | AC-96 | item back to was, undo in history; unavailable after the next period opens |
| S-11c | ↳ closed period viewed after a revision | unit | AC-24 | former amount shown |
| S-11d | ↳ one-off skip of a contribution | integration | AC-25, AC-26 | asap: date shifts one payout, contribution unchanged; by date: N+1 contribution grows; no version |
| S-11e | ↳ new item created | integration | AC-94 | saved without reason, history "added" |
| S-11f | ↳ change without a reason | integration | — | reasonRequired, nothing saved |
| S-12 | Withdraw from the emergency cushion (UC-11) | e2e | — | accumulated lower, status "recovering", reason, was -> became and recovery date shown |
| S-12a | ↳ spend from a pot within its accumulated | integration | AC-28 | 800 -> 300; no withdrawal, no version |
| S-12b | ↳ spend above the accumulated | integration | AC-86 | warning first; pot 0, 200 large expense in history |
| S-12c | ↳ withdrawal without a reason / later income change | integration | AC-29 | reasonRequired; frozen was -> became and recovery date; contribution unchanged |
| S-12d | ↳ withdrawal cancelled | integration | AC-88 | accumulated and status restored, transaction back in the queue, history entry |
| S-13 | Connect bank notifications on Android (UC-12) | e2e | AC-31 | "access not granted" at the stopped step; after access is granted (adb on the emulator) "access granted" without restart; source saved for this device |
| S-13a | ↳ vendor firmware: restricted settings, battery, autostart (M-1.1) | manual | — | steps and hints match the real phone; reason: these system screens differ per manufacturer and cannot be driven in CI |
| S-13b | ↳ another user on the same phone binds the same app | integration | AC-184 | device taken from the session; A's source unchanged, B sees only its own |
| S-14 | Notice notification-listener silence (UC-13) | e2e | AC-35 | access revoked: banner "bank notifications are not being read"; more than 3 days without notifications (seeded last notification time, periodic WorkManager job run by its test driver): banner and, with notifications allowed, exactly one system notification |
| S-14a | ↳ silence episode logic | unit | — | one notification per episode; a new notification starts a new episode (JVM test of SilenceWorker logic) |
| S-14b | ↳ user hides the warning | integration | — | hidden until the next notification from this app |
| S-14c | ↳ no chosen apps / not Android | unit | AC-172 | "no banking apps connected" + connect; elsewhere "only on Android"; "never" |
| S-14d | ↳ exactly at the silence threshold | unit | AC-185 | 72 h: no banner; 72 h 1 min: banner |
| S-15 | Review a large expense (UC-14) | e2e | — | the item leaves the queue on every device; the line is used |
| S-15a | ↳ queue empty | unit | — | "nothing to review" |
| S-15b | ↳ same item reviewed twice (double tap, two devices) | integration | — | alreadyReviewed treated as success; applied once |
| S-15c | ↳ assignment changed later | integration | AC-121 | X -300, cushion +300; history "assignment was -> became" |
| S-15d | ↳ unrecognized item on a device without its text | integration | AC-118 | dismiss: gone, no transaction; enter manually: item gone after the transaction is saved |
| S-15e | ↳ mark as everyday | integration | AC-189 | leaves the queue without assignment; in everyday spending |
| S-15f | ↳ item still waiting | unit | AC-191 | in balance and can spend, not in the hints |
| S-16 | Enter an expense manually (UC-15) | e2e | AC-49 | saved in at most 3 taps with defaults; feed updated |
| S-16a | ↳ balance entered instead | integration | AC-80 | +30: everyday -30; +500: inflow queued; -500: large expense queued |
| S-16b | ↳ amount 0, date tomorrow or in a closed period | integration | AC-97 | zeroAmount / futureDate rejected; closed period: saved after warning, its everyday spending grows, snapshot unchanged |
| S-16c | ↳ double tap or resend after a lost response | integration | — | one transaction (same command id) |
| S-16d | ↳ offline expense arrives after a balance entered elsewhere | integration | AC-138 | unknown 300 reduced to 0 and leaves the queue; balance 700; the expense counted once with its own kind |
| S-16e | ↳ it arrives after the unknown was already reviewed | integration | AC-194 | merge with the reviewed unknown offered; nothing reduced or double counted until decided |
| S-16f | ↳ request body over the limit | security | — | 413 above 1 MiB (16 MiB for import routes); nothing written |
| S-16h | ↳ largest legal import preview | integration | — | 10,000 lines of 1,000 characters pass POST /v1/import/preview without 413 (edge of AC-169) |
| S-16g | ↳ field too long, 21 splits or amount above 10^15 | security | — | 422 invalidPayload(field), nothing written |
| S-17 | Import a statement (UC-16) | e2e | AC-99 | preview shows 97 lines and 3 unparsed with numbers; "import the rest" records 97; snapshot and import stored |
| S-17a | ↳ PDF needs a password | unit | AC-36 | wrong: "wrong password", nothing sent; right: parsed; password never stored, asked again |
| S-17b | ↳ .p7s container | unit | AC-37 | unpacked and parsed without external tools |
| S-17c | ↳ .p7s signature invalid | unit | AC-98 | "signature invalid"; nothing sent without "import anyway" |
| S-17d | ↳ file too large | unit | AC-154, AC-169 | 25 MB / 12,000 lines rejected before preview; exactly 20,000,000 bytes and 10,000 lines accepted |
| S-17e | ↳ file not recognized or corrupted | unit | — | "could not read the file: <reason>", nothing sent |
| S-17f | ↳ same file again or an overlapping statement | integration | AC-38, AC-158 | same file: "already imported on <date>"; overlap adds only new lines; identity without ids by account, date, amount, description, occurrence; re-issued description -> candidate; the same bank id on two accounts: both recorded |
| S-17g | ↳ what reaches the server | security | AC-64 | only ImportLines, snapshot and import details; no unparsed lines, header or footer |
| S-17h | ↳ statement balance with lines of the snapshot day | integration | AC-139 | line not included in the 12:00 snapshot; no unknown; 300 counted once |
| S-17i | ↳ line settles an unknown of the same day | integration | AC-142 | unknown 300 -> 0; statement compared as 1,000; no unknown inflow; the line queued as large |
| S-17j | ↳ imported on the web | unit | — | password PDF with attachment parsed in the Web Worker (flutter test --platform chrome) |
| S-17k | ↳ parsing takes longer than 30 s | unit | — | "could not read the file: timeout", nothing sent |
| S-17l | ↳ container expands beyond 100 MiB | unit | — | "could not read the file: too large", nothing sent |
| S-17m | ↳ reference phone (M-2.2) | manual | — | 1,000-line preview within 10 s; reason: the spec number is defined on the reference phone |
| S-18 | Create a notification template with the form (UC-17) | e2e | AC-39 | a field change updates the preview at once; template synced; exported file has no accounts, amounts, samples or ids; import asks for an account |
| S-18a | ↳ template with an error | unit | — | field error, not saved (TemplateValidator) |
| S-18b | ↳ template file corrupted or incompatible | unit | — | "template not read", nothing changes |
| S-18c | ↳ template deleted | integration | AC-100 | recorded transactions remain; next notification from the app is unrecognized |
| S-18d | ↳ re-run with the corrected template | integration | AC-101, AC-157 | only new transactions; unrecognized items resolved; dismissed stays dismissed; replaced -> duplicate of the manual entry |
| S-18e | ↳ re-run on a device without saved notifications | unit | — | "there are no saved notifications on this device" |
| S-18f | ↳ regex too slow | unit | — | ParseRunner kills it after 1 s; notification unrecognized |
| S-19 | Merge a notification with its statement line (UC-18) | e2e | — | notification 45 and statement line 45 two days later shown as "looks like the same"; after merge one transaction |
| S-19a | ↳ merge, different, unmerge | integration | AC-40 | merge keeps the review assignment; "different" never offered again; unmerge restores both |
| S-19b | ↳ balance before the decision | unit | AC-75 | 45 once; 90 after "different" |
| S-19c | ↳ purchase currency differs, or other identifiers | unit | AC-103, AC-123 | 54.00 vs 50.00 (7.4 %) offered, 56.00 or 4 days not; different notification ids: no candidate |
| S-19d | ↳ hold without posting for long | integration | AC-102, AC-165 | more than 14 days: marked on the 15th day, not on the 14th; cancelled by bank: available +hold |
| S-19e | ↳ candidate also matches a transfer rule | integration | AC-170 | not assigned, not queued as large while undecided; different: rule assigns; merge: cushion +100 once |
| S-19f | ↳ statement transaction id matches | integration | — | merged without a question |
| S-20 | Turn on and apply a what-if scenario (UC-19) | e2e | AC-45 | a second layer appears, main forecast and can spend unchanged; apply creates a plan version with a reason, the scenario is then off and still in the list |
| S-20a | ↳ change refers to a deleted payment or a closed period | integration | AC-108 | deleted payment: marked "not applicable", ignored in the layer and on apply; change dated before the current period: apply refused with closedPeriodsNotRewritten, plan and scenario unchanged |
| S-20b | ↳ no scenarios | unit | — | empty state with an example |
| S-21 | Record a loan and its repayment (UC-20) | e2e | — | counterparty shows "owed to me 200", then 0 "closed" |
| S-21a | ↳ lent and fully repaid | integration | AC-43 | balance 0, "closed"; neither record is period income or expense |
| S-21b | ↳ repayment larger than the debt | integration | AC-105 | warning about 50 the other way; then "I owe 50" |
| S-21c | ↳ expected date passed | integration | AC-106 | "overdue"; repayment to me leaves the forecast; my debt still in can spend |
| S-21d | ↳ counterparty with a nonzero balance | integration | AC-132 | only "archive"; records stay in history |
| S-21e | ↳ no debts, links or pair records yet | unit | AC-173 | the three empty states with their actions |
| S-22 | Record an exchange into the second currency (UC-21) | e2e | — | both amounts and the rate 22.5 kept; the period shows "exchange into the second currency: 400" |
| S-22a | ↳ rate and separation | integration | AC-44 | rate stays 22.5; second-currency accounts outside can spend, forecast and hints |
| S-22b | ↳ sides reviewed as an exchange, or one side only | integration | AC-107 | merged into one event; one side without the second amount: exchangeNeedsBothAmounts |
| S-22c | ↳ manual exchange without transactions | integration | AC-136 | one event with both amounts; missing amount or account rejected |
| S-22d | ↳ amounts that do not divide evenly | integration | AC-193 | 400.00 and 9,001.00 stored exactly; rate kept as the pair |
| S-23 | Link two users for shared expenses (UC-22) | e2e | — | B sees the invitation and accepts; both see an empty shared ledger and nothing else of each other |
| S-23a | ↳ login not found | integration | AC-119 | "user not found", no invitation |
| S-23b | ↳ invitation to self, linked user or other currency | integration | AC-104 | rejected with the reason, no invitation |
| S-23c | ↳ before acceptance, and after the link is broken | integration | AC-42 | B sees nothing of A before; after the break no new expenses (pairBroken), history read-only for both |
| S-23d | ↳ A has pairs with B and C | security | AC-65 | A-B records invisible to C; A-C balance unchanged |
| S-23e | ↳ B declines | integration | — | A sees "declined" |
| S-24 | Record a shared expense and settle it (UC-23) | e2e | AC-41 | A's can spend -100; everyday spending 50 each; both see "B owes A 50"; settlement 50 zeroes it without expense or income |
| S-24a | ↳ the partner edits the amount | integration | AC-66 | both see 120 and "B, <time>, 100 -> 120"; balance by the new shares |
| S-24b | ↳ amount does not split evenly | unit | AC-159 | B 50.00, A 50.01; 33 % / 67 % of 100.00 = 33.00 / 67.00 |
| S-24c | ↳ shares do not add up | integration | — | sharesMismatch, nothing saved |
| S-24d | ↳ one record from two devices at once | integration | — | one saved (same command id) |
| S-24e | ↳ "what for" added and edited | integration | AC-198 | both see the text and "B, <time>, Groceries -> Dinner"; balance unchanged; empty text is saved |
| S-25 | Turn a module off and on (UC-24) | e2e | AC-46 | debts hidden from the interface and calculations, back unchanged after turning on |
| S-25a | ↳ shared expenses off while linked | integration | AC-109 | B's new record saved; A sees it and the balance after turning on |
| S-25b | ↳ second currency off | integration | AC-133 | accounts hidden; a caught notification still recorded and counted after turning on |
| S-26 | Archive an account and edit a transaction (UC-25) | e2e | AC-47 | archived account is out of can spend and the forecast; its transactions stay in history |
| S-26a | ↳ savings tied to the account | integration | AC-110 | archive and delete rejected with the list to re-tie; reserve and cushion not deletable |
| S-26b | ↳ payout, payment or rule account; nonzero balance | integration | AC-161 | accountInUse with the list; balanceNotZero until confirmed |
| S-26c | ↳ notification for the archived account | integration | AC-162 | "not bound to an account" item, no transaction, no 422: the server decides from the source even when an offline client sent parsed data (the client never sends a reason); waiting item and hold stay; re-run after binding creates it |
| S-26d | ↳ pot with money archived or deleted | integration | AC-111, AC-153 | destination asked; cushion +500 / +300; "transfer of accumulated amount" |
| S-26e | ↳ archived item restored | integration | AC-147 | visible and counted again; pot restored with 0, cushion keeps 500 |
| S-26f | ↳ transaction edited or deleted | integration | AC-112, AC-180, AC-181, AC-182, AC-183, AC-196 | one table-driven test over every UC-25 row: pot +100 with history; payout-linked deletion rejected; other income, own transfer, withdrawal, event, payment, line, debt, shared expense, settlement, hold, exchange; a transaction included in the freshest snapshot leaves the balance |
| S-26g | ↳ account with transactions deleted | integration | — | accountHasTransactions; only archive |
| S-27 | Export the data and delete the account (UC-25) | e2e | — | the JSON file is saved; the account is deleted; this device is signed out and wiped |
| S-27a | ↳ export contents | integration | AC-67, AC-171 | formatVersion 1, every list present; plain JSON; no original texts, no password hash, no token_hash, no session tokens |
| S-27b | ↳ wrong password | integration | AC-120 | nothing deleted; sign-in works |
| S-27c | ↳ after deletion | integration | AC-68 | sign-in impossible, data gone; B sees the pair ledger read-only by "deleted account" |
| S-27d | ↳ deletion screen | unit | AC-199 | widget test in both languages: cannot be undone; backups keep a copy for up to 15 days |
| S-28 | Records made offline reach the server once and another device (UC-26) | e2e | AC-48 | 5 records sent twice (dropped response) give 5 transactions; device B shows them within 1 min |
| S-28a | ↳ device was offline long | integration | AC-135, AC-167 | 31 days: "40 records sent"; 30 days or 2 days: no message (FakeClock, FlushReport) |
| S-28b | ↳ server rejects one offline record | e2e | AC-143 | "not sent: <reason>" with discard; the others sent |
| S-28c | ↳ action that needs a connection, offline | e2e | AC-69 | manual expense saved and sent later; payout, plan, review, import refused at the SyncEngine boundary and change nothing |
| S-28h | ↳ offline texts on screen | unit | AC-195 | widget test: "data as of <time>" mark, the offline expense in the feed, "server connection needed" on a refused action |
| S-28d | ↳ same setting on two devices; new device | e2e | — | latest change wins everywhere; since=0 with 2,500 entities arrives in 3 pages |
| S-28e | ↳ network error while sending | e2e | — | retried after 2, 4, ... s (cap 60 s); each record applied once |
| S-28f | ↳ database error during a command | integration | — | 503; client retries the same command id; no duplicate |
| S-28g | ↳ nothing changes for 25 s | integration | — | long-poll returns empty at 25 s; the client starts the next one at once |
| S-29 | Administrator creates a user and resets a password (UC-27) | e2e | AC-50, AC-145 | temporary password printed once, never an argument; first sign-in demands a new password; reset ends all sessions; list shows logins and dates only; auth log has user_created |
| S-29a | ↳ reset for a missing login | e2e | — | "user not found", exit code 1 |
| S-29b | ↳ login already exists | e2e | — | "login already exists", exit code 1, original account unchanged |
| S-29c | ↳ sign-in on a server without users | integration | — | "wrong login or password" (as S-2a) |
| S-29d | ↳ server starts while the database is down | e2e | — | waits and retries, then migrates and serves /health 200 |
| S-29e | ↳ sign-up or admin action through the API | security | AC-179 | no such routes: 404; app has no such screens |
| S-30 | Release: a tag builds and publishes the image and the apps | ops | — | release has the APK, desktop builds, checksums and the image digest |
| S-31 | Deploy a released image by digest | ops | — | container recreated, migrations applied, /health 200 by the public address |
| S-31a | ↳ any step after the destroy fails, or health does not become 200 | ops | — | container recreated from last_good, job red |
| S-31b | ↳ input is not exactly one digest | ops | — | job stops, the container is untouched |
| S-31c | ↳ image was not signed by release.yml | ops | — | job stops, the container is untouched |
| S-31d | ↳ the job is killed after the destroy | ops | — | the next run knows last_good and deploys |
| S-32 | Nightly backup | ops | — | readable dump on the backup disk, files older than 14 days deleted, monitor up |
| S-32a | ↳ the database must be restored | ops | — | data as of the dump; sessions ended; accounts deleted since are deleted again, changed passwords are reset |
| S-32b | ↳ no dump for 26 h | ops | — | the monitor is down |
| S-32c | ↳ the dump is cut | ops | — | not renamed, nothing deleted, no push |
| S-33 | Availability monitoring | ops | — | monitor up while /health is 200, down when it is not |

**Manual checklists** (per release, results in the MR or release notes; the rows with level `manual` above carry each item and its reason): M-1.1 = S-13a, M-1.2 = S-1n, M-2.1 = S-8d, M-2.2 = S-17m, M-2.3 = S-1o.

## 14. Out of scope · Open questions

Out of scope: everything in spec §9; deployment, TLS termination, backups, physical layout and CI pipeline — `docs/deploy.md` and the Physical diagram.

**Web PDF spike (phase 55, 2026-12-25): it works.** pdfium WASM runs inside the worker of `WorkerParseRunner`, with passwords and attachments, under the unchanged CSP (`'wasm-unsafe-eval'` was already there for SQLite); `terminate()` stops it on a timeout. Checked in Chrome on the worker itself and on the release build served by the server (`tool/web_check`).

- `pdfium_dart` and `pdfium_flutter` 0.4.4 (2026-11-17, MIT) instead of `pdfrx`: `pdfrx` 3.7.1 of the same author has no way to attachments and brings a viewer that is not needed.
- Android, Linux, macOS in tests: the build hook of `pdfium_dart` downloads PDFium 158.0.8125.0 from the GitHub release `chromium/8125` of `bblanchon/pdfium-binaries` and compares it with the SHA-256 in the package (`pdfium_archive_integrity.dart`): android-arm64 `0495e571…`, linux-x64 `e1c3ce6e…`, mac-arm64 `4939bd93…`. It also compiles a small C library, so a C compiler is needed (Android: the NDK).
- iOS and macOS apps: the XCFramework `espresso3389/pdfium-xcframework` v158.0.8125.0-20261029-150241, checksum `4e83df9e096b98963070a91e1c8fe7252d5c3a80d505e8acfda3f18ac904230d` in the package.
- Web: `pdfium.js` and `pdfium.wasm` from `pdfium-wasm.tgz` of the same release, SHA-256 `77db4ef8c9ab0ecef2af659fe7d407279a0ebacff4cfcc1b3cc28160be2abfbd` as GitHub shows it, build attestation checked with `gh attestation verify`. They are in the repository, the build downloads nothing for the web; `web_assets_test.dart` compares both with the locked version, so an update of the package fails until they are replaced by hand.
- Licenses: Apache 2.0 / BSD of PDFium and those of its parts, all in `app/assets/licenses/pdfium.txt`.
- Size: APK 64.7 → 82.9 MB with three ABIs, about 6.6 MB of it on one phone; web build 49.9 → 56.1 MB, of which 5.6 MB (2.5 MB compressed) are loaded only with the first PDF or `.p7s`.

No open questions. The forks of round 1 (D-2, D-3, D-11, D-16, residual risks for web token and phone storage, one-file design) and the spec-gap defaults (now in `docs/spec.md`: AC-143…AC-147, UC-12, UC-16, UC-25, UC-27) were decided by the user on 2026-12-08.
