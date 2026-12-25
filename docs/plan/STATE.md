# Planning state — Vektor

**Docs language:** en
**Phases:** spec ✅ · architecture ✅ · ui ✅ · deploy ✅ · implementation plan ✅   (⬜ not started, ⏳ in progress, ✅ closed, ➖ not needed)
**Current step:** build, see the Build section below

## Decisions
| Date | Decision | By | Where recorded |
|---|---|---|---|
| 2026-12-06 | Guards: react-hooks | user | ~/.config/gosyav-kit/guards.json |
| 2026-12-06 | Docs language — Russian | user | STATE.md |
| 2026-12-06 | Deploy to homelab is needed | user | STATE.md |
| 2026-12-06 | No ready-made spec; discussing based on v1 (`../vector`) and its memory | user | notes.md |
| 2026-12-06 | public: yes — the repository is open, personal details are generalized; notes.md in .gitignore | user (confirmed 06.12) | STATE.md, .gitignore |
| 2026-12-06 | Exchange rate: no hard requirements | user | notes.md |
| 2026-12-06 | Savings: savings pots + emergency cushion | user | notes.md |
| 2026-12-06 | Input: bank notifications (Android) + statement import with parser templates + manual; Open Banking not chosen | user | notes.md |
| 2026-12-06 | Accounting: "the balance is the truth", small expenses are not reviewed | user | notes.md |
| 2026-12-06 | Main screen: payout feed with a forecast | user | notes.md |
| 2026-12-06 | Several accounts on a server | user | notes.md |
| 2026-12-06 | In product v1: debts/loans, 2nd currency in isolation, shared expenses, what-if scenarios; modules can be switched on/off | user | notes.md |
| 2026-12-06 | Recommendations 1–17 accepted (idea.md Taking/Not taking), except #16 | user | idea.md |
| 2026-12-06 | Shared expenses — between two accounts (both use the app); debts with people outside the app — the Debts module | user | idea.md |
| 2026-12-06 | Goals: "by a date" — contribution grows; "as early as possible" — contribution fixed, date from the forecast; plan change — a version | user | idea.md |
| 2026-12-06 | Android — APK from releases | user | idea.md |
| 2026-12-06 | Statements — CSV + PDF (including containers) | user | idea.md |
| 2026-12-06 | OQ spec: recommended (a) + OQ-9 the reserve accumulates, RU+EN, no migration from v1 | user | spec.md |
| 2026-12-07 | Contribution is deferred — when a transfer to the savings account is visible (destination chosen during review) | user | spec.md |
| 2026-12-07 | After it is "filled", the emergency cushion keeps growing without a limit | user | spec.md |
| 2026-12-07 | "No payout" — an explicit action, amount 0, a new period | user | spec.md |
| 2026-12-07 | Administrator — console commands on the server only | user | spec.md |
| 2026-12-07 | Original notification texts — on the phone only | user | spec.md |
| 2026-12-07 | Shared expenses — only between accounts with the same primary currency | user | spec.md |
| 2026-12-07 | Reserve — only on the everyday account | user | spec.md |
| 2026-12-07 | A payout after "no payout" — an offer to correct 0→X | user | spec.md |
| 2026-12-07 | Without a savings account, savings pots/cushion are unavailable; offer to create one | user | spec.md |
| 2026-12-07 | docs/plan/research/ entirely in .gitignore | user | .gitignore |
| 2026-12-07 | A balance snapshot discrepancy from a notification/statement ≥ threshold — to the review queue as an unknown large transaction | user | spec.md |
| 2026-12-07 | Initial period from setup to the first payout: no allocation and no contributions, no "forecast → actual" | user | spec.md |
| 2026-12-07 | Example payout day in the spec — the 15th instead of the 10th | user | spec.md |
| 2026-12-07 | Initial period: year events are counted, the "for people and the unforeseen" line is not; the everyday spending plan — the full amount | user | spec.md |
| 2026-12-07 | Delayed payout: the "until the next payout" boundary — the expected date | user | spec.md |
| 2026-12-07 | A transaction arriving after a snapshot with a discrepancy automatically reduces the phantom unknown transaction; a reviewed one — a merge | user | spec.md |
| 2026-12-07 | Plan items between the expected and actual payout date belong to the new period (a consequence of the decision on the boundary by expected date) | orchestrator | spec.md |
| 2026-12-07 | Plan item membership: date ≥ min(expected, actual) payout date → new period (symmetric for an early payout) | orchestrator | spec.md |
| 2026-12-07 | Spec phase closed; next — a pause, the architecture decision is up to the user | user | STATE.md |
| 2026-12-06 | Client stack — Flutter (Android, iOS, Desktop/Web), data on own server in the homelab | user (confirmed 06.12) | notes.md |
| 2026-12-07 | Docs language switched to English; all existing docs translated | user | STATE.md |
| 2026-12-08 | Architecture phase started | user | STATE.md |
| 2026-12-08 | Server — Dart (shared models/packages with the Flutter client) | user | design.md |
| 2026-12-08 | Server DB — PostgreSQL | user | design.md |
| 2026-12-08 | Server is the source of truth for forecast/periods/balance reconciliation; client keeps a cache for viewing and a queue of offline records | user | design.md |
| 2026-12-08 | Offline numbers: server-only engine + client provisional delta (D-2) | user | design.md |
| 2026-12-08 | Client local DB — drift/SQLite (web via WASM) | user | design.md |
| 2026-12-08 | Flutter state: drift streams + StreamBuilder + one AppScope InheritedWidget; rule: no flutter_hooks, no side effects in initState | user | design.md |
| 2026-12-08 | Change propagation — long-poll GET /v1/sync (25 s) | user | design.md |
| 2026-12-08 | Web session — Bearer token in browser storage + CSP header (residual XSS risk) | user | design.md |
| 2026-12-08 | Phone data at rest — OS sandbox only (residual risk), no SQLCipher | user | design.md |
| 2026-12-08 | design.md ~510 lines accepted, not split | user | STATE.md |
| 2026-12-08 | 9 architect defaults for spec gaps accepted (failed outbox entry, sign-out warning, notification dedupe key, CLI-generated temp password, rounding, JSON export, .p7s signer-cert-only check, source per device+package, restorable archive kinds); user-visible ones added to spec.md | user | design.md, spec.md |
| 2026-12-08 | Notification dedupe key: package + key + text hash + post time; sourceRef = client UUID | user | design.md, spec.md |
| 2026-12-08 | New password: ≥ 10 chars, ≠ login, ≠ temporary | user | spec.md |
| 2026-12-08 | Sign-out wipes local data; remote termination (sessionTerminated) wipes too; 90-day expiry keeps | user | spec.md, design.md |
| 2026-12-08 | Password change ends all other sessions | user | spec.md |
| 2026-12-08 | Template samples stay on the device; generator generalizes digits/long literals; server rejects unknown template keys (blocker fix) | user | design.md |
| 2026-12-08 | Temporary password expires after 72 h; temp-password session may only change password / sign out | user | spec.md, design.md |
| 2026-12-08 | TLS: public CA (Let's Encrypt DNS challenge), system trust store only | user | design.md, deploy (phase 3) |
| 2026-12-08 | Brute force: per-IP limit on /v1/auth/* at the reverse proxy + server hashing semaphore | user | design.md, deploy (phase 3) |
| 2026-12-08 | Template re-run resolves the "unrecognized" queue item automatically | user | spec.md |
| 2026-12-08 | Deleting a savings pot with money offers the same destination choice as archiving | user | spec.md |
| 2026-12-08 | Diagram fixes: FeedBuilder calls StateLoader; Logical down to 12 arrows; colours per tier; matcher group → 4 classes | user | diagrams |
| 2026-12-08 | UI phase (gosyav-kit ui-design) after architecture: 3 visual directions of the main screen → user picks; result stored as docs/ui.md + tokens.json + PNG | user | STATE.md |
| 2026-12-08 | RenameAccount dropped (no UC); ScopedDb read isolation, RLS rejected (D-17); spec AC-148…AC-154 added | agent:architect (per review) | design.md, spec.md |
| 2026-12-08 | Unknown session token → treated as terminated, client wipes | user | design.md |
| 2026-12-08 | No warning on password change about other devices' unsent records; behaviour described in spec | user | spec.md |
| 2026-12-08 | Wrong current password (password change / account deletion) shares the login throttle; owner lockout is a residual risk; documented in UC-1 | user | spec.md, design.md |
| 2026-12-08 | Auth log kept 90 days, with client IP from a trusted proxy only | user | spec.md, design.md |
| 2026-12-08 | Account deletion deletes the user's sign-in log rows immediately | user | design.md |
| 2026-12-08 | Architecture phase closed (3 review rounds; leftovers in README Known diagram issues; web PDF spike in design §14) | orchestrator | STATE.md |
| 2026-12-08 | Architecture reopened: audit against gosyav-kit 0.10.1 (scenarios.json, new testing rules, new spec typical holes) | user | STATE.md |
| 2026-12-08 | Statement line identity without a bank id: account + date + amount + normalized description + occurrence index within the day | user | spec.md, design.md |
| 2026-12-08 | Equal-share remainder cent goes to the payer; rate × hours rounded half-even to the cent | user | spec.md |
| 2026-12-08 | Archiving an account: forbidden while it is the payout/payment/transfer-rule account; nonzero balance needs confirmation; notification sources unbound, their new notifications go to the queue as "not bound to an account" | user | spec.md |
| 2026-12-08 | Android emulator in CI (KVM): decided in deploy phase; design writes Patrol tests for the notification path, fallback manual M-1 | user | design.md, deploy |
| 2026-12-08 | Security tests carry no AC tag; the scenario row owns the AC | orchestrator (recommended default) | design.md |
| 2026-12-08 | design.md ~970 lines accepted (generated Flows + S-n table), one file | user | STATE.md |
| 2026-12-08 | Re-issued statement line (same account/date/amount, new description) → duplicate candidate in the queue | user | spec.md, design.md |
| 2026-12-08 | Archived account: waiting review items and open holds stay; unbound-app notifications → unrecognized item with reason `unbound`, re-run after rebinding; silence counted from `chosen_at` | agent:architect (default) | spec.md, design.md |
| 2026-12-08 | UC-25 edit/delete table is normative, every row: AC per row group + one table-driven integration test | user | spec.md, design.md |
| 2026-12-08 | Notification sources unique per (user, device, app); DeviceId stable across sign-out; server takes the device from the session | user | spec.md, design.md |
| 2026-12-08 | Plaintext export file outside the app sandbox accepted as a residual risk | user | design.md §12 |
| 2026-12-08 | Silence banner and stale-balance marker: more than 3 days (exactly 72 h → not yet) | user | spec.md |
| 2026-12-08 | Round-5 defaults: all §8 error flows as branches; M-1/M-2 as manual rows; Logical re-layout ≤ ~2:1; on Linux without keyring only the token is secret; overlapping ACs trimmed from the base AC; login counter resets on success and after the lock; hold→posting rule stated in spec; S-14 seeds time + WorkManager test driver | orchestrator (recommended defaults) | spec.md, design.md |
| 2026-12-08 | Round-6 defaults: import body limit 16 MiB; successful current-password check resets the lock counter; AC-69 split (behaviour e2e, strings widget); no more drawing rounds | orchestrator (recommended defaults) | spec.md, design.md |
| 2026-12-08 | deviceId stays only in the login request (source of sessions.device_id); idle-expiry edge tests keep a 1 h margin (last_seen_at lags ≤ 10 min) | agent:architect (default) | design.md |
| 2026-12-23 | Visual direction: C "Warm road", to be refined (A with the chart from B was tried and not taken) | user | docs/ui.md |
| 2026-12-23 | C2 (refined C) approved; the payout road (list like a git log) stays; dark theme is needed | user | docs/ui.md, docs/ui/prompt.md |
| 2026-12-23 | Main number of the feed: "per day" large, "until payout" under it; while a payout is delayed, "until payout" takes its place | orchestrator (recommended default) | docs/ui/prompt.md |
| 2026-12-23 | Variants not taken are removed from the repo; docs/ui holds one style, a README with the artifact link, PNG of all screens | user | docs/ui/README.md |
| 2026-12-23 | Payday itself (payout not confirmed): no "per day", "until payout" is the main number, no "delayed" mark yet; "delayed" from the next day | user | spec.md UC-8, AC-55 |
| 2026-12-23 | Draw all remaining screens without stopping between parts | user | docs/ui/ |
| 2026-12-23 | Payout list marks only the first shortfall; later negative payouts show the number, the mark is on their own page | orchestrator (recommended default) | spec.md UC-7 |
| 2026-12-23 | Review: a transaction can also be assigned as a settlement with a joint payer | orchestrator (recommended default) | spec.md UC-14 |
| 2026-12-23 | Default shares of a pair are set on the ledger page by either member: `SetDefaultShares` | orchestrator (recommended default) | spec.md UC-23, design.md §4.3 |
| 2026-12-23 | `RecordDebt`, `RecordSharedExpense`, `RecordSettlement` take `accountId` to create the transaction in the same step | orchestrator (recommended default) | design.md §4.3 |
| 2026-12-23 | Navigation: bottom bar Feed · Review · Plan · Savings · More, side bar on desktop | orchestrator (recommended default) | docs/ui.md |
| 2026-12-23 | Editing or deleting a transaction included in the freshest balance snapshot does not change the balance | user | spec.md UC-25, AC-180, AC-196 |
| 2026-12-23 | Shared expense gets an optional "what for", visible to both | user | spec.md UC-23, AC-198, design.md §4.3 |
| 2026-12-23 | A skipped payment can be brought back while its period is current | user | spec.md UC-4, AC-197, design.md §4.3 |
| 2026-12-23 | Ledger record deleted: stays marked "deleted"; the linked transaction stays without an assignment; `EditSettlement`, `DeleteSettlement` added | orchestrator (recommended default) | spec.md UC-23, design.md §4.3 |
| 2026-12-23 | Public access through Cloudflare; it can read the traffic (residual risk) | user | deploy.md §4, §11 |
| 2026-12-23 | Tests and builds on GitHub hosted runners; the emulator runs there, M-1.4 removed | user | deploy.md §5, design.md §13 |
| 2026-12-23 | Deploy: manual job by digest in a new private GitLab project `vektor-deploy`; real addresses only there | orchestrator (follows from GitHub runners and the public repo) | deploy.md §6 |
| 2026-12-23 | Backups only on the second disk of the same machine, 14 days | user | deploy.md §8, §11 |
| 2026-12-23 | Migrations by the server at start; add-only, rollback one release back | user (rules: orchestrator) | deploy.md §3, design.md §5 |
| 2026-12-23 | Lockout of a known login by a stranger — accepted risk | user | deploy.md §11, design.md §12 |
| 2026-12-23 | Backups keep deleted data up to 15 days: stated in the spec and on the deletion screen | user | spec.md UC-25, AC-199, docs/ui |
| 2026-12-23 | No alert notifications; the user looks at Uptime Kuma | user | deploy.md §8, §11 |
| 2026-12-23 | iOS app built by hand from a Mac, not in releases | user | spec.md §7, deploy.md §5 |
| 2026-12-23 | `/health` shows only up / down; images signed with cosign and checked before a deploy; after a restore, passwords changed since the dump are reset | orchestrator (recommended defaults) | design.md §4.4, deploy.md |
| 2026-12-23 | Infrastructure is prepared before the code exists; container id, address and domain confirmed | user | private notes |
| 2026-12-23 | Application id for Android, iOS and macOS: `app.vektor` | user | design.md |
| 2026-12-23 | Before the first APK: edit and delete of manual transactions, simple review (everyday / keep as large); the rest of UC-14 and UC-25 stays in its own phases | user | plan/implementation.md |
| 2026-12-23 | After "apply" a scenario is turned off and stays in the list | user | spec.md UC-19, design.md |
| 2026-12-23 | A scenario change dated before the current period is refused on "apply" (follows from UC-10) | orchestrator | design.md |
| 2026-12-23 | "Set aside by rule" stays in the feed until the current period closes | user | spec.md UC-6, design.md |
| 2026-12-23 | Permission to show notifications is asked when the first banking app is saved; if refused, only the banner works | user | spec.md UC-12, UC-13, design.md |
| 2026-12-23 | The banking app list shows all apps with a launcher icon, without notification counters | user | spec.md UC-12, design.md, ui.md |
| 2026-12-23 | Plan gaps closed with the recommended options: Playwright for the web check, test-only seed server, `transactions.hold_kept_at`, `SilenceConfig` fields, payload types, replica rebuild on a client schema upgrade, 16 MiB body only for imports | orchestrator (recommended defaults) | design.md, deploy.md |
| 2026-12-24 | Overnight build: phases go one after another without asking, one branch and PR per phase, squash merge only on green CI; open choices take the recommended option and are listed here. Tags, deploys, keys and infrastructure stay with the user, phases that need them are skipped | user | STATE.md |
| 2026-12-24 | Tool configs live outside the repository root: `.config/lefthook.yml`, `.github/renovate.json`, `tool/semgrep/`; the five top folders stay | user | plan/implementation.md |
| 2026-12-24 | `audit` does not see `androidLintTool` and `unified-test-platform-*`: tools of the Android Gradle Plugin with 90 known vulnerabilities, not part of the APK, versions set by the plugin | orchestrator, to be confirmed by the user | app/android/build.gradle.kts |
| 2026-12-24 | `store/db.dart` may also be imported by `server/bin` and `server/test`; `ScopedDb.query` stays inside `store/` and takes only constant SQL | orchestrator, to be confirmed by the user | design.md D-17 |
| 2026-12-24 | UI is built on `material_ui` (flutter.dev): `package:flutter/material.dart` is deprecated in Flutter 3.50 | orchestrator, to be confirmed by the user | from phase 2 |
| 2026-12-24 | Currencies are set in `UpdateSettings`. The primary one is fixed once there is an account or an active or broken pair, the second one once there is an account in it; a change of currency needs a new threshold | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-24 | Money in JSON is `{"minor", "currency"}`; amounts stay within ±(2^53 − 1), so the web client counts exactly; "every N periods" is at most 120 | orchestrator, to be confirmed by the user | design.md §4.1, §8 |
| 2026-12-24 | Commands are read strictly, stored data skips unknown fields, the client skips records it cannot read: an older app works with a newer server | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-24 | Logins: 1–200 characters, no spaces, case-sensitive; passwords up to 1,000 characters; the sign-in answer carries `user {id, login}`, errors are `{"code", "params"}`; `reset-password` also lifts the sign-in lock | orchestrator, to be confirmed by the user | design.md |
| 2026-12-24 | A second sign-in from the same device keeps both sessions: ending the old one could wipe records it has not sent. The device list shows one row for a device, terminating it ends all its sessions. A device unused for long stays in the list with its date | orchestrator, to be confirmed by the user | plan/implementation.md phase 14 |
| 2026-12-24 | The web version keeps 2.5 MB of fallback fonts (emoji and symbols) in the repository; other scripts and rare signs are drawn as empty boxes | orchestrator, to be confirmed by the user | deploy.md §3 |
| 2026-12-24 | Every change gets its own `rev`; the client applies the pages of one sync in one transaction | orchestrator, to be confirmed by the user | design.md §4.4, phases 11 and 12 |
| 2026-12-24 | A database error that repeats always answers 503 too: the record stays on the device until the server is fixed, it is not lost | orchestrator, to be confirmed by the user | design.md §8 |
| 2026-12-24 | A device unused for 90 days keeps its unsent records also after a password reset or a termination from the device list | orchestrator (AC-150) | design.md §4.5 |
| 2026-12-24 | `http4k` of Patrol is forced to 6.49.0.0 because of a vulnerability: only in debug and profile, never in a release | orchestrator, to be confirmed by the user | app/android/build.gradle.kts |
| 2026-12-24 | Release builds for macOS and iOS are made from a copy without Patrol: Flutter puts plugins of dev dependencies into them | orchestrator, to be confirmed by the user | design.md §12 T-I13, phases 24 and 71 |
| 2026-12-24 | Every pull request builds the server image and runs `tool/check_image.sh`: a broken `Dockerfile` must not be found at the tag | orchestrator, to be confirmed by the user | deploy.md §5 |
| 2026-12-24 | The container gets the machine identity as `INFISICAL_UNIVERSAL_AUTH_CLIENT_ID` and `INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET` | orchestrator, to be confirmed by the user | deploy.md §7 |
| 2026-12-24 | Failed sign-ins below the limit are forgotten after 90 days without a new one; a wrong current password in a password change is logged as `password_failed` | orchestrator, to be confirmed by the user | design.md §4.5 |
| 2026-12-24 | Migration 003 removes a column in one release, against rule 2 of deploy §3: the table was empty, the older code does not read it, there was no release yet | orchestrator, to be confirmed by the user | deploy.md §3 |
| 2026-12-24 | `VEKTOR_TRUSTED_PROXY` is one IP address; the server does not start with a wrong value | orchestrator, to be confirmed by the user | design.md, deploy.md |
| 2026-12-24 | `login_locked` is logged once per lock and a busy server is not logged there: refused requests must not fill the disk | orchestrator, to be confirmed by the user | design.md §4.5, deploy.md §11 |
| 2026-12-24 | The log keeps the login of existing accounts only, the lock key is a SHA-256 of the login without a secret: a password typed into the login field is not stored as text | orchestrator, to be confirmed by the user | design.md §4.5, §5 |
| 2026-12-24 | One long-poll per session; a client whose wait ends early without changes pauses for 2 s, so two browser tabs do not end each other in a loop | orchestrator, to be confirmed by the user | design.md §4.4, phase 12 |
| 2026-12-24 | A connection lost during an online action gives its own error `ServerUnavailable`: the screen repeats the command with the same id, so nothing is created twice | orchestrator, to be confirmed by the user | design.md §4.2 |
| 2026-12-24 | `stop()` does not cut a command that is already being sent, so a record made just before the app is closed still leaves the device; a request takes at most 30 s | orchestrator, to be confirmed by the user | design.md §4.2, §8 |
| 2026-12-24 | An account whose transactions are all deleted or cancelled can only be archived: the history refers to them | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-24 | While a currency has no threshold, every transaction in it is everyday and the screen asks for the threshold | orchestrator, to be confirmed by the user | plan/implementation.md phase 18 |
| 2026-12-24 | Generated code (texts, database) is committed, CI fails when it is out of date | orchestrator, to be confirmed by the user | plan/implementation.md phase 13 |
| 2026-12-24 | The macOS app keeps the token in the login Keychain: the data protection Keychain needs a paid signature | orchestrator, to be confirmed by the user | design.md §4.6 |
| 2026-12-24 | "Can spend" without a payout schedule subtracts the payments of the next month: balance 1000, rent 300 in a week → 700 | orchestrator, confirmed by the user | design.md §4.5 |
| 2026-12-24 | A setup finished on the payout day itself starts with that payout: payments after it are not subtracted yet, and the payout can be confirmed today | orchestrator, confirmed by the user | design.md §4.5 |
| 2026-12-24 | When the day of a payment changes, it stays one payment a month: 20 → 8 from 10 December keeps 20 December, then the 8th; a payment already marked as paid stays paid | orchestrator, confirmed by the user | design.md D-20 |
| 2026-12-24 | When a sum is beyond the range of money, sync answers without the feed, so the changes still arrive | orchestrator | design.md §4.3 |
| 2026-12-24 | A payment every N periods keeps its cycle when only its day changes; another N or start begins a new cycle | orchestrator, to be confirmed by the user before phase 26 | design.md D-20 |
| 2026-12-24 | After a sync without the feed the app shows no old numbers and says that they cannot be calculated; docs/ui.md has no such state yet, phase 19 adds it | orchestrator, to be confirmed by the user | plan/implementation.md phase 19 |
| 2026-12-24 | After a session has expired, the data of the former user stays on the device in its own file; another user neither sees nor sends it | orchestrator, to be confirmed by the user | design.md §4.6 |
| 2026-12-24 | The server sends a new "last used" date of a device at most once a day; done in phase 21 | orchestrator, to be confirmed by the user | plan/implementation.md phase 21 |
| 2026-12-24 | Two browser tabs with different users: a sign-out in the old tab can make the new one sign in again; no data is lost, accepted | orchestrator, to be confirmed by the user | — |
| 2026-12-24 | A sign-out without a connection wipes the device, but its session on the server stays until it is ended in the device list or expires | orchestrator, confirmed by the user | design.md §4.6 |
| 2026-12-24 | When the answer to a password change is lost, the app does not try old passwords by itself: the user enters the new one as the current one | orchestrator, to be confirmed by the user | design.md §4.6 |
| 2026-12-24 | "Review later" puts a manual entry into the queue whatever its amount, also without a threshold; "everyday" stays everyday at any amount (AC-138) | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-24 | An entry later than the clock of the server gets the current time; one of tomorrow is refused, a balance too, except within 5 minutes over midnight | orchestrator, to be confirmed by the user | design.md §4.5 |
| 2026-12-24 | A late expense does not reduce an unknown expense when an earlier balance already included it: balance 1000 at 12:00, 700 at 14:00, then an expense of 300 from 10:00 → the unknown 300 stays in the queue | orchestrator, to be confirmed by the user | design.md §4.5 |
| 2026-12-24 | The initial setup has "back" from the second step and "sign out" on the first one; an interrupted setup goes on from the last step reached, also after "back" | orchestrator, to be confirmed by the user | design.md §4.6, docs/ui.md |
| 2026-12-24 | The primary currency has no default in the setup: the user chooses it, because it cannot be changed after the first account | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | A saved change is waited for at most 10 seconds, then the app says that the server is unavailable; the repeat has the same id | orchestrator, to be confirmed by the user | design.md §4.6 |
| 2026-12-24 | The primary currency can be changed in the settings until the first account exists, archived ones count too | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | On Linux the time zone UTC counts as unknown, and the user chooses it: the system gives UTC also when it does not know | orchestrator, to be confirmed by the user | design.md §4.6 |
| 2026-12-24 | A chosen language is shown at once, before it is saved; leaving the screen without saving brings the old one back | user | docs/ui.md |
| 2026-12-24 | States of the components (hover, press, focus, disabled, error) are added to the design system in a separate PR after phase 17 and before phase 19, by the showcase the user approved | user | docs/ui.md |
| 2026-12-24 | In the settings the language is saved at a tap; an empty section says what will be there; an account can be deleted on the accounts step of the setup; without accounts "Add an account" is the main button of that step and "Add later" the second one | user | docs/ui.md |
| 2026-12-24 | A main button that is not active always has the reason next to it; the currency is found by its name in both languages | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | "Undo" of a plan change names the version the user sees, so two devices never undo two changes at once | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-24 | After a payout schedule that has started is changed or deleted, the date of the next payout stays until that payout; one that has not started never holds the date | orchestrator, confirmed by the user | design.md §4.3 |
| 2026-12-24 | An account that the plan uses now or later cannot be deleted, already from phase 26 on (planned in phase 60); what an undo would bring back does not hold it, that undo is refused instead | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-24 | The states of the components are in the code and in `docs/ui/components/`: one place sets them, a test checks colour, shape, outline and padding in both themes; the focus of a field with an error has the accent outline; the selected section of the bottom bar has a soft fill | user | docs/ui.md |
| 2026-12-24 | Theme setting: as in the system (default), light, dark; chosen per device, not per account | user | docs/spec.md, docs/design.md §4.6, docs/ui.md |
| 2026-12-24 | The app takes the time zone rules from the package `timezone` of the version of the server, with all names (`latest_all`): the smaller sets miss 107 of them; +190 KB gzip on the web | orchestrator, to be confirmed by the user | docs/design.md §4.6 |
| 2026-12-24 | The income and everyday spending of a future period are those in force on the expected date of its payout, or today when that date has passed and the payout is not confirmed (UC-3); the current period has the everyday amount in force today, or on the day before the payout while that is not confirmed | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | A period that lasts several months, because one payout schedule ended long before the next one starts, has its everyday spending deducted once and its payments every month, by the letter of UC-7; the forecast over such a gap is too high | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | A payment marked in advance is not deducted again in the forecast | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | The forecast is empty without a payout schedule or an expected income; when the schedule ends, there are fewer than 12 payouts and the last period takes a month | orchestrator, to be confirmed by the user | docs/design.md §4.1, §4.5 |
| 2026-12-24 | "Short by N" is the shortfall of the cautious variant, on the first such payout only | orchestrator (UC-7, AC-7) | docs/design.md §4.1 |
| 2026-12-24 | A transfer rule with a source account waits for the debit: a credit alone does not match it | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | A transaction that the user has assigned is not merged into a transfer; "everyday" does not prevent it | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | An everyday expense is suggested as a mandatory payment too | orchestrator (UC-4.3, AC-79) | docs/design.md §4.5 |
| 2026-12-24 | The unknown expense of a new balance is suggested as a mandatory payment too; a transfer has no side on an archived account | orchestrator, to be confirmed by the user (UC-4.3, UC-18, UC-25) | docs/design.md §4.5 |
| 2026-12-24 | A posting from a notification finds its hold by the key and the exact amount, without a limit of days | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | Two equal lines of one statement are two purchases; the 5 % of a payment are of its amount with the deviation of the period | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | A corrected amount does not change the kind of a transaction (everyday or to review); an expense is not turned into an income, it is deleted and entered again; the history opens from an account in the feed and in the list of accounts; "N records sent" can be missing or too low if the app is left while it sends after a long offline, the records are not lost; an unknown expense in the review is not recalculated when the time of a transaction is moved before the balance; Enter in the amount of an edit only closes the keyboard | orchestrator, to be confirmed by the user | docs/ui.md, docs/design.md |
| 2026-12-24 | "N records sent" is shown until the user leaves the app or enters a new record, and is not stored; two or more refused records are folded into one block; a record reviewed on another device is discarded without a question; a new day of use of a device is one change for the other devices, by the time zone of the user | orchestrator, to be confirmed by the user | docs/ui.md, docs/design.md |
| 2026-12-24 | A balance entered instead of a transaction closes the transaction too, or the amount would be subtracted twice; refused records stand above "You can spend", unlike the picture, and "Discard" asks first | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | The last used account is kept on the device; only transactions change it, not balances | orchestrator, to be confirmed by the user | docs/design.md §4.6 |
| 2026-12-24 | A change of a payment takes effect from the next payout by default, a new payment from today; the payment screen closes after a mark; after "Yes, paid" the feed says it and offers "Undo" until the app is left or another command starts | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | A payment of the next period can be marked only while the payout is late, as paid or unpaid; it can be paid with an expense of any account in the primary currency, of any amount and date; an expense with another assignment is refused | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | The list of payouts is headed "Free after the payout", unlike the picture: without it the numbers are read as the size of the payout | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | Under the chart: the events of the year, the savings and the debts are not deducted yet. The parts are removed in phases 31, 33 and 62; the words about the reserve become the warning `LineNotSet` of the server in phase 31 | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | An update of the app does not erase the local data: the old replica and feed are shown until the first connection, then everything is loaded again | orchestrator | docs/design.md §4.6 |
| 2026-12-24 | One release has the server image and the apps together: with a signing key also the server waits for the approval of the signature, and nothing is published after a refusal | orchestrator, to be confirmed by the user | docs/deploy.md §5 |
| 2026-12-24 | An expense for a repeating event belongs to its nearest date, the earlier of two equally near. Paid more than half a year ahead, it goes to the date before, if there was one, and the next one is still deducted in full: the forecast is then too low, never too high | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | `LineNotSet` comes when there is a forecast and no line in it, a line planned for a later payout is enough; the hint of the line is empty without any such expense in the last 6 closed periods; an expense of the initial period is covered only from the reserve | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-24 | "Undo" in the history of the plan stands at the last change of each item, also at an addition, not only at the newest change as in the picture: UC-10 allows it, and it asks first | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | The first amount for people and the account of the reserve are two commands: when only the first one is saved, the account is changed on the screen of the reserve | orchestrator | docs/ui.md |
| 2026-12-24 | "Mark as everyday" is stored as the assignment `Everyday`: a decision, not a purpose, the transaction stays in the everyday spending. When a payment is undone, such a transaction stays everyday and does not go back to the review | orchestrator, to be confirmed by the user | docs/design.md §4.1, §4.3 |
| 2026-12-24 | A kept "other income" entered by hand can be edited and deleted, like "other large" | orchestrator, to be confirmed by the user | docs/design.md §4.1 |
| 2026-12-24 | A large difference of a balance has "Save and review" and "Save, review later"; without a connection there is only "Save" | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | A decided card shrinks to a line with "Undo" in its place, until the user leaves the section: keeping its height left large empty blocks. A second fast tap is not stopped after the decision is sent, "Undo" is enough; without a connection the queue can only be read | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-24 | `Unassign` names the assignment that the user undoes, so a decision of another device is not undone unseen; an undone decision waits again whatever its amount | orchestrator, to be confirmed by the user | docs/design.md §4.1 |
| 2026-12-25 | The date of a goal: a contribution is made only as far as there is money, by priority, the free balance included; Fₖ subtracts the whole contributions. "Not on track" looks only at the cautious income of the payout itself (AC-27) | orchestrator, to be confirmed by the user | docs/design.md §4.5 |
| 2026-12-25 | S-7b: by the formula of UC-6 the second contribution to a goal of 1,000 in 3 payouts is 333.33; 333.32 at the end comes after two deposits of 333.34 | orchestrator, to be confirmed by the user | docs/spec.md AC-146 |
| 2026-12-25 | A pot gets an event "starting amount" before its screens (phase 35), as in the picture: without it what is already saved cannot be entered | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-25 | After the access is given back or the process starts again, the notifications that are still shown and came since the last caught one are saved too; nothing from before the bank was chosen is | orchestrator, to be confirmed by the user | docs/design.md §4.6 |
| 2026-12-25 | On Android each user has a database isolate of their own; the check of the APK refuses every permission that is not in its list | orchestrator | docs/design.md §4.6, §12 |
| 2026-12-25 | A transfer rule goes before "these are two different transactions": a deleted transfer that is entered again and fits a rule is one transfer, set aside once. Not when the user calls the expense everyday again, in the entry or in the review: then it stays an expense, and only the inflow is set aside | orchestrator, to be confirmed by the user | design.md §4.5 |
| 2026-12-25 | When the second side of a transfer that a rule has set aside comes, a rule that names its account replaces one for any account; the user's own assignment and money that is spent stay | orchestrator, to be confirmed by the user | design.md §4.5 |
| 2026-12-25 | The message that an entry was joined into a transfer stays until it is opened or hidden | orchestrator, to be confirmed by the user | docs/ui.md |
| 2026-12-25 | A template has the fields of the UC-17 picture; there are also words of an income (`incomeIf`); an explicit sign of the amount is stronger than the words, without a sign and without exactly one kind of words the transaction is not recognized; `1,234` in EUR is 1234; the export is a JSON file with `vektorTemplate: 1`, up to 20 KiB | orchestrator, to be confirmed by the user | docs/design.md §4.6 |
| 2026-12-25 | A notification is recognized only when every word and every number in it is understood, except the name of the shop; a word of a refusal, a cancellation, a negation, a plan or a code stops it with any template. What is not recognized waits for the user, who can add the words of the bank to the template (`knownWords`, not exported). The price: a text with a commission or a second sum, with an unknown phrase ("Not you? Call us"), with a shop in small letters, or with a shop in a line or a sentence of its own that is not in capitals also waits for the user | orchestrator, to be confirmed by the user | docs/design.md §4.6 |
| 2026-12-25 | A shop right after the amount is read only in capitals, as in a sentence of its own; after `at` / `в` / `w` / `bei` a capital first letter is enough. Reason: of 136 words that can say that a payment is refused, disputed or not final (`Contested`, `Оспорена`), 126 were read there as the name of a shop. The price: 5 of the 127 made-up texts (86 → 81) | orchestrator, to be confirmed by the user | docs/design.md §4.6 |
| 2026-12-25 | The goal of 70 % of the texts of a bank from one draft is dropped. Of texts that the dictionary has not seen 31 % are read (11 of 36; 36 % when first measured, before the capitals after the amount were required), of the texts that it was extended by 64 % (81 of 127); no wrong amount or sign. The rest is for `knownWords` and the mark of the shop in phase 47 | orchestrator, to be confirmed by the user | docs/design.md §4.6 |
| 2026-12-25 | In phase 47 the user can mark in the sample "the name of the shop is here", with a warning that a refusal which the app does not know will be taken for a shop there. It is not done by itself: 126 of 136 such words were read as a shop in a line or a sentence of its own | orchestrator, to be confirmed by the user | docs/plan/implementation.md, phase 47 |
| 2026-12-25 | A `.p7s` whose signature cannot be checked (DSTU 4145, SHA-1, no certificate) has its own state with the reason and is imported only with "import anyway" | orchestrator, to be confirmed by the user | docs/design.md D-13 |
| 2026-12-25 | PDFs are read with `pdfium_dart` and `pdfium_flutter` 0.4.4 instead of `pdfrx`, which has no attachments | orchestrator, to be confirmed by the user | docs/design.md §14 |
| 2026-12-25 | The opening amount is set only when a pot or the cushion is created, and is not more than the balance of its account less what is set aside there; an undo of the creation removes it too | orchestrator, to be confirmed by the user | docs/spec.md UC-6 |
| 2026-12-25 | A notification whose amount or balance is not in the currency of the account, or whose amount is 0, goes to the queue as not parsed: an account has one currency, and a refusal would lose the event | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-25 | The silence threshold of an app is from 1 to 365 days | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-25 | A payout is confirmed once: when two devices confirm it with different amounts, the first one stays and the second one is told so by the numbers, not by an error; the amount is corrected in phase 40 | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-25 | Before the payday the app offers to confirm a payout only with a large inflow that waits in the review; from the payday on with the largest inflow without a purpose, also a small one, that came at most 3 days before the expected date; without one it is confirmed without a transaction | orchestrator, to be confirmed by the user | design.md §4.5 |
| 2026-12-25 | A payout confirmed without its transaction records no money: the balances change only by the transaction or a new balance | orchestrator, to be confirmed by the user | design.md §4.3 |
| 2026-12-25 | A payment or an event is carried over once; the rest of a contribution can be carried over again at the next payout, together with the contribution of that period | orchestrator, to be confirmed by the user | design.md §4.1, §5 |
| 2026-12-25 | A new amount or date of a goal by a date changes its contribution only from the next payout, also when nothing was planned for this period; but an amount that is reduced below what is still missing cuts the contribution at once: it is never above what is missing | orchestrator, to be confirmed by the user | design.md §4.5 |
| 2026-12-25 | Two late payouts can be confirmed on one day, the period between them then has no days | orchestrator, to be confirmed by the user | design.md §4.3, §5 |
| 2026-12-25 | Mandatory payments are never among the offered cuts, wherever they are in the order of priorities; when the rest is not enough, the offer is less than what is short | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | What is already spent or set aside in the period is not offered to be cut | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | A payment or an event that the money before the payout has paid does not make the payout short; without a transaction it counts as such when it was paid before the confirmation | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | "Short by" and "not allocated" follow the plan of the open period as it is now, with its revisions and deviations; the snapshot of the allocation does not change | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | An extra contribution is only from what is not allocated; two devices cannot give the same money twice. Any other amount is set as the amount of the contribution | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | What is set aside above a contribution lowers "not allocated", or makes the payout short, also when the pot is gone since; an extra contribution to such a pot comes on top of what is set aside | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | A payment without a transaction that is marked as paid again after the payout is confirmed is paid with the new money | orchestrator, to be confirmed by the user | design.md §4.1, §5 |
| 2026-12-25 | The everyday spending and the line can also be changed or skipped for one period; the hints still count the plan | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | An event can be moved to a later period and is expected there; one that was carried over cannot be moved | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |
| 2026-12-25 | A payment or an event that is carried over keeps its one-off amount | orchestrator, to be confirmed by the user | design.md §4.1, §4.3 |

## Open questions
- [x] Before the first tag (phase 6): Trivy blocked the image because of 33 fixable findings (2 critical) in Infisical CLI 0.43.98. Closed 2026-12-24: the Infisical server is updated to v0.167.31, the CLI to 0.46.1, no exceptions
- [x] Before the app is installed outside the browser (phase 24): when the server sends a feed that this app version cannot read, `ApiClient.sync` refuses the whole answer as `ServerUnavailable`; it should take the changes and mark the feed as unreadable ("Update the app") (to whom: orchestrator). Closed 2026-12-24: the changes are applied and the feed is saved as it was sent
- [ ] Phase 24 and every later release: a sync answer with an unknown `op` is refused as a whole by the older apps, so the server may send a new kind of change only after the apps are updated (to whom: orchestrator)
- [ ] Phase 50 (duplicates in the review): the list "Choose another transaction" of a payment also offers a possible duplicate that the server does not count yet, it is refused with `notFound` (to whom: orchestrator)
- [x] Phase 23: `setAssignment` moves from `ledger_store.dart` to `AssignmentService`, which also writes the history of the assignment; a transaction that stops being `PaymentPaid` takes the mark of the payment off (to whom: orchestrator). Closed 2026-12-24: only `AssignmentService` changes an assignment
- [x] Phase 23 or 37: `setAssignment` that takes an assignment off puts every reviewed item of the transaction back to waiting, also one reviewed before the payment was linked (to whom: orchestrator). Closed 2026-12-24: what waited waits again, what was marked as everyday before stays everyday
- [x] Phase 34: `Unassign` only undoes what was decided in the review, the other assignments and their transfers are still to be added (to whom: orchestrator). Closed 2026-12-25: all that `Assign` can set is undone, with its transfer
- [x] Phase 38: `Assign` without `expectStatus` on a transaction that has paid a payment of a closed period takes the mark of that period off, while `MarkPayment(unpaid)` answers `closedPeriodsNotRewritten` in the same case; the same for `Unassign` when it accepts `PaymentPaid` (to whom: orchestrator). Closed 2026-12-25: both are `closedPeriodsNotRewritten`, nothing changes
- [ ] Phase 50 (duplicates in the review): `MarkEveryday` and `Assign` also refuse a transaction that others are merged into (`isJoined`), so its item in the queue cannot be decided; design.md §4.1 names only a transfer (to whom: orchestrator)
- [ ] Phase 45: a difference that was kept as large and a large expense that comes late are both taken out of the everyday spending; the spec offers to merge them (to whom: orchestrator)
- [x] Phase 59: after the review section is left, a decision cannot be undone (to whom: orchestrator). Closed 2026-12-25 in phase 23: "Back to review" on the transaction screen; "Cancel assignment" of the other assignments stays in phase 59
- [x] Phase 34: `EditTransaction` with another sign keeps the assignment, so another client could make an "other income" that is an expense; the app does not offer it (to whom: orchestrator). Closed 2026-12-25: `invalidPayload(amount)`
- [ ] Every new command: add it with the ids of another user to `server/test/security/sync_test.dart`, else S-2l fails (to whom: orchestrator)
- [ ] Every contrast test: `textContrastGuideline` skips the texts that are merged for a screen reader, measure those with `contrastOf` (to whom: orchestrator)
- [x] Before phase 34: a payment marked as paid without a transaction, whose expense comes later, is not suggested for it; the expense counts as everyday spending and the forecast is too high by it (to whom: orchestrator). Closed 2026-12-25: it is offered, the feed shows it with the payment
- [x] Phase 32: while the payout is late, "Count it too" of a new payment promises to count a date that is not before the expected payout, but it is counted only after the payout is confirmed (to whom: orchestrator)
- [x] Phase 38: the opening of a period fills `period_id` of the payments paid in advance; `paid` is allowed for a payment moved out of a closed period (to whom: orchestrator). Closed 2026-12-25: also for a payment marked before a payout that came early; a carried payment can be marked in the new period
- [x] Phase 38: a server without phase 31 fails on `/v1/sync` when the change log has `reserve_entries`: release phase 38 only after a release with phase 31 and do not roll back below it (to whom: orchestrator). Closed 2026-12-25: v0.6.0 has phase 31 and reads the rows of phase 38; what a rollback does is in the row below
- [x] Phase 39: `MoveDate` of an event is not counted in `yearly_events.dart` yet (to whom: orchestrator). Closed 2026-12-25: the event is expected on its new day, also in a later period
- [x] Phase 39: `unpaid` does not delete the deviation `Skip`, the feed shows such a payment as `skipped` (to whom: orchestrator). Closed 2026-12-25: every `MarkPayment` deletes it
- [x] Phase 34: an assignment to a savings pot, the cushion or an own transfer must create a transfer with one side, or its second side will not join it ("Contribution deposited", item 3) (to whom: orchestrator). Closed 2026-12-25: `transfers.other_account`, the second side joins
- [x] Phase 34: the parts of `ToSavings` must add up to the transfer in the primary currency, also after an edit of its amount; a transfer rule needs two different accounts, and an account of a rule cannot be deleted (a foreign key, 500 without a check) (to whom: orchestrator). Closed 2026-12-25: `splitMismatch`; a side of a transfer cannot be edited until phase 58; `accountInUse` with the id of the rule
- [x] Phase 36: the delete screen of an account shows the plan items that are on it, but has no name for a transfer rule (to whom: orchestrator)
- [x] Phase 36 or 35: a rule of a goal that is gone does nothing but stays in the list; offer to delete it (to whom: orchestrator)
- [x] Phase 58: two entries by hand that were joined as a transfer by mistake can be neither separated, edited nor deleted (to whom: orchestrator). Closed 2026-12-25: the transfer is deleted as a whole, the same two entered again stay separate
- [x] Phase 36: the deletion of a transfer says that the same two entered again stay separate, but with a transfer rule for them they become one transfer again; when the rules have a screen, say so and lead there (to whom: orchestrator)
- [ ] Phase 58: a transfer cannot be edited or separated; a correction that makes two transactions match does not join them (to whom: orchestrator)
- [ ] Phase 43: the app has no "own transfer" for two transactions that were kept apart after a deletion (to whom: orchestrator)
- [ ] Two unrelated entries by hand of the same amount are joined without a question and leave the everyday spending; asking about them changes the spec ("Contribution deposited", item 3) (to whom: user)
- [x] Phase 35: a deposit whose money was spent or moved can be undone; the amount below 0 is shown as 0 (to whom: orchestrator). Closed 2026-12-25: `savingsUsed`, no pot can be below 0
- [ ] The release after v0.6.0: after the first row of `savings_events` or `transfer_rules` the server cannot go back to v0.6.0 or older, its `/v1/sync` fails on them (to whom: orchestrator)
- [ ] Phase 37: spending from a pot can be recorded: take away "cannot be recorded yet" (`potReachedText`, `feedAboveBalanceText`) (to whom: orchestrator)
- [ ] The form of a goal by a date: with "from today" in a regular period it says that this period already gets the new contribution (`payoutsFrom(...).isNow`), but since phase 38 that contribution stays until the next payout (to whom: orchestrator)
- [ ] Phase 60: a pot with money, and the cushion, can be closed: `PotDeletion` and `potDeleteLater` go, the opening amount can be corrected (to whom: orchestrator)
- [ ] A transfer to an account with pots of which a part is "not for savings": now all of it has to be shared out (to whom: user)
- [x] Phase 35: the event "starting amount" of a pot, in the spec and on the server (to whom: orchestrator). Closed 2026-12-25: `AddPlanItem.opening`, UC-6.3; after the first of them do not roll the server back below the release with migration 009
- [x] Phase 38: the fixed contribution of `periods.allocation` goes into `SavingsLedger._pot` (to whom: orchestrator). Closed 2026-12-25: `PeriodRef.contributions`
- [ ] The release with phase 38: after the first `ConfirmPayout` do not roll back below it. v0.6.0 starts and `/v1/sync` answers, but "can spend" is too high: a carried payment (`item_marks.carried_to`) is not subtracted, and nor are the contributions; its `MarkPayment` can delete the mark of a carried payment. A goal that misses its date adds a row of `savings_events` (`deadline_passed`), and with it v0.6.0 fails on `/v1/sync`. A release with phases 33 and 34 but without 38 only loses the carried payments and the fixed contributions (to whom: orchestrator)
- [x] Phase 39: a deviation of a payment between the two dates of a payout that came early stays with the closed period, although the payment goes to the new one (to whom: orchestrator). Closed 2026-12-25: it goes to the new period with the payment
- [x] Phase 39: `periods.allocation` has also the payments that were paid in advance from the old money; decide whether "short by N" counts them (to whom: orchestrator). Closed 2026-12-25: they stay in the allocation, "short by N" does not count them
- [ ] Phase 41: the closing list is that of the server for the chosen actual date; the app has to take the payments before the earlier of the two dates, and to show the new list after `invalidPayload(closingMarks[i].item)` (to whom: orchestrator)
- [ ] After a change of the time zone an everyday expense near midnight at the edge of a period counts in the other one: its date and the dates of the periods stay (AC-87), but `EverydaySpending` takes the first moment of the period in the new time zone. The sum of all periods is the same (to whom: orchestrator)
- [ ] Phase 41: let the user choose another inflow for the payout by hand, the suggestion names only one (to whom: orchestrator)
- [ ] Phase 41: the dialog counts "short by" and the cuts with `AllocationView.of` before the confirmation; the closing marks and the chosen date change its plan (to whom: orchestrator)
- [ ] Phase 42: the screen of a deviation sends `SetAmount` for "return to the plan", there is no command that deletes one (to whom: orchestrator)
- [ ] Phase 45: load `dismissed_pairs` into `UserState.dismissedPairs`; decide what happens to an unknown operation of the balance that is already sorted when its late record comes (to whom: orchestrator)
- [ ] Phase 54: load `importId`, without it a reissued statement is not recognised (to whom: orchestrator)
- [ ] Phase 49: `captureMain` does not read the inbox yet, the notifications wait in it; it has to call `drain()` at its start and at every `caught`, with `await for`, and expect repeats (to whom: orchestrator)
- [ ] Phase 49: a notification on which the handler always fails stops the queue of `NotificationChannel.drain()` for good: it comes again first every time; decide how many times it is tried and where it goes then (to whom: orchestrator)
- [ ] Phase 49: between `stopShared` and the deletion of the file (`deleteDatabase` in `open_native.dart`) the other engine can start a new isolate on the file that is being deleted; the capture must not open the database during a sign-out (to whom: orchestrator)
- [ ] Phase 49: the summary of a group that comes before its notifications is saved next to them, so one payment can come twice with different texts; while there is no way to tell it from a bank that sends only a summary, match them when they are read (to whom: orchestrator)
- [ ] Phase 51: on a sign-out call `setWatchedPackages([])` before `LocalDb.wipe()`, not after it as in design §4.6: otherwise the capture engine can open the file again after it is deleted (to whom: orchestrator)
- [ ] Phase 51: `POST_NOTIFICATIONS` is only in the manifest, the first non-empty silence config does not ask for it yet (to whom: orchestrator)
- [ ] Phase 51: `RawInbox` can save a notification from before the choice of a package when the clock was fast at the choice and is then put back: keep the earlier bound too (design §4.6) (to whom: orchestrator)
- [ ] Phase 53: WorkManager adds permissions and components: they go to the lists of `check_apk_manifest.sh` and to its copy in `release.yml` (to whom: orchestrator)
- [ ] When a stored type first gets a new field: how to keep it when an older app sends `RevisePlanItem` without it (to whom: user, at that moment)
- [ ] Fate of uncommitted changes in v1 (FixationModal, cycle.ts, store.ts, scenario.test) — outside this planning (to whom: user)
- [x] Phase 44: the handler of `SaveTemplate` and the other commands of templates and sources, `RecordNotification`; remove the temporary refusal in `handler_registry.dart` and its row in S-2l (to whom: orchestrator). Closed 2026-12-25
- [ ] The release with phase 44: after the first row of `templates` or `notification_sources`, also when it is deleted since (the change log keeps it), the server cannot go back to a release without them, its `/v1/sync` fails on them (to whom: orchestrator)
- [ ] Phase 43: `DismissUnrecognized` does not exist yet, so of S-15d only "enter manually" is proved; add the dismissal to the test (to whom: orchestrator)
- [ ] Phase 43 or 49: the feed counts a waiting unrecognized notification, but the app does not show it in the review yet; the clients come out before or together with phase 51 (to whom: orchestrator)
- [ ] Phase 45: until it, counted twice: a hold and its posting, one purchase caught by two phones of the user, a re-run of a notification that was entered by hand. The matcher does not compare two notifications of different phones at all (`DuplicateMatcher` needs different sources): decide by what it recognizes them (to whom: orchestrator)
- [ ] Phase 45: two notifications of one account with the same `postedAt` to the millisecond: the second is taken as a part of the balance of the first, its own balance then shows an unknown difference (to whom: orchestrator)
- [ ] Phase 49: a re-run of the originals of an app that was removed records nothing until the app is chosen again; say so on the screen (to whom: orchestrator)
- [ ] Phase 56: `StatementTemplate` is not in `Template` yet, its fields have to be defined with the reader of statements; `templates.kind` already has `statement` (to whom: orchestrator)
- [ ] Phase 49: pass the local day of `postedAt` as `postedOn` to `readNotification`, else a reminder with a later date is read as a payment (to whom: orchestrator)
- [ ] Phase 47: the user marks in the sample "the name of the shop is here" and sees a warning; `NotificationParser` has to take a name there that is not in capitals, the reason and the numbers are in the decision of 2026-12-25 (to whom: orchestrator)
- [ ] Phase 47: show the unknown words of the sample and let the user add them to `knownWords` one by one: a name must not get there by itself; an imported template comes without them (to whom: orchestrator)
- [ ] Phase 47: `Balance after payment €95.00` after the sum of the operation is a usual format and is not read (a word of a balance and one of an operation before one number); look at it on real texts (to whom: orchestrator)
- [ ] Phase 64: `BackToReview` and the card of the review compare the amount with the threshold of the primary currency (to whom: orchestrator)

## Out-of-project findings
| Date | Finding | Where | Does this plan use or worsen it? | Status |
|---|---|---|---|---|
| 2026-12-08 | scenarios.py: cannot parse generic methods `run<T>(`; class ids collide across several Classes*.json; meaning of `after` ambiguous for flow scenarios | gosyav-kit plugin | uses — worked around (unique ids, simplified signature, `about` note) | open → plugin fix via distill |
| 2026-12-08 | drawio_gen.py: no vertical frame stacking, no blue frame style; bands as wide as the widest | gosyav-kit plugin | no — limits drawing only | open → plugin fix via distill |
| 2026-12-08 | No KVM on the homelab CI runner | homelab CI | no — the emulator runs on GitHub | closed 2026-12-23 |
| 2026-12-23 | A shared CI identity is broader than it needs to be | homelab | no — Vektor has its own identity | open (user), details in private notes |
| 2026-12-23 | Backups of the other shared services | homelab | partly — only `vektor` is dumped | open (user), details in private notes |

## Review log
| Phase | Round | Reviewers | Findings (accepted / rejected) | Fixed in |
|---|---|---|---|---|
| spec | 1 | spec-critic | 2 blocker, 10 major, 11 minor — all accepted; 6 questions to the user resolved | spec-writer (revision round 2) |
| spec | 2 | spec-critic | 6 major, 5 minor — all accepted; 4 questions to the user resolved | spec-writer (revision round 3) |
| spec | 3 | spec-critic (new, full audit) | 8 major, 11 minor — all accepted (2 and 3 verified against the file); 3 questions to the user resolved | spec-writer (revision round 4) |
| spec | 4 | spec-critic (repeat) | 19 previous closed; new: 1 major, 3 minor — all accepted; 1 question resolved | spec-writer (revision round 5) |
| spec | 5 | spec-critic (repeat) | 4 previous closed; new: 2 major (follow from accepted decisions) — accepted | spec-writer (revision round 6) |
| spec | 6 | spec-critic (repeat) | 2 previous closed; new: 1 major (early payout, mirror case), 1 minor — accepted | spec-writer (round 7); verified by the orchestrator against the file, phase closed |
| architecture | 1 | security-reviewer, spec-critic, diagram-auditor | security: 1 blocker (verified), 10 major, 13 minor; coverage: 12 major, 14 minor; diagrams: 4 high, 9 medium, 8 low — all accepted; 11 questions to the user resolved | architect (revision round 2) |
| architecture | 2 | security-reviewer, spec-critic, diagram-auditor (re-audit) | round-1 mostly closed; new: 2 major (sessions terminated vs expired — found by two; notification key for hold→posting), ~20 minor, 2 diagram must-fix — all accepted; 4 questions to the user resolved | architect (revision round 3) |
| architecture | 3 | security-reviewer, spec-critic (re-audit) | round-2 all closed; new: 8 minor (idle tombstone purge — found by two) — all accepted; 1 question resolved | architect (revision round 4, final; checked by the orchestrator) |
| architecture | 4 | spec-critic (audit vs gosyav-kit 0.10.1) + orchestrator (scenarios.py) | structure: scenarios.json missing, diagrams not walked by scenarios, Flows hand-written, §13 old format; tests vs new testing.md: no real E2E per UC main flow, mixed levels per AC, unit rows needing DB, double without contract test, unneeded tests (→ static checks), perf budget not from spec, no where/when, no RandomSource; spec holes: statement line identity, rounding, archiving an account, exact edges, rule precedence, device id, export format/size, NFR checks, empty states, double submit; 4 questions resolved | new architect: scenarios.json (29 S, 152 branches, 175 AC once each), diagrams, design §6/§13, spec AC-158…175 |
| architecture | 5 | security-reviewer, spec-critic, diagram-auditor (fresh, kit 0.10.1) | no blockers; security 4 major (ScopedDb.query reachable, manifest check on source not merged, seeded RNG reachable in prod, sources unique per device not user) + 10 minor; coverage 5 major (UC-25 table without AC, S-2k no runner, Linux keyring deviceId, unit rows needing DB, time-driven e2e) + 22 minor; diagrams: §8 error flows missing as branches, Logical ~4:1 unreadable | architect: spec AC-176…194, scenarios 29 S / 183 branches / 194 AC once each, Logical 2 frames ~2.2:1, §12 TB5 + T-T5/S4/I9/I10/E3 + 4 residuals, §13 regenerated; not applied (generator limits): vertical frame stack, blue client frame, ClassesServer band widths — README Known issues |
| architecture | 6 | same reviewers, targeted re-audit | no blockers; security 8/13 closed, ScopedDb check mechanism doesn't work in one package (major), 6 minor wording/tests; coverage: import body 8 MiB < AC-169 max (major), 6 minor; diagrams closed, 2 label leftovers | architect: code rule scoped_db_query_outside_store, import body 16 MiB + S-16h, AC-195 (AC-69 split), wording fixes; orchestrator check: scenarios.py 0, 195 AC once each, class diagrams 0, Logical 3 crossed labels in Known issues — phase closed |
| ui | 1 | spec-critic ×2 (UC-1…13+26; UC-14…25) | 7 blocker, 33 major, 17 minor: missing forms and states, texts, numbers; almost all accepted, two left as open questions | orchestrator: about 65 artboards added, texts and data fixed, spec UC-7/14/23, design §4.3 |
| ui | 2 | same reviewers, targeted re-check (texts; dark theme and desktop layouts only by automatic check and the orchestrator's eye) | no blockers; 6 major, about 14 minor | orchestrator: fixed in the artboards, design and docs; one became an open question |
| ui | 3 | spec-critic (targeted: the user's three decisions and round-2 fixes of UC-14…25) | round-2 findings on the listed screens closed; new: 1 major (no command to edit or delete a settlement), 5 minor — all accepted | orchestrator: spec UC-23, design §4.1 and §4.3, ledger artboards; scenarios.py 0. Phase closed |
| deploy | 1 | infra-reviewer, security-reviewer | infra: 1 blocker (protected environments are not in GitLab CE), 10 major, 10 minor; security: 9 major, 17 minor — accepted; 4 questions to the user resolved | orchestrator: deploy.md, design §12 (TB6–TB9), spec AC-199, scenarios, diagram, 2 mock-ups |
| deploy | 2 | same reviewers, targeted re-check | no blockers; 1 major (restore: deleting an account again), 2 minor open, 6 wording — all fixed; checked by the orchestrator against the files, no third round. Phase closed | orchestrator |
| implementation plan | 1 | architect (review mode), spec-critic | no blockers; design side 13 major, 19 minor, 5 phase sizes; coverage side 18 major, 6 minor — accepted; 6 questions to the user resolved | plan-breaker (65 → 70 phases), architect (design §4–§13, deploy §5, spec UC-6/12/13/19, AC-35/45/108) |
| implementation plan | 2 | same reviewers, targeted re-check | round 1 closed (one item partly); new: about 11 major, 16 minor, no blockers — all accepted | plan-breaker (71 phases), orchestrator (design §4.1, §4.6, §9, ui.md rows 15 and 31); fixes checked by the orchestrator against the file and by script, no third round. Phase closed |

## Files produced
- docs/plan/STATE.md
- docs/plan/research/ (private, gitignored: notes, analogs, auto-capture, forecasting)
- .gitignore
- docs/idea.md
- docs/spec.md
- README.md
- docs/design.md
- docs/scenarios.json
- docs/diagrams/ (Logical, ClassesCore, ClassesServer, ClassesClient: src/*.json, .drawio, .png)
- docs/ui.md
- docs/ui/README.md, docs/ui/tokens.json, docs/ui/screens/ (314 PNG)
- docs/ui/prompt.md
- docs/deploy.md
- docs/diagrams/ Physical (src, .drawio, .png)
- docs/plan/implementation.md

## Build
| Phase | Status | Verify | Deviations | Date |
|---|---|---|---|---|
| 1 — Repository skeleton | ✅ | all local commands green, 2 review rounds | configs moved out of the root; `test` pinned to 1.32.0 by Flutter 3.50; `io.flutter:*` outside Gradle locking; lockfile updates by Renovate to be checked on its first Gradle PR | 2026-12-24 |
| 2 — Server health and first e2e | ✅ | all local commands green on the merged code, 2 review rounds | `test-pg` on port 5434 locally; pool of 10 connections, stop within 8 s; Gradle constraints for guava and junit in debug and profile; `postgres` 3.7.2 (3.8.0 was 3 days old) | 2026-12-24 |
| 3 — Web build and security headers | ✅ | all local commands green, 2 review rounds | `<base>` removed instead of a weaker CSP; own wait for a quiet network instead of `networkidle`; TypeScript and Biome added for the browser check | 2026-12-24 |
| 4 — Android toolchain and manifest check | ✅ | all local commands green, 2 review rounds | `:app:lint` instead of the full lint (it fails on the code of Patrol); Gradle memory 3 GB; the source check is a script of its own | 2026-12-24 |
| 5 — Server image and `release.yml` | ✅ | all local commands green except Trivy, see the open question; the push, the signature and the release are proved only by a real tag | `apt-get upgrade` in the image; scripts in `server/image/`; `tool/check_image.sh` tests the image | 2026-12-24 |
| 7 — Core values, commands, plan data | ✅ | all local commands green, 2 review rounds | done before phase 3, it depends only on phase 1; JSON formats added to design §4.1 | 2026-12-24 |
| 8 — Sign-in core and `vektor-admin` | ✅ | all local commands green, 2 review rounds; `vektor-admin` on the deployed container still to be checked by the user | user lock, dummy hash and the 1 MiB body limit taken from phases 9 and 10 | 2026-12-24 |
| 9 — Sign-in limits, expiry, audit log | ✅ | all local commands green, 2 security review rounds without blocker or major | migration 003 replaces the empty `login_throttle` columns; the proxy limit and a forged `X-Forwarded-For` still to be checked by the user after the deploy (deploy §10) | 2026-12-24 |
| 10 — Command pipeline | ✅ | all local commands green, 2 review rounds | idle expiry, `last_seen_at` and the purge of ended sessions taken from phase 9; currencies and thresholds of `UpdateSettings` wait for phase 15 | 2026-12-24 |
| 11 — Sync endpoint | ✅ | all local commands green, 1 review round without a defect in the code | sync rows use the column names; a closed connection is noticed only when the wait ends (≤ 25 s); after a rollback an entity unknown to the old image makes sync answer 500 | 2026-12-24 |
| 12 — `vektor_sync` | ✅ | all local commands green, 2 review rounds | most tests were written after the code and proved by breaks; the first request of `run` does not wait; the server of S-28g runs inside the test with held timers | 2026-12-24 |
| 13 — App foundation | ✅ | all local commands green, 2 review rounds, findings fixed; the Keychain prompt after an update with another ad-hoc signature still to be checked by the user | the drift worker is the official release file with a checksum; on the web `wipe()` empties the database, the file stays; the backup exclusion on iOS has no automated test | 2026-12-24 |
| 14 — UC-1: sign-in, new password, devices | ✅ | all local commands green, 1 review round: 1 blocker and 2 major findings fixed | the change of the password from the settings gets its menu item in phase 17; the name of a device is only the type of its platform; nested screens are a column of 390 without the side bar | 2026-12-24 |
| 15 — Accounts and settings on the server | ✅ | all local commands green, 1 review round without blocker or major | the server creates the account id and returns it; the first balance is stored as `available`; `compat` runs only in CI | 2026-12-24 |
| 16 — Engine: balances, periods, "can spend" | ✅ | all local commands green, 1 review round, 3 major findings fixed | the engine was written before its tests, proved by 77 breaks; dependency `timezone` for days with daylight saving; payments are subtracted already, not from phase 30; the class diagram of the server is behind the code | 2026-12-24 |
| 17 — UC-2: initial setup and accounts screen | ✅ | all local commands green, 2 review rounds and a UX review, all major findings fixed | the setup has 4 steps until modules and notifications exist; settings are saved with a button, the language at once; a new dependency `flutter_timezone` | 2026-12-24 |
| 18 — Manual ledger on the server | ✅ | all local commands green, 1 review round, 1 major finding fixed | the commands are added to `vektor_core` too; a difference below the threshold is not stored as a transaction; the same balance sent with another command id adds a snapshot, no money | 2026-12-24 |
| 19 — Feed and "can spend" breakdown | ✅ | all local commands green, 2 review rounds and a UX review, all major findings fixed | phase 28 replaces `feedNoIncomeText`; phase 30 puts the names of the payments into the breakdown | 2026-12-24 |
| 20 — Quick entry and provisional numbers | ✅ | all local commands green, 2 review rounds and 2 UX reviews, all major findings fixed; S-16 in a window is run by CI | a sent record stays in the outbox with `sent_rev` until the feed has it, local schema 3; "Save and review" comes in phase 23, "Transfer" and the other assignments in 35; a refused record is shown in the feed with "Discard", the rest of UC-26 comes in phase 21; "Save" stays above the keyboard only on the entry and the balance (`staysAboveKeyboard`) | 2026-12-24 |
| 21 — Offline and several devices | ✅ | all local commands green, 1 review round without blocker or major and a UX review, the major finding fixed; S-2j and S-28b in a window are run by CI | `SyncEngine` reports every flush through `onFlushed`; the shared helpers of the desktop tests are in `support.dart`; before phase 24 a feed that the app cannot read must not reject the whole answer of `ApiClient.sync` | 2026-12-24 |
| 22 — Edit and delete manual transactions | ✅ | all local commands green, 1 review round and a UX review, the blocker (the account was replaced when another device archived it) and all major findings fixed; the e2e of the history in a window is run by CI | the local schema 5 loads everything again once, the data stays on the device until then; every sign in the texts must be in the font (`glyphs_test`) | 2026-12-24 |
| 23 — Simple review of large items | ✅ | all local commands green, the new tests seen red or proven by breaking the code; S-15 as an e2e comes in phase 43; a UX review and a review of the code without a blocker, all findings fixed | `Unassign` for the decisions of the review, taken from phases 34 and 59; local schema 7 (`review_items`); `reason` of `Assign` comes with the assignments that need it; one column on a wide window until phases 49 and 50; "Save and review" of phase 20 is done | 2026-12-24 |
| 24 — App release: signed APK and desktop builds | in progress | steps 1–3 done, all local commands green, 1 review round, both major findings fixed (a file could be replaced by its name before it is signed, the check of the locked versions was silent); the workflow itself first runs on the next tag | the APK is signed only with the variable `APK_SIGNING=on`, until then a release has no APK; steps 4 and 5 (the key, the secrets, the approval) are for the user | 2026-12-24 |
| 26 — Plan items and versions (server) | ✅ | all local commands green, 2 review rounds, 2 major findings fixed | the four commands are added to `vektor_core` too; the primary currency cannot change once a plan item exists; only payments, events and goals can be several | 2026-12-24 |
| 27 — Forecaster | ✅ | all local commands green, 2 review rounds without blocker or major | the forecast is too high until the events and the "people and unexpected" line (31), the savings (33) and the debts (62) are deducted | 2026-12-24 |
| 28 — UC-3 and UC-7: income screens and the payout road | ✅ | all local commands green, 1 review round and a UX review, the blocker (an empty screen after the setup) and all major findings fixed; S-4 and S-8 in a window are run by CI | the plan section shows only the payout day and the income until phase 30; a late payout is confirmed from phase 41 on; local schema 4 (`plan_versions`) | 2026-12-24 |
| 29 — Matchers | ✅ | all local commands green, 1 review round without blocker or major | the matchers are not wired into `Ingestor` until phases 34 and 45; `source` is passed to `Transaction` already | 2026-12-24 |
| 30 — UC-4: mandatory payments and everyday spending | ✅ | all local commands green, 1 review round without blocker or major and a UX review, all major findings fixed; S-5 and S-8 in a window are run by CI | the deletion of a payment comes in phase 32, until then it is ended by a date | 2026-12-24 |
| 31 — events of the year, the unexpected and the reserve (server) | ✅ | all local commands green, 1 review round: no error in the sums, the missing tests added | the tests of the engine were written after the code and proven by breaking it; released together with phase 32: until then the app says that the events are not deducted | 2026-12-24 |
| 32 — UC-10 and UC-5: plan screens and history | ✅ | all local commands green, 1 review round and a UX review without blocker, all findings fixed (the sum that each payout has to cover counted ended payments; an undo of the payout day did not say that the forecast goes); S-6 and S-11 in a window on a real server | the local schema 6 has also `periods`: it says when an undo is not possible any more; one local run of `plan_test` in a window hung without frames, three after it passed | 2026-12-24 |
| 33 — UC-6 engine: savings pots and cushion | ✅ | all local commands green, the review is in the row of the PR | a by-date contribution is fixed by `ConfirmPayout` since phase 38 | 2026-12-25 |
| 48 — Android capture: native listener and channel | ✅ | all local commands green, also on the emulator (API 36); the release build tried by hand with the UI closed, the process killed and the phone restarted; the review is in the row of the PR | done before phase 46, it does not need its types; no screen uses it until phase 51, so nothing is caught yet | 2026-12-25 |
| 34 — Transfers, assignments and savings commands | ✅ | all local commands green, 53 breaks of important lines were all seen red; 1 review round without blocker, its 3 major and the minor findings fixed; the second round found 1 major and 2 minor, the UX review 3 major and 3 minor, all fixed | a transfer entered by hand is deleted as a whole already here (a part of phase 58); the app only shows a transfer as one, keeps it as one in the review and deletes it; the screens are in phases 35, 36 and 43 | 2026-12-25 |
| 46 — Parsers and template logic (client) | ✅ | all local commands green, `check_image.sh` and Chrome on the runner only in CI, the review is in the row of the PR | taken before 44: `SaveTemplate` is in the core, until phase 44 the server answers `invalidPayload` | 2026-12-25 |
| 55 — UC-16 client: containers and PDF | ✅ | all local commands green; Linux runs the PDF tests only in CI, the macOS app is built by the job `macos` of `ci.yml`, not required for a merge, and by a release (the local build asked for the Keychain and was stopped), on an Android phone no PDF has been opened yet, the review is in the row of the PR | the PDF works in the Web Worker, so there is a timeout on the web too; `pdfium_dart` instead of `pdfrx`; phase 56 maps `Unreadable` and the signature to texts: `unverified` needs "import anyway" like `invalid`, `valid` must not be shown as "from the bank" | 2026-12-25 |
| 35 — UC-6 screens: savings, pots, cushion, contributions | ✅ | all local commands green; the review is in the row of the PR | no "Archive", "Delete" and "Take money out" on a pot, no transfer rules until their phases | 2026-12-25 |
| 44 — Notifications and templates on the server | ✅ | all local commands green, the review is in the row of the PR | done before phase 43: S-15d without the dismissal; `StatementTemplate` waits for the phases of the statements; migration 010; no client sends the commands yet | 2026-12-25 |
| 36 — Priorities and transfer rules | ✅ | all local commands green; review not done yet | the day and the reason of a new order are on its own screen, not on the next one | 2026-12-25 |
| 38 — UC-9 server: close and open a period | ✅ | all local commands green, about 60 breaks of important lines were all seen red, 44 random chains of 6 payouts add up; 1 review round without blocker, its 2 major and the minor findings fixed together with phase 39 | no new migration; without a confirmation the numbers are those of before; an app of v0.6.0 shows the new period with the right "can spend" and can mark a carried payment, but not the line of the contributions; `noPayout` comes in phase 40, the screens in 41 | 2026-12-25 |
| 39 — UC-9/UC-10 server: shortfall, surplus, deviations | ✅ | all local commands green, about 65 breaks of important lines were all seen red, 44 random chains of 6 payouts with deviations, moved events, cuts and surplus add up; the review is not done yet | no new migration; the command of phase 38 without the new fields works as before; in one PR with phase 38; the screens come in 41 and 42 | 2026-12-25 |
