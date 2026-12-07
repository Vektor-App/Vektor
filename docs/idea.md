# Vektor — Idea

## In my words

A personal finance planner for a person with irregular income: hourly work, paid once a month on a fixed day, a different amount every time, and cliffs ahead (end of a contract, studies, fewer hours). I want to see the **future**: what happens to the money on upcoming payouts, when the emergency cushion fills up, when the money runs out — and not invent a new plan every month.

Quotes from the interview:
- "I stopped liking the app completely, in the sense that we come up with a new plan every time. Every time something is off again compared to a month ago"
- "it doesn't show the future, it doesn't calculate... goals, plans, the future — none of that is visible"
- "from future salaries you subtract only the mandatory items. But what if something else needs to be bought"
- "there will always be something to buy... it's a vicious circle"
- "I'm just humanly too lazy to record all expenses"
- "I want the cushion as early as possible, and then for it to only grow"

The app is for myself, but generalized: the code is open, the server is my own (self-hosted), and one server can host several accounts.

## Problem today

The previous version (a web prototype, single user) is built around the current "payout → payout" cycle: four numbers (on the card − allocated = free; savings separately), envelopes, one-off expenses, goals with a pace of "remainder ÷ number of remaining payouts". After several months of living with it, the following turned out:

1. **The plan is rebuilt every payout.** Goal pace = (goal − saved) / remaining payouts; any withdrawal or income drop makes the pace jump, a goal with a deadline becomes unrealistic and just hangs there.
2. **The future is not visible.** "What if income is lower / higher" scenarios were calculated outside the app, by hand.
3. **The forecast is systematically optimistic.** Only mandatory payments were subtracted from future payouts, while large "unplanned" expenses (gifts, trips, gadgets, holidays) happened almost every month and ate the savings.
4. **Savings could not be spent.** A goal could not be spent or withdrawn from — edits were made directly in the database. The cushion in practice worked as a savings pot for near-term expenses.
5. **Manual entry of every expense gets abandoned.** After two weeks without entry, everything was restored by hand from bank statements (PDF), with errors due to holds and double counting.
6. **Money that bypasses the accounting:** loans from relatives and repayments, a second currency, shared expenses with another person — were entered through workaround records.
7. **Too many entities** (envelopes, one-offs, recurring, reserve, transfers, exchange, shared-expense settlements, second currency) — "way too many, needs reorganizing".
8. **The skipped comes back to life:** closing the cycle re-activated recurring payments that had been deliberately skipped in that cycle.

## Analogs

| Product | What it does well | What's missing / complaints | Source |
|---|---|---|---|
| YNAB | Allocate only money already received; techniques for irregular income (budget on the worst month, a buffer for the next period); savings pots (sinking funds) separate from the cushion; true expenses | Fundamentally against forecasting; editing a goal rewrites past months; paid | [irregular income](https://www.ynab.com/guide/irregular-income), [sinking fund](https://www.ynab.com/blog/what-is-a-sinking-fund), [targets](https://support.ynab.com/en_us/how-to-use-targets-rk5kkI9ks.md) |
| PocketSmith | Day-by-day balance forecast from the current balance; what-if scenarios as toggleable layers over the main one | Unclear how actuals are reconciled with the budget; horizon depends on the plan | [forecasts](https://www.pocketsmith.com/tour/cash-flow-forecasts/), [scenarios](https://learn.pocketsmith.com/article/1248-everything-you-need-to-know-about-scenarios-in-pocketsmith) |
| Monarch | A goal with a fixed contribution — the date is recalculated; two modes of spending from a goal (savings pot / "needs to be restored") | A long-term forecast based on 12-month averages hides income dips | [goals](https://www.monarch.com/blog/goals), [forecasting](https://www.monarch.com/blog/forecasting) |
| Quicken Simplifi | "Left for the month / per day" after bills and goals | Tied to the calendar month | [simplifi](https://www.quicken.com/personal-finance/quicken-simplifi) |
| Lunch Money | The budget period does not have to be a calendar month | Monthly bills with a different period are handled manually; no forecast | [custom periods](https://lunchmoney.app/blog/how-to-set-custom-budgeting-periods) |
| Wallet (BudgetBakers) | Sync, scheduled payments, debts | The forecast ignores future scheduled transactions (admitted by the developer) | [App Store](https://apps.apple.com/pk/app/id1032467659) |
| Actual Budget | Self-hosted; import rules with regex; CSV/OFX/CAMT; deduplication; OpenID multi-user support | Forecast is experimental; the `by` goal pace = remainder ÷ months (the same "jumping pace") | [importing](https://actualbudget.org/docs/transactions/importing), [templates](https://actualbudget.org/docs/experimental/goal-templates), [#4244](https://github.com/actualbudget/actual/issues/4244) |
| Firefly III + Data Importer | Self-hosted; a reusable JSON import config; a public catalog of configs per bank | No forecast; configs reference internal IDs; no shared access | [data-importer](https://github.com/firefly-iii/data-importer), [import-configurations](https://github.com/firefly-iii/import-configurations) |
| ezBookkeeping | Self-hosted; import of CSV/Excel/MT940/CAMT with column mapping, rules and scripts in the UI | No forecast | [github](https://github.com/mayswind/ezbookkeeping) |
| Cashew | Flutter; reads notifications/SMS; loans; goals; the exchange rate is fixed at the time of entry | Sync only through the user's own cloud, no own server; no forecast | [github](https://github.com/jameskokoska/Cashew), [FAQ](https://cashewapp.web.app/faq.html) |
| Budget Blitz | Notification and SMS parsing templates based on key phrases without regex; account by card number; reconciliation by the balance from the notification | Notifications without a sign/balance are skipped if no template is configured | [manual](https://interblitz.github.io/BudgetBlitz-Manual/en/build/html/notifications.html) |
| Bluecoins, Waterfly III | Notification → a draft transaction for confirmation | Draft only, no auto-save | [Bluecoins](https://new.bluecoinsapp.com/guide/bank-notifications/), [Waterfly III](https://github.com/dreautall/waterfly-iii) |

## Typical solutions

**Planning with irregular income.** Allocate only money already received (YNAB), and show the future as a separate forecast. Expected income: minimum/average over N periods, a manual estimate from a date, scenarios. An income cliff is caught in advance only by a manual estimate and a scenario; the average and minimum after a cliff are overstated. — [YNAB](https://www.ynab.com/slaying-the-variable-income-dragon), [Penn State](https://extension.psu.edu/budgeting-with-irregular-income)

**Irregular expenses.** An annual list (true expenses) or a separate "irregular" bucket; spending spikes for a typical household happen roughly once every 4 months, so a forecast without such a line is optimistic. — [YNAB true expenses](https://www.ynab.com/blog/why-embracing-your-true-expenses-is-everything), [Monarch](https://www.monarch.com/blog/flex-budgeting-simplify-your-spending-with-just-one-number), [JPMC Institute](https://www.jpmorganchase.com/institute/all-topics/financial-health-wealth-creation/report-weathering-volatility-2-a-monthly-stress-test-to-guide-saving), [Monzo community](https://community.monzo.com/t/left-over-amount-skewed-by-committed-spending/130793)

**Savings pots and the emergency cushion.** A savings pot is for what can be seen in advance; the cushion is for what cannot. Spending from a savings pot does not reset progress, a withdrawal from the cushion requires restoring it. The rules for "what counts as an emergency" should be set in advance. Cushion: 3–6 months of expenses (Vanguard), 1–3 months of income (Penn State), ~6 weeks of income (JPMC empirics). — [YNAB](https://www.ynab.com/blog/what-is-a-sinking-fund), [Monarch](https://www.monarch.com/blog/goals), [CFPB](https://www.consumerfinance.gov/start-small-save-up/start-saving/an-essential-guide-to-building-an-emergency-fund/), [Vanguard](https://investor.vanguard.com/investor-resources-education/article/understanding-income-volatility-and-emergency-saving)

**Goal stability.** (a) remainder ÷ remaining periods — the pace jumps (Actual `by`); (b) a fixed contribution, the date is the output (Monarch); (c) skip without catch-up (YNAB snooze). Plan versions with a reason for the edit do not exist in the analogs. — [Actual](https://actualbudget.org/docs/experimental/goal-templates), [Monarch](https://www.monarch.com/blog/goals), [YNAB snooze](https://support.ynab.com/en_us/snooze-a-target-HyS4E5rZT.md)

**"Safe to spend".** Balance − mandatory until payout − contributions − reserve for irregular expenses, divided by days. Adding expected income (like PocketSmith Safe Balance) is dangerous with irregular income. A number without a breakdown into its terms does not inspire trust. — [PocketSmith](https://learn.pocketsmith.com/article/55-safe-balance-what-it-does-and-how-it-works)

**Uncertainty.** A numeric range is understandable and barely reduces trust; verbal caveats reduce it. Monte Carlo is for long horizons. — [BoE WP 1196](https://www.bankofengland.co.uk/working-paper/2026/anchors-aweigh-the-effect-of-communicating-forecast-uncertainty), [Winton Centre](https://wintoncentre.maths.cam.ac.uk/projects/communicating-uncertainty)

**Debts and shared expenses.** A balance with each counterparty + shares in a purchase (Splitwise/Beancount) — double counting is impossible by construction. — [Beancount](https://beancount.github.io/docs/sharing_expenses_with_beancount/), [YNAB+Splitwise](https://support.ynab.com/en_us/splitwise-and-ynab-a-guide-H1GwOyuCq.md)

**Auto-entry on Android.** NotificationListenerService: sees the text of bank notifications; the system can silently disable the listener; Android 15 hides notifications containing codes; installing an APK requires a manual "Allow restricted settings" step; from 2027 — developer registration even for APKs (there is a free "limited distribution"). The usual approach is a draft/rule based on the raw text. — [NotificationListenerService](https://developer.android.com/reference/android/service/notification/NotificationListenerService), [Android 15](https://developer.android.com/about/versions/15/behavior-changes-all), [verification](https://developer.android.com/developer-verification), [dontkillmyapp](https://dontkillmyapp.com/)

**iOS.** Notifications from other apps are not accessible; Shortcuts "Transaction" catches only Apple Pay and is unreliable; FinanceKit — only the US/UK App Store. — [forums 749836](https://developer.apple.com/forums/thread/749836), [forums 765516](https://developer.apple.com/forums/thread/765516), [FinanceKit](https://developer.apple.com/financekit)

**Statements.** A realistic order for European banks: CSV → MT940/CAMT → PDF. Pitfalls: containers (a PDF with an embedded password-protected CSV, a PDF inside a signed `.p7s`), several CSV schemes from one bank, encodings and decimal commas, holds do not appear in the statement, "balance after transaction" excludes holds, limits on the export period. A template is more convenient as JSON with forms in the UI (Firefly, Actual); hledger rules are complete but inconvenient on a phone. — [hledger CSV](https://hledger.org/dev/hledger.html#csv), [Firefly JSON](https://github.com/firefly-iii/docs/blob/main/docs/docs/references/data-importer/json.md)

**Deduplication.** Reliable deduplication does not exist ("not possible to reliably detect duplicates in bank CSV"): an ID from the file, otherwise date+amount+account within a window, candidate → confirmation; a hold and a posting have different IDs and dates; currency transactions do not match by amount. — [hledger import](https://hledger.org/dev/hledger.html#import), [Actual #2562](https://github.com/actualbudget/actual/issues/2562), [Mastercard](https://developer.mastercard.com/open-finance-europe/documentation/licensed/aiia-enterprise/accounts/handling-changes/)

**Open Banking.** GoCardless Bank Account Data is closed to new customers (07.2025); for an individual — Enable Banking in restricted mode; bank consent lasts 90–180 days at most, up to 4 requests per day. — [Actual GoCardless](https://actualbudget.org/docs/advanced/bank-sync/gocardless/), [Enable Banking](https://enablebanking.com/docs/api/linked-accounts/), [EBA](https://www.eba.europa.eu/publications-and-media/press-releases/eba-publishes-final-report-amendment-its-technical-standards)

## Taking / Not taking

**Taking**
- The planning unit is the period between payouts (from the previous version; Lunch Money) — income arrives as payouts, not as months.
- The main screen is the payout feed: the current period on top, below it future payouts with a forecast (PocketSmith) — the user wants to see the future.
- The plan allocates only money already received, the forecast is built on expected income that the user sets themselves ("rate × hours from date X") (YNAB + PocketSmith) — this is the only way to see an income cliff.
- Irregular expenses: a list of known events for the year + a "for people and the unforeseen" line in each period with a hint based on the average of marked large expenses (YNAB true expenses, Monarch) — otherwise the forecast is optimistic.
- Uncertainty: a "cautious ↔ usual" range + what-if scenarios as layers that do not change the plan until explicitly applied (PocketSmith, BoE/Winton).
- "Safe to spend" — until the payout and per day, only from what has been received, with a breakdown into terms (Simplifi; against PocketSmith Safe Balance).
- Savings: savings pots (spending from a pot is planned spending) and the emergency cushion (a withdrawal requires a reason and must be restored) (YNAB, Monarch, CFPB).
- The cushion size is set by the user, the hint is 3 months of expenses (Vanguard).
- Goals of two kinds: "by a date" — the deadline is fixed, the contribution grows; "as early as possible" — the contribution is fixed, the forecast gives the date (Monarch). Any plan change is a version with a date and a reason (against YNAB, where an edit rewrites history).
- "The balance is the truth": the last known account balance with its source and time; holds separately. Everyday expenses are not reviewed — they are the difference; only large/special items are marked by hand.
- Bank notifications (Android): small transactions are recorded immediately, large ones (above a threshold) go to the review queue (Bluecoins/Waterfly — a draft); a "no notifications for a long time" check.
- Statement import: CSV and PDF, including containers (a PDF with attachments and a password, a signed `.p7s`) — the user's decision, despite the fragility of PDF.
- Parsing templates are JSON, editable via forms in the app, with a parsing preview (Firefly, Actual, ezBookkeeping, Budget Blitz); synchronized through the server, export/import as a file without personal data and internal IDs.
- Parsing of notifications and statements happens on the device.
- Deduplication: a match by amount and date window — a suggestion to merge; doubtful ones — for confirmation; a hold and a posting are one transaction (Actual, hledger).
- Quick manual entry on all platforms.
- Several accounts on a server, data isolated.
- Shared expenses with a co-payer — between two accounts on the server (both use the app): a shared balance, shares in a purchase (Splitwise) — the user's decision.
- Debts and loans with people outside the app — a balance per counterparty (Cashew, Beancount).
- A second currency is an isolated account; exchange is an explicit event with two real amounts (from the previous version; Cashew fixes the rate at the time of entry).
- Modules (debts, second currency, shared expenses, scenarios) are switched on and off by each user for themselves.
- The Android client is distributed as an APK from the repository releases (without Google Play).

**Not taking**
- A buffer "live on the previous period's income" as a separate entity — if desired, it is simply a savings pot (the minimum).
- iOS auto-entry (Shortcuts "Transaction", FinanceKit) — catches only Apple Pay, unreliable / unavailable in the region; on iOS only manual entry and import.
- Open Banking and banks' personal APIs — consent of 90–180 days, providers closed to individuals; no groundwork "for the future".
- Reading SMS — heavier than notifications under Play policy, banks in the region mostly send push.
- Monte Carlo — excessive for 6–12 payouts.
- A forecast based on 12-month averages (Monarch) — hides income dips.
- The "remainder ÷ remaining payouts" pace for "as early as possible" goals — the source of "a new plan every month".
- Distributing every expense into envelopes/categories — the user is too lazy, the accounting gets abandoned.
- Google Play / F-Droid at launch.

## First version

Main scenario:
1. The user registers on their own server, installs the Android APK (or desktop/web), grants access to bank notifications.
2. Creates accounts (card, savings, optionally an account in a second currency), enters current balances.
3. Describes income: the payout day, the expected amount "rate × hours" and the date from which it changes; a cautious variant.
4. Adds mandatory payments, known events of the year (holidays, trips), savings pots, the cushion, and goals "by a date" / "as early as possible".
5. Lives: bank notifications update balances on their own; large transactions land in the review queue (regular / from a savings pot / from the cushion with a reason / debt / shared expense); optionally imports a statement for reconciliation.
6. Sees the feed: how much can be spent until the payout and per day; what will be on upcoming payouts within the cautious–usual range; when the cushion will fill up; where there will not be enough.
7. On payout day confirms the income, allocates the money that arrived according to the plan; if something changes — rebuilds the plan (a new version with a reason) or marks a one-off deviation.
8. Checks what-if scenarios (a different rate, fewer hours, no contract) — as a layer, without changing the plan.

Definitely out of scope: syncing with banks via API/Open Banking, auto-entry on iOS, publishing to app stores, investments, auto-categorization of everyday expenses.
