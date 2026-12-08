# Planning state — Vektor

**Docs language:** en
**Phases:** spec ✅ · architecture ✅ · ui ⏳ · deploy ⬜ · implementation plan ⬜   (⬜ not started, ⏳ in progress, ✅ closed, ➖ not needed)
**Current step:** architecture closed 2026-12-08 → ui (gosyav-kit ui-design): screen inventory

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

## Open questions
- [ ] Fate of uncommitted changes in v1 (FixationModal, cycle.ts, store.ts, scenario.test) — outside this planning (to whom: user)

## Out-of-project findings
- (none)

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

## Files produced
- docs/plan/STATE.md
- docs/plan/research/ (private, gitignored: notes, analogs, auto-capture, forecasting)
- .gitignore
- docs/idea.md
- docs/spec.md
- README.md
- docs/design.md
- docs/diagrams/ (Logical, ClassesCore, ClassesServer, ClassesClient: src/*.json, .drawio, .png)
