# Planning state — Vektor

**Docs language:** en
**Phases:** spec ✅ · architecture ⬜ · deploy ⬜ · implementation plan ⬜   (⬜ not started, ⏳ in progress, ✅ closed, ➖ not needed)
**Current step:** spec closed on 2026-12-07. Pause: the user will decide whether architecture / deploy / implementation plan are needed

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

## Files produced
- docs/plan/STATE.md
- docs/plan/research/ (private, gitignored: notes, analogs, auto-capture, forecasting)
- .gitignore
- docs/idea.md
- docs/spec.md
