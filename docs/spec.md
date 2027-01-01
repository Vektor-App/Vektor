# Vektor — Specification

Sources: `docs/idea.md` (the Taking / Not taking section — the user's decisions, with links to the research there), `docs/plan/STATE.md`, the user's answers to the spec questions (2026-12-06, 2026-12-07).
The project is public: people are named by role, currencies are "primary" and "secondary", and the amounts in examples are made up (c.u. — conventional units).

## 1. Goal

A personal finance planner for a person with irregular income: payouts arrive on a schedule, but the amount floats, and there are gaps. The app shows the future by payouts: what will be on each of the upcoming payouts, when the emergency cushion and goals will be reached, where money will fall short. The plan is not reinvented every month: it changes only through an explicit revision that has a date and a reason. Everyday spending does not need to be recorded.

How we will know it worked (checked manually by the user after 3 periods of real use on Android; these are product goals, not tests):
- the balance of every everyday account in the primary currency that has notifications connected updates by itself (from notifications) at least once every 3 days, and the user never had to reconstruct spending retroactively from a statement;
- no plan change was made bypassing the app (by editing data manually on the server), and every change has a version with a date and a reason;
- per period, the user makes at most one plan revision, and all other deviations are recorded as one-offs;
- payday (confirm the income, allocate, review the queue) takes at most 10 minutes;
- the feed shows 12 future payouts, and for the emergency cushion and every "as early as possible" goal a forecast date is visible;
- for every closed payout it is visible how far the forecast made at the start of the previous period diverged from the actual result.

## 2. Users and actors

| Actor | Who | What they want |
|---|---|---|
| User | The account owner on the server: a person with irregular income. One server can have several independent users | See the future by payouts, understand how much can be spent now, save without a "new plan every month", not record every expense |
| Joint payer | Another user of the same server, with their own account, with whom the user has shared expenses. Both have the currency of their ledger as their primary or second one; their primary currencies can differ. There can be several joint payers, each with their own ledger | See the shared balance and shares, not count one expense twice |
| Counterparty | A person outside the app with whom the user has debts or loans. Does not log in, exists only as a record in the user's data | — (an actor only in the data) |
| Server administrator | The one who deployed the server for themselves (often the user themselves). Works only through console commands on the server. There is no administrator role in the app | Start the server, create accounts and reset passwords without seeing users' financial data |
| Banking app | An external system on the user's phone (Android) | Sends notifications about transactions, which the client reads |
| Bank (statement) | An external source of statement files, CSV and PDF | A file that the user downloaded themselves and uploaded to the app |

## 3. Use cases

### General rules

**Terms.**
- **Savings pot (goal)** — money set aside for an expense that is visible in advance. A savings pot always has a target amount and a kind: "by a date" or "as early as possible". "Goal" and "savings pot" mean the same thing in this document.
- **Emergency cushion** — money for what cannot be seen in advance. One per account.
- **Contingency reserve** — a special savings pot with no goal and no contribution, always on an everyday account. It is replenished only from the unspent remainder of the "for people and the unexpected" line (UC-5).
- **Savings** — savings pots, the emergency cushion and the reserve together.
- **Plan items** — expected income, mandatory payments, everyday spending for the period, yearly events, the "for people and the unexpected" line, contributions to savings pots and the emergency cushion, the order of priorities.

**Plan and fact.**
- Planned numbers: plan items and the forecast. Actual ones: balances, transactions, confirmed payouts, deposited contributions, withdrawals, exchanges, settlements.
- The plan does not become fact on its own. That is done either by a user action (confirm, mark, review), or by an event from an external system (notification, statement) matched to a plan item with the user's confirmation or by a rule the user set in advance (UC-6).

**"Was → became".** When an event changes a derived value (a contribution, a forecast date, the accumulated amount, an exchange rate, shares), the "before" and "after" values are remembered at the moment of the event. Later they are not recalculated from current data.

**Money.** All calculations of the feed, the forecast and "can spend" use only the primary currency. The secondary currency is kept separately (UC-21).

**Account balance.**
1. A balance snapshot is a value, a kind (available or posted), a source (notification, statement, manual) and the moment for which it is valid.
2. The truth is the freshest snapshot of the account by moment.
   - The moment of a notification snapshot is the notification time, of a manual entry the entry time.
   - A statement snapshot is stated for date D and is valid at the end of day D in the account's time zone. So it is fresher than any snapshot with an exact time on the same day D and older than any snapshot of day D+1.
   - If the moments are exactly equal, the snapshot recorded later is the truth.
3. Current available balance = the available balance from this snapshot + the sum of transactions not included in the snapshot.
   - If the snapshot is posted, open holds (UC-18) with a time no later than the snapshot moment are first subtracted from it. A hold later than the snapshot is counted once — as a transaction not included in the snapshot (item 4).
   - Cancelled holds are not counted.
4. Which transactions count as included in the snapshot:
   - a transaction that arrived in the same notification as the balance ("balance after the transaction") is included in this snapshot and is not added a second time;
   - a transaction with an exact time (from a notification, manual entry) is included if its time is no later than the snapshot moment;
   - a transaction with only a date (a statement line) is included if its date is no later than the snapshot date. So statement transactions dated the snapshot day or earlier do not change the current balance.
5. A duplicate candidate (UC-18) is counted in the balance once until the user decides: the transaction that arrived first is counted. If the user decides "these are different", the second one is added to the balance as well.
6. "Can spend" and the forecast are calculated from the current available balance.
7. **New snapshot discrepancy.** When a new snapshot (from a notification, statement or manual entry) becomes the freshest, it is compared with the account's calculated balance at its moment (per items 3–4, taking into account the transactions included in this snapshot). The difference is unaccounted transactions, their source is the snapshot's source:
   - difference below the large-transaction threshold: negative — everyday spending of the period, positive — reduces the period's everyday spending (as an unlabelled small inflow);
   - difference at or above the threshold — an unknown large transaction (an expense or an inflow) in the "review" queue (UC-14).

   The first snapshot of an account (when it is created) is compared with nothing. A snapshot that did not become the freshest when recorded creates no discrepancy.
   - A posted snapshot is compared after subtracting open holds per item 3: the snapshot value minus holds no later than its moment — against the calculated available balance.
   - When comparing a statement snapshot for date D, lines of the same statement dated D are not considered included in the previous snapshots of day D (item 4): for the calculated balance they are added to them. The exception is lines that have already settled the unknown transaction of the discrepancy of such a day-D snapshot (the "Late-arriving transaction" sub-item): they are considered included in it.
   - **Late-arriving transaction.** A transaction recorded after the snapshot that produced the discrepancy, but included in it per item 4 (for example, an expense sent from the device after connectivity was restored, or a statement line with the snapshot date), automatically reduces the unreviewed unknown transaction of that discrepancy of the same sign by its amount, not below 0. At zero the item leaves the "review" queue. If the unknown transaction has already been reviewed, a merge with it is offered (UC-18) regardless of the source. The late transaction itself is recorded by the usual rules: for example, an expense at or above the threshold from a notification or statement goes to the "review" queue as a large one, and a manual entry keeps the kind it was entered with.
   - **What does not fit a reviewed unknown transaction.** After the review a late transaction can still show that the difference was made of something else. An unknown transaction reviewed as everyday, "other large" or "other income" in the open period is reduced by late ones as before. One that is a payment, "people and unexpected", the spending of an event, a transfer, a contribution, merged with another transaction or in a closed period keeps its amount. What of the difference is then in no transaction, not below the threshold, is one more unknown transaction in the "review" queue. It can have the other sign. Example: the balance is 300 lower than calculated, the user has said that the unknown 300 was the rent, and later an expense of 250 from before the balance arrives. The balance does not change, but 300 + 250 were not missing from it, so an unknown inflow of 250 waits for the user: either there was one, or the 250 is a part of the 300. When the reason goes, for example the expense of 250 is deleted, the item goes too.

**Time.**
- An account has a time zone, set during setup. "Today", "payday", "days until payout", "transaction date" are calculated in it. Event moments are stored exactly and shown in the account's time zone.
- A time zone change takes effect from the moment of the change. Dates of closed periods, confirmed payouts and already recorded transactions do not change. Only "today" and "days until payout" are recalculated.
- "Within ± N days" counts calendar dates in the account's time zone, both ends included: dates exactly 3 days apart are within ± 3 days, 4 days apart are not. Percentage tolerances include their bound: a difference of exactly 5% (or 10%) is within the tolerance.

**Contribution deposited.**
1. A contribution to a savings pot or the emergency cushion counts as deposited (the accumulated amount grows) only when a transfer transaction to the account of that savings pot or cushion is visible and is assigned to it.
2. The transfer can come from a notification, from a statement or from manual entry. The assignment is made by the user during review (UC-14) or by a transfer rule the user set in advance (UC-6).
   - A single credit to a savings account can also be **money from outside**: a gift, interest. When the user assigns such a credit to a savings pot or the cushion, the app asks where the money is from: "a transfer from my own account" or "money from outside". Without an answer nothing is saved. Money from outside increases the accumulated amount, but it is not a contribution (item 4).
   - A credit that was assigned before the app asked has no answer: it counts as a transfer from an own account. The answer can be given or changed later, also in a closed period, whose snapshot does not change. A change of the answer never merges the credit with a debit: only the user does that, at the debit. So changing it back gives the first numbers again.
   - A credit that a transfer rule has assigned is a transfer from an own account. The user can change that.
   - A transfer with both sides visible is always from an own account.
3. **A transfer between own accounts is one event.** A debit from one own account and a credit to another with the same amount within a ± 3 day window are merged into one transfer automatically, before review and before transfer rules are applied. The assignment (to a savings pot, the emergency cushion, etc.) is applied to the transfer once, no matter how many sides arrived. If the second side arrives after the assignment, it is attached to the already assigned transfer and does not change the accumulated amount.
   - A merged transfer (both sides visible) immediately gets the assignment "transfer between own accounts", regardless of the large-transaction threshold, and does not count as everyday spending. If one of the sides was recorded as everyday before the merge or sat in the "review" queue, it becomes part of the transfer, and the queue item goes away.
   - Exception: if one of the sides is a savings account and the transfer rule did not fire, a merged transfer not below the threshold sits in the "review" queue so that the user picks a savings pot or the emergency cushion (UC-6, UC-14). Below the threshold — it is visible in the account history, and can be assigned from there.
   - A single side without a pair is recorded by the general rule: below the threshold — everyday, not below — into the "review" queue.
   - Exception: a debit that fits a credit answered with "money from outside" is not merged with it and no transfer rule is applied to it. It waits in the "review" queue, also below the threshold, unless the user has entered it as everyday. If the user says there that it is a transfer to that account, the two sides are merged, and the money is from an own account.
4. Undeposited contribution of the period = the period's planned contribution (with one-off deviations) − the sum of transfers assigned to that savings pot or cushion in this period. If the result is below 0, it is taken as 0. A transfer above the contribution is an additional contribution of this period.
   - Money from outside is not in this sum: the contribution from the payout stays, and neither "can spend" nor "not allocated" changes. But a savings pot never needs more than is missing to its goal: when the money from outside fills it, there is nothing left to set aside.

**Belonging to a period.**
- A plan item (a mandatory payment, a yearly event) belongs to the period that the payout opens if its date is not earlier than the earlier of two dates of this payout — expected and actual (until the payout is confirmed — the expected one). So with a delayed and with an early payout, the items between the two dates fall into the new period and do not fall into the old one's closing list. Examples: the payout was expected on the 15th, confirmed on the 18th — a payment on the 16th is in the new period; expected on the 15th, confirmed on the 13th — a payment on the 14th is in the new period.
- Transactions belong to a period by actual dates: a period starts with the actual payout date (UC-9).

**Initial period.**
1. Starts at the moment initial setup (UC-2) completes and lasts until the first confirmed payout (UC-9).
2. It has no allocation and no planned contributions to savings pots and the emergency cushion: there are no undeposited contributions. A transfer assigned to a savings pot or the cushion increases the accumulated amount as usual (the "Contribution deposited" rule).
3. In it, the everyday spending plan applies — the full amount per period, without recalculation to the length of the initial period — as do mandatory payments and yearly events dated within it (subtracted as in a regular period). The "for people and the unexpected" line is not counted in the initial period, and the reserve is not replenished when it closes. F₀ (UC-7) is calculated by the usual formula.
4. The balance at the start of the initial period is the balances entered during setup (UC-2). For an account created later — its first entered balance. Actual everyday spending is calculated from them (UC-4, item 6).
5. At the first confirmed payout the initial period closes without a list of open items (UC-9, step 2 is skipped). Unpaid payments stay in it as "not marked" and are not carried over to the new period.
6. For the first payout "forecast → fact" is not shown: there was no previous period with a forecast.

### UC-1. Signing in
- **Actor:** user (the account is created by the administrator with a console command, UC-27).
- **Trigger:** first launch of the client or an expired session.
- **Main flow:**
  1. The user enters their server address, login and password.
  2. On the first sign-in with a temporary password the client requires setting a new password. Nothing else is available until it is set. The new password has from 10 to 1000 characters and differs from the login and from the temporary password. A temporary password is valid for 72 hours after it was issued.
  3. The server checks the data, the client opens the feed (or initial setup UC-2, if it has not been completed).
  4. The session on the device lives until the user signs out or 90 days pass without a single request to the server. Changing the password ends all the user's other sessions.
  5. The user sees a list of their devices with active sessions and can terminate any of them.
  6. Signing out deletes this account's data from the device, including original notification texts and unsent records (after the warning below). If the session was terminated from another device or by a password change or reset, the device also deletes this account's data at the next request. If the session expired after 90 days without requests, the data stays on the device until the next sign-in. A password change gives no warning about other devices: their unsent records and original notification texts are deleted at their next request.
- **Alternative / error:**
  - Wrong login or password — the message "wrong login or password" without specifying which exactly is wrong. After 5 failed attempts in a row, sign-in for this login is suspended for 15 minutes, and this is shown. The count of failed attempts starts again from 0 after a successful sign-in, after a correct current password (password change, account deletion), after the suspension ends and after 90 days without a failed attempt.
  - A wrong current password when changing the password or deleting the account counts toward the same 5 attempts and the same 15-minute suspension.
  - The server is busy checking other passwords — "server busy, try again later"; nothing is counted as a failed attempt.
  - Server unavailable or the address is wrong — the message "server unavailable". The entered address and login are kept, no session is created, there is a retry.
  - Forgotten password — the administrator sets a new temporary password with a console command (UC-27), all of the user's sessions are terminated, and a suspension of sign-in ends: the new password works at once.
  - Signing out while records made offline have not been sent yet — the warning "N unsent records will be lost" with a confirmation. Without confirmation the user stays signed in and nothing is lost.
- **Result:** the user sees only their own data. Other accounts' data is unavailable both through the client and through the server. The exception is shared-expense ledgers with linked joint payers (UC-22, UC-23).

### UC-2. Initial setup
- **Actor:** user.
- **Trigger:** first sign-in to an account with no data.
- **Main flow:**
  1. Sets the interface language, the primary currency and the time zone.
     - Language: English, Russian or Ukrainian. By default — the device language if it is one of the three, otherwise English. The language is stored in the account and is the same on all devices.
     - The default time zone is the device's time zone.
  2. Chooses modules: debts, second currency, shared expenses, what-if scenarios (UC-24). All are off by default.
  3. Creates accounts: name, type (everyday or savings), currency (primary; secondary — only if the UC-21 module is enabled in step 2). For each, enters the current balance, the entry time is remembered.
  4. Sets the large-transaction threshold — one amount in the primary currency for the whole account (example: 200 c.u.). If the second-currency module is enabled, a separate threshold in the second currency is set for its accounts. Thresholds can be changed later in settings; the change does not affect already recorded transactions.
  5. Moves on to income (UC-3). Mandatory payments, everyday spending, yearly events, savings pots and the emergency cushion can be created right away or later.
  6. On Android, connecting bank notifications is offered (UC-12). The step can be skipped.
- **Alternative / error:**
  - The user interrupts setup — what was entered is saved, and on the next sign-in they continue from the same step.
  - **Changing a currency later**, in the settings. The primary and the second one are always different. A new currency needs its own large-transaction threshold at the same time. When a currency is fixed, the settings say why.
     - The primary one can be changed only while there is no account (an archived one counts), nothing in the plan (what was deleted counts), no debt record and no link with a joint payer, active or broken. An invitation that waits does not fix it.
     - The second one can be changed only while its module is on, there is no account in it (an archived one counts) and no active link whose ledger is in it. A broken link and an invitation that waits do not fix it (UC-22, UC-23).
  - No accounts at all — the feed shows the empty state "add an account and the current balance" with a single button.
  - No income (UC-3 not completed) — the feed shows current balances and "can spend", and instead of future payouts — "set up payouts to see the forecast".
- **Result:** there are accounts with balances and entry times, the feed opens. From the completion of setup the initial period runs (General rules, "Initial period").

### UC-3. Income: payout schedule and expected income
- **Actor:** user.
- **Trigger:** setup or a change of terms (a new rate, fewer hours, end of a contract).
- **Main flow:**
  1. Sets one payout schedule: a day of the month (example: the 15th) and the receiving account. This schedule defines the periods.
     - The expected payout date is this day of the month without a shift for weekends. The actual date is refined at confirmation (UC-9).
     - A change of the payout day applies from the payout after the next one: the next expected payout keeps its date. The first schedule (when there was none) applies at once.
     - If the month has no such day (the 31st), the expected date is the last day of the month.
     - The day is chosen in a grid of the numbers 1–31, 7 in a row, in a panel over the form. One tap chooses the day and closes the panel. The numbers have no days of the week: the day repeats every month. For the 29th, 30th and 31st the form says what happens in a short month.
  2. Sets the expected income per payout with two values: usual and cautious. Each value is either an amount or "rate × hours" (example: 20 c.u. × 120 h = 2,400 c.u.; cautious 20 × 90 = 1,800). "Rate × hours" is rounded to the cent, half to even.
  3. Each value takes effect from a date. Changes can be set in advance: "from the 1st of next quarter — 1,500 / 1,000", "from date X — 0 (the contract ended)".
  4. Each change of expected income is a plan version (UC-10).
  5. Other income (side job, refund, gift) is one-off inflows. They are counted as fact when they arrive (UC-14: the assignment "other income"), do not open a new period and are not included in the forecast in advance.
- **Alternative / error:**
  - The cautious value is greater than the usual one — saving is blocked with the message "cautious income cannot be greater than usual".
  - Effective date in the past — allowed, but not earlier than the start of the current period (UC-10). Within the current period the change applies only to unconfirmed payouts (for example, a delayed one, UC-8). Confirmed payouts and their snapshots are not recalculated.
  - Income 0 from some date — valid. The feed shows payouts with zero and highlights on which payout the money runs out.
- **Result:** the feed builds the forecast for future payouts in two variants — usual and cautious.

### UC-4. Mandatory payments and everyday spending per period
- **Actor:** user.
- **Trigger:** setup or a new regular payment appearing (rent, communications, a subscription).
- **Main flow:**
  1. Creates a payment: name, amount, frequency (every period / once every N periods / once a year / specific dates), day or date, account, validity "from … to …" (optional). The day of the month is chosen in the same grid as the payout day (UC-3, step 1); for a payment once a year the grid has as many days as the chosen month (29 for February), and 31 until a month is chosen. When another month is chosen and it does not have the chosen day, the day becomes the last one of that month. In a month without the day of the payment the payment is due on the last day of the month, like a payout. Specific dates are chosen in a calendar.
  2. The payment falls into every period its date belongs to (General rules, "Belonging to a period"), and into the forecast of future payouts.
  3. In the current period the user marks the payment as paid. Or the app suggests a matching transaction as the payment, and the user confirms it with one action. A matching transaction is an expense from the same account, with an amount that differs from the planned payment amount by no more than 5% of the plan amount, and a date within ± 3 days of the payment date. Without confirmation the payment stays unpaid.
  4. A payment can be skipped in the current period (a one-off deviation, UC-10): it is marked "skipped" and is no longer counted in this period. While this period is current, the user can bring the payment back: it is unpaid and counted again.
  5. **Everyday spending per period** is one amount set by the user (food, transport and other small things). It is part of the allocation plan (UC-9) and of the forecast of every future payout (UC-7).
     - Next to it is a hint: the average actual everyday spending over the last 6 closed periods, rounded to the cent (half to even). The initial period is not part of the hint and does not count as a closed period for it. The hint changes nothing by itself: accepting it is a plan version (UC-10).
  6. **Actual everyday spending of a period** is calculated across everyday accounts in the primary currency:
     - formula: balance at the start of the period + labelled inflows − balance at the end of the period − labelled outflows + my shares in shared expenses paid by a joint payer, only from ledgers in my primary currency;
     - the balance at the start of the period is the calculated balance (the general rule "Account balance") at the start of the actual date of the payout that opened the period, before its credit. For the initial period — the balances entered during setup (General rules, "Initial period"). The balance at the end is the same at the start of the actual date of the next payout (for the current period — the current balance). The payout itself is among the labelled inflows;
     - labelled inflows — everything reviewed as a payout, other income, a transfer from own account, an exchange from the second currency, receiving on a debt, a received settlement;
     - labelled outflows — large expenses, payments of mandatory payments, expenses for events, transfers to own accounts (including to savings pots and the emergency cushion), an exchange into the second currency, lending on a debt, a sent settlement, a joint payer's share in a shared expense that I paid from an everyday account in the primary currency or with "No account" (UC-23, step 7);
     - nothing of a ledger in my second currency is in this formula: neither my share nor the joint payer's, neither an expense nor a settlement (UC-23);
     - a shared expense that I paid, or a settlement, "from an account in another currency" (UC-23, step 7) is not in this formula either, neither my share nor the joint payer's: no money left or came to my accounts in the primary currency;
     - the joint payer's share is at most the transaction it was paid with, also when the record has a larger amount: my own share is never below 0;
     - a share is counted by the day of the transaction it was paid with; without a transaction in the app, or when the joint payer paid, by the day of the record;
     - unlabelled small inflows (refunds, cashback) reduce everyday spending;
     - transfers between two everyday accounts in the primary currency cancel each other out and do not affect the result;
     - a merged transfer between own accounts is labelled automatically (the "Contribution deposited" rule, item 3), so it does not count as everyday spending even if it is below the threshold.
- **Alternative / error:**
  - Changing a payment amount from some date is a new plan version (UC-10). Past periods show the former amount.
  - A payment not marked by the end of the period — see period closing in UC-9.
  - There are no closed periods yet (only the initial one is closed, or none) — the everyday spending hint shows "not enough data: at least 1 closed period needed".
  - The payout is delayed (UC-8) — a payment dated after its expected date (it is in the deductions of payout 1) can be marked as paid in advance, including through a suggested transaction. When the period opens, it arrives already paid, and its transaction counts as a labelled outflow.
- **Result:** mandatory payments are part of "can spend" (UC-8) and of the forecast (UC-7), everyday spending — of the allocation and the forecast.

### UC-5. Irregular spending: yearly events, the "for people and the unexpected" line, reserve
- **Actor:** user.
- **Trigger:** setup; a known large event appearing; payday.
- **Main flow:**
  1. Creates yearly events: name, date or month, expected amount (example: a holiday, 300 c.u., December; a trip, 800 c.u., July 15). An event can repeat every year.
  2. The event falls into the period that contains its date (General rules, "Belonging to a period"). An event with a month M and no date falls into the period that contains the 1st of month M. The event reduces the forecast of that payout.
  3. Sets the "for people and the unexpected" line: an amount for each period. The line exists in every period, in the allocation plan and in the forecast of every future payout.
  4. The app shows a hint: the average amount of large expenses labelled during review as "for people / unexpected" (UC-14) over the last 6 closed periods, rounded to the cent (half to even). The initial period is not part of the hint and does not count as a closed period for it. The hint changes nothing by itself: the user can accept it as the new line amount (this is a plan version, UC-10) or reject it.
  5. When the event happened, a large expense is linked to it during review. The difference "expected → spent" is remembered.
  6. **Contingency reserve.**
     - The reserve is created when the user first sets the line. At that moment the user chooses the reserve account among everyday accounts in the primary currency, by default — the payout's receiving account. The account can be changed later to another everyday one; this is a plan version.
     - The reserve is always subtracted from "can spend" (UC-8).
     - When the period closes (UC-9), the unspent remainder of the line goes to the reserve: the accumulated amount in the reserve grows without a transfer between accounts. This is the only exception to the "Contribution deposited" rule.
     - The emergency cushion takes no part in this.
  7. A large expense labelled "for people / unexpected" first uses up the current period's line, and what is not covered — the reserve. It is visible what the expense was covered from.
- **Alternative / error:**
  - While there are no labelled expenses, the hint shows "not enough data: at least 1 closed period with labelled expenses needed". A closed initial period does not clear this message.
  - Initial period (General rules) — yearly events dated within it are counted as usual, the "for people and the unexpected" line does not apply, and the reserve is not replenished when it closes.
  - The line is not set — the feed shows a warning "forecast without a contingency reserve, most likely overstated".
  - The expense is larger than the line and reserve combined — the uncovered part simply reduces "can spend" (the money has already left the account), and the emergency cushion is not touched automatically. The user can separately record a withdrawal from the cushion (UC-11).
  - The event passed with no expense linked — see period closing in UC-9.
- **Result:** the forecast includes both known events and a contingency reserve, and what is unspent on the unexpected is not lost.

### UC-6. Savings pots (goals), emergency cushion, transfer rules
- **Actor:** user.
- **Trigger:** a decision to save.
- **Main flow:**
  1. **Savings pot (goal)**: name, the savings account where its money lies, target amount and kind:
     - "by a date" — the date by which the amount is needed. The deadline is fixed, the contribution can grow:
       - contribution per period = (goal − accumulated) ÷ number of remaining payouts, rounded up to the cent;
       - remaining payouts are the payout that opens the current period and all future payouts with an expected date no later than the goal date. A payout on the date itself is included;
       - the contribution is calculated and fixed when the period opens (UC-9) and does not change within the period;
       - the contribution is not below 0 and not above what is missing to reach the goal;
       - when the goal is reached (accumulated ≥ goal), the contribution stops (0), the savings pot is marked "reached" and waits for a spend (UC-11) or archiving (UC-25). The "deadline passed" mark is not set on a reached savings pot;
     - "as early as possible" — a fixed contribution per period. The forecast shows the date of reaching in the usual and cautious variants. The last contribution is not more than what is missing to reach the goal. When the goal is reached, the contribution stops.
  2. **Emergency cushion** — one per account, on a savings account.
     - The user sets the size; the hint is 3 × (mandatory payments + everyday spending + the "for people and the unexpected" line per period) by the current plan.
     - The contribution is fixed and continues always, including after the cushion is full: the cushion grows without an upper bound.
     - The size is only a status threshold: "building" (until first reached), "full" (accumulated ≥ size), "recovering" (after a withdrawal, while accumulated < size).
     - The forecast gives the date the size is reached.
  3. Savings pots and the emergency cushion are tied to a savings account. The reserve is tied to the everyday account chosen in UC-5.
     - If the user has no savings account at all, a savings pot or cushion cannot be created. Instead of the form, "savings pots and the cushion need a savings account" is shown with the action "create a savings account".
     - The accumulated amount is subtracted from "can spend" if the account is everyday (that is, for the reserve).
     - If the accumulated amount on an account is greater than its available balance, the account shows "set aside more than is in the account: N".
     - **Opening amount.** When a savings pot or the cushion is created, the user can say how much of what is on its account is set aside for it already. It is not a contribution: "can spend" and the everyday spending do not change. It is not more than the balance of the account less what is set aside there. It stands in the history of the savings pot.
  4. **Set aside a contribution** — make a transfer to a savings account and assign it to a savings pot or the emergency cushion (the "Contribution deposited" rule, UC-14). One transfer can be split between several savings pots. For a single credit the user also says whether the money is from an own account or from outside.
  5. **Transfer rule** — the user sets: "transfer to account A (optionally — from account B) for amount S → savings pot K / emergency cushion".
     - The amount must match S exactly.
     - The rule is applied to a transfer after its sides are merged (the "Contribution deposited" rule, item 3) and only once.
     - Without a source account, the rule fires on a credit to A. If the source account B is set, the rule also fires on a single debit from B for amount S — for savings accounts that have no notifications. A second side that attaches later does not change the accumulated amount.
     - A matching transfer from any source is assigned automatically, even if its amount is below the large-transaction threshold.
     - The feed shows "set aside by rule" with the action "cancel assignment". The line stays until the period in which the rule fired closes; after that the assignment can still be cancelled from the account history (UC-14).
  6. **Priorities.** The user sets the order of plan items once: mandatory payments, everyday spending, events, the "for people and the unexpected" line, contributions to each savings pot and the emergency cushion. The order is needed when the payout is not enough (UC-9).
  7. Changing a goal, contribution, date, size, account or the order of priorities is a plan version (UC-10).
- **Alternative / error:**
  - "Not on track for the date". A "by a date" savings pot is marked "not on track" if on at least one of the remaining payouts in the cautious forecast its contribution is greater than what is left of that payout's cautious income after the items that rank higher in the order of priorities.
    - Two actions are shown: move the date or reduce the amount (both are a plan version with a reason).
    - One can do nothing — then the contribution keeps growing, and the mark stays.
  - A goal date in the past at creation — forbidden with a message.
  - "Deadline passed". It is checked not by calendar date but when the period opened by the last of the remaining payouts closes (that is, when the payout following it is confirmed). The last payout that arrived after the goal date (a delayed one) is still counted: when it is confirmed, the contribution is calculated as usual. If the goal is not reached when its period closes, the savings pot is marked "deadline passed, X of Y reached". In the new and following periods its contribution is 0 until the user sets a new date or switches the savings pot to "as early as possible" (a plan version).
  - The forecast does not reach an "as early as possible" goal within the feed horizon — "not earlier than in 12 payouts" is shown instead of a date.
  - A transfer to a savings account without assignment — the accumulated amount does not change. The transfer sits in the "review" queue if it is not below the threshold. If below — it is visible in the account history and can be assigned from there.
- **Result:** for every savings pot, the reserve and the emergency cushion, the account, accumulated / goal, this period's contribution (deposited / not deposited) and the date (fixed or forecast) are visible.

### UC-7. Payout feed and forecast (main screen)
- **Actor:** user.
- **Trigger:** opening the app.
- **Main flow:**
  1. At the top — the current period:
     - dates "from payout to payout";
     - "can spend" (UC-8);
     - account balances (available and, if known, posted) with the source and update time;
     - holds separately;
     - the number of items in the "review" queue;
     - warnings: notification silence, "not on track", duplicates, "set aside more than is there", undeposited contributions.
  2. Below — 12 future payouts, k = 1…12. Period k runs from payout k to payout k+1.
     - The chart always shows all 12.
     - The list shows the 3 nearest ones and, when it is further away, the first payout with a shortfall. The rest are folded under "Show all 12"; one tap shows them, another one folds them again. All 12 are available, and folding changes no number. The shortfall is that of the main forecast, also while a scenario is turned on (step 5).
  3. **Free balance after payout k** (Fₖ) is calculated separately for the usual and the cautious variant:
     - F₀ = "can spend until payout" (UC-8) − the unspent part of the current period's everyday spending. Unspent part = the period's everyday spending plan − actual everyday spending since the start of the period (UC-4), not below 0;
     - Fₖ = Fₖ₋₁ + expected income of payout k + expected debt repayments to me dated in period k − (mandatory payments, yearly events, the "for people and the unexpected" line, everyday spending, contributions to savings pots and the emergency cushion of period k) − my debts with a repayment date in period k;
     - Fₖ carries over cumulatively: both a surplus and a shortfall pass to the next payout;
     - contributions of period k simultaneously increase the forecast accumulated amount of savings pots and the cushion, and forecast dates are calculated from it.
  4. For each payout the following are visible:
     - expected income as a corridor "cautious ↔ usual";
     - deductions by group; the group of contributions is called "Contributions to savings pots and the cushion";
     - Fₖ in both variants;
     - marks: "savings pot X reached", "cushion full", "short by N c.u." (if Fₖ < 0 in the cautious or the usual variant). In the list of payouts the first shortfall carries the mark; later negative payouts show the negative number, and the mark is on the payout's own page.
  5. If the what-if module is enabled, one or several scenarios can be turned on (UC-19). They are shown over the main forecast as a separate layer.
  6. Any payout can be expanded to see what each number is made of.
  7. In closed periods "forecast → fact" is visible per payout: what the expected amount was in the forecast at the moment the previous period opened and how much arrived (UC-9).
- **Alternative / error:**
  - Empty states — see UC-2.
  - The account balance has not been updated for a long time (more than 3 days) — next to it "updated N days ago" and the action "enter balance" (UC-15) are visible.
  - No connection to the server — the feed shows the latest data with the mark "data as of <time>" (UC-26).
  - The expected payout date has passed and the payout is not confirmed — until confirmation it stays in the feed as payout 1 with the mark "delayed". The numbering k does not shift, F₁ is calculated from it. Payments and events dated after its expected date belong to the period after it (deductions of payout 1), not to the current one (UC-8).
- **Result:** the user sees the future by payouts and the place where money falls short.

### UC-8. "Can spend"
- **Actor:** user.
- **Trigger:** opening the feed; any change of balances, transactions or the plan.
- **Main flow:**
  1. "Until payout" is calculated as follows:
     - plus: current available balances of everyday accounts in the primary currency;
     - minus: the accumulated amounts in savings pots, the reserve and the emergency cushion tied to these accounts;
     - minus: undeposited contributions of this period (there are none in the initial period — General rules, "Initial period");
     - minus: unpaid and unskipped mandatory payments before the next payout. A payment mark (including a confirmed transaction with an amount different from the plan) closes the payment entirely;
     - minus: yearly events before the next payout — for each, the remainder "expected − spent" (spent — linked expenses), not below 0;
     - minus: the unspent remainder of this period's "for people and the unexpected" line (there is no line in the initial period — General rules, "Initial period");
     - minus: my debts to counterparties with an expected repayment date before the next payout, including overdue ones (Debts module).
  2. "Per day" = "until payout" ÷ the number of days to the expected date of the next payout, including today, rounded down to the cent.
  3. The following are never included in the number: expected but not received income; expected debt repayments to me; the shared balance with joint payers.
  4. Tapping the number expands the breakdown into these terms, each with an amount and a list of items.
- **Alternative / error:**
  - The result is negative — a negative number is shown in red together with the terms. The number is not zeroed.
  - Today is the expected payout date and the payout is not confirmed — 0 days are left, so "per day" is not shown. "Until payout: X" is the main number, without the mark "delayed", with the actions "confirm payout" and "no payout".
  - The expected payout date has passed and the payout is not confirmed — "per day" is not shown. Instead "payout delayed, until payout: X" is visible, where X is "until payout" by the same rules. The boundary of "until the next payout" is still the expected date of the delayed payout: payments and events dated after it belong to the period after the payout and are not subtracted from "can spend" while the payout is delayed. Such a payment can be marked paid in advance (UC-4): when the period opens, it arrives already paid. In the feed it remains payout 1 (UC-7).
  - The account balance is older than 3 days — the number carries the mark "by the balance as of <date>".
- **Result:** one number and one number per day, each can be trusted because it is visible what it consists of.

### UC-9. Confirming a payout: closing the period and allocation
- **Actor:** user.
- **Trigger:**
  - the payout arrived — an inflow transaction to the payout account from a notification or a statement, or manual entry;
  - or the expected payday arrived.
  The suggestion to confirm is shown only inside the app, in the feed. There is no system notification.
- **Main flow:**
  1. The app offers to confirm the payout: the amount from the transaction (or manual entry) and the actual date (by default — the transaction date or today). The expected usual and cautious amounts are shown alongside.
  2. **Closing the previous period.** For the first payout this step is skipped: the initial period closes without a list (General rules, "Initial period"). Otherwise a list of what remained open is shown:
     - unmarked mandatory payments;
     - events with no linked expense;
     - undeposited contributions (the "Contribution deposited" rule); money from outside does not deposit them;
     - the unspent remainder of the "for people and the unexpected" line with the mark "will go to the reserve" (UC-5).

     For payments and events the user chooses:
     - "paid / happened outside the records";
     - "skipped" — the item stays in the closed period as skipped and never returns to the new period;
     - "carry over to the new period" — for this time only, the plan does not change.

     For undeposited contributions the user chooses:
     - "skipped";
     - "carry over to the new period" — only for "as early as possible" savings pots and the emergency cushion. For a "by a date" savings pot there is no such option: the shortfall is caught up by the contribution formula when the next period opens (UC-6);
     - "the transfer happened" — leads to review or manual entry of the transfer (UC-14, UC-15). A contribution cannot be marked as deposited without a transfer.

     If the user has not chosen, the item stays in the closed period as "not marked" and is **not** carried over to the new period. The accumulated amount does not change in this case.
  3. **Opening the new period.** The allocation shows the payout amount and the plan by items in the order of priorities (UC-6): the period's mandatory payments, everyday spending per period, the period's events, the "for people and the unexpected" line, contributions to savings pots and the emergency cushion. "By a date" contributions are fixed here.
  4. The user confirms the allocation as is or changes individual items for this period only (a one-off deviation, UC-10).
  5. The period snapshot is remembered:
     - the payout amount and date;
     - the expected amounts at the moment of confirmation;
     - the forecast of this payout at the moment the previous period opened (usual and cautious); for the first payout there is none;
     - the allocation and contributions;
     - the forecast goal dates "before → after".
- **Alternative / error:**
  - **The payout is less than the allocation plan.** The missing amount is shown with an offer to cut items from the end of the priority list: what and by how much it would be reduced. Mandatory payments are never in the offer, wherever they are in the order. When the other items are not enough, what is still missing is shown on its own. The user accepts the offer or edits it manually. The cuts are one-off deviations of this period. Without confirmation nothing is cut.
  - **The payout is more than the plan.** The surplus is shown as "not allocated" and is part of "can spend". Alongside is an offer to direct it (fully or partly) to the emergency cushion or to one of the savings pots.
    - Accepting makes this surplus an additional planned contribution of this period. It becomes deposited only after a transfer (the "Contribution deposited" rule).
    - The plan of following periods does not change.
  - **There will be no payout.** The user chooses "no payout".
    - This is a payout confirmation with amount 0 and a date equal to the expected one. The previous period closes (step 2), the new one opens from the expected date.
    - The allocation shows "short" for the whole plan amount with an offer to cut (as with a payout below the plan).
    - If later in the same period an inflow not below the large-transaction threshold arrives on the payout account and it is not a merged transfer from an own account, the app asks "is this the delayed payout?". "Yes" — a correction of the payout 0 → X (without a mandatory reason), the difference X is shown in the allocation by the "below / above plan" rules. "No" — the inflow is counted as other income.
  - **Replace the inflow transaction.** For a confirmed payout the linked transaction can be changed to another inflow to the payout account (for example, if the wrong one was linked first). If the amount of the new transaction is different, this is an amount correction by the rule below.
  - **Repeated confirmation** (a double tap, a second device, the same transaction arrived both from a notification and from a statement) does not create a second payout or a second period.
  - **Confirmation cancelled midway** — the period is not opened, nothing is recorded. The feed keeps showing the previous period and "payout awaiting confirmation".
  - **Correcting the confirmed amount later** — allowed with a reason. The snapshot records "was → became", the allocation is not recalculated by itself: the user is shown the difference as a missing or unallocated amount by the rules above.
- **Result:** the previous period is closed with marks, the new one is open, only the money actually received is allocated.

### UC-10. Plan revision and one-off deviation
- **Actor:** user.
- **Trigger:** life changed (income, a payment, a goal) or a one-time departure from the plan is needed.
- **Main flow:**
  1. **Creating** a new plan item, including during initial setup, creates a version "added" with an effective date. A reason is optional.
  2. **Revision.** Changing or deleting an existing plan item creates a version: effective date, reason (a required text field), what changed "was → became".
  3. A version takes effect from its effective date. Closed periods show the plan that was in force then.
  4. The user sees the version history: date, reason, changes, and for goals — the forecast date before and after the edit.
  5. **One-off deviation** — a change of an item in the current period only: skip a payment, reduce or skip a contribution, move an event, an additional contribution from a surplus. The reason is optional. Following periods use the plan unchanged, what was skipped is not caught up by itself.
  6. For an "as early as possible" goal a skipped contribution shifts the forecast date and does not change the contribution. For a "by a date" goal it increases the contribution of following periods (by the UC-6 rule).
- **Alternative / error:**
  - No reason given on a change or deletion — saving is impossible.
  - Effective date earlier than the start of the current period — saving is forbidden with the message "closed periods are not rewritten".
  - The latest version of an item can be undone until the next period begins: the item returns to "was", and the undo also goes into the history. After the next period opens, undo is unavailable.
- **Result:** the plan changes only by an explicit action, the whole change history is visible.

### UC-11. Spending from a savings pot, withdrawal from the emergency cushion, recovery
- **Actor:** user.
- **Trigger:** a large expense or a transfer from a savings account during review (UC-14) or a manual action.
- **Main flow:**
  1. **Spending from a savings pot** — planned use. It is either an expense straight from the savings account or a transfer from it to an everyday account with the assignment "from savings pot X". The accumulated amount decreases by the amount. The mark "spent as intended, X c.u." is remembered. The savings pot can then be closed (archived) or continued.
  2. **Withdrawal from the emergency cushion** — likewise, but with a mandatory reason (text). "Was → became" and the forecast recovery date at the moment of the withdrawal are remembered.
  3. After a withdrawal the cushion has the status "recovering" if the accumulated amount is below the size. The same fixed contribution continues, the forecast shows the recovery date. When the accumulated amount reaches the size again, the status is "full".
- **Alternative / error:**
  - The amount is greater than the accumulated — the savings pot or cushion goes to 0, the rest of the amount becomes an ordinary large expense. This is visible to the user before confirmation.
  - Withdrawal cancelled — the accumulated amount and status return to "was", the cancellation is written to the history, the transaction returns to the "review" queue.
- **Result:** savings pots are spent without breaking the plan, withdrawals from the cushion are visible with reasons.

### UC-12. Auto-entry from bank notifications (Android only)
- **Actor:** user, banking app.
- **Trigger:** connecting (once); every notification of a banking app.
- **Main flow (connecting):**
  1. An explanation screen:
     - only notifications of the chosen apps are read;
     - parsing happens on the phone;
     - the original text is stored only on this phone for 90 days;
     - parsed transactions and a mark about an unrecognized notification, without its text, go to the server.
  2. Step-by-step instructions: "Allow restricted settings" for an APK installed not from a store; granting notification access; turning off battery optimization and autostart, with a hint for the phone manufacturer.
  3. The app checks that access has really been granted and shows the result.
  4. The user chooses the banking apps to read and ties a template and an account to each (UC-17). The choice is offered among all apps of the phone that have a launcher icon, without notification counts: notifications of unchosen apps are not read. When the first app is saved, Android asks for permission to show notifications: Vektor needs it for the silence warning (UC-13). A refusal does not stop the connection. The list of chosen apps is per phone and per account: each phone that catches notifications has its own apps, bindings and silence thresholds, and another account signed in on the same phone sees and changes only its own list.
- **Main flow (notification):**
  1. A notification from a chosen app is parsed by a template on the device over the whole notification text.
  2. Amount and sign recognized:
     - a transfer that matched a transfer rule (UC-6) is assigned by the rule;
     - a side of a transfer between own accounts that merged with the second side becomes a transfer between own accounts regardless of the threshold (the "Contribution deposited" rule, item 3);
     - otherwise, if the amount is below the large-transaction threshold for the account currency, the transaction is immediately recorded as everyday on the template's account;
     - otherwise the transaction goes to the "review" queue (UC-14).
  3. If the notification contains a balance, it is recorded as a balance snapshot with the source "notification" and the notification time. A transaction from the same notification is considered included in the snapshot. The balance kind (available or posted) is set by the template, by default — available. If the snapshot differs from the calculated balance, the difference is handled by the general rule "Account balance", item 7: below the threshold — everyday spending, not below — an unknown large transaction in the "review" queue.
  4. A card transaction without a posting mark is treated as a hold (UC-18).
- **Alternative / error:**
  - The template did not match or the amount was not recognized — the notification goes to the "review" queue as "unrecognized". The original text is visible only on the phone that caught it, with the action "create a template from this text". On other devices the item is visible without the text, with the mark "text on device <name>", and it can be dismissed or a transaction entered manually in its place (UC-14, step 7). The event is not lost.
  - A notification with hidden content (Android 15 hides one-time codes) or clearly not about a transaction (a confirmation code, advertising) — ignored without a record.
  - Notifications from unchosen apps are not read and not saved.
  - An app removed from the chosen apps (its source deleted) is no longer read from that moment. Transactions already recorded from it remain; its original texts stay on the phone until the 90-day deletion.
  - The app's account is archived (UC-25) — the app stays chosen but is no longer bound to an account. Its new notifications go to the "review" queue as unrecognized with the mark "not bound to an account", without a transaction. After the app is bound to another account, a re-run (UC-17, step 6) creates their transactions.
  - The same notification arrived again (same app, identifier, text and time) — a second transaction is not created. A notification with the same identifier but a different time or text is a new notification. If it repeats a hold of the same app, identifier and amount with a posting mark, the merge "hold → posting" is offered (UC-18).
  - No connection to the server — transactions accumulate on the device and are sent when the connection appears (UC-26).
- **Result:** balances update without manual entry, everyday spending does not require attention.

### UC-13. Monitoring notification-listener silence
- **Actor:** user.
- **Trigger:** notification access revoked or disabled by the system; no notifications from a chosen app for longer than the threshold.
- **Main flow:**
  1. In the feed and on the sources screen, for each banking app the time of the last caught notification is visible.
  2. Access disabled — the feed shows a banner "bank notifications are not being read" with the action "restore" (leads to UC-12, connecting step 2).
  3. No notifications from a chosen app for longer than that source's silence threshold (by default 3 days, configurable per source) — a banner "no notifications from <app> for N days: check access or enter the balance".
  4. One system notification per silence episode, if the user allowed Vektor to show notifications (UC-12); otherwise only the banner in the feed. The banner stays until the first new notification or until the user dismisses it.
- **Alternative / error:**
  - The user consciously does not use the card — can hide the warning until the next notification from this app.
  - No banking apps chosen yet — the sources screen shows "no banking apps connected" with the action "connect" (UC-12); on iOS, desktop and web — "auto-entry from notifications is available only on Android". A chosen app with no caught notification yet shows "never" as the last notification time; its silence is counted from the moment it was chosen.
  - After a new sign-in on the phone, silence is counted from the moment when this phone began to read notifications again: the time while nobody was signed in is not silence.
  - 40 or more notifications of a chosen app are on the phone — the feed and the page of the app ask to remove them: Android keeps no more than 50 of one app, and purchases over that are lost.
- **Result:** silent data loss is impossible without being noticed.

### UC-14. "Review" queue
- **Actor:** user.
- **Trigger:** there are items in the queue (large, unrecognized, duplicate candidates).
- **Main flow:**
  1. A list of items: amount, date, account, original text (on the phone that caught it) or a statement line.
  2. For each large transaction the user chooses one assignment:
     - an ordinary large expense: "for people / unexpected" (uses up the line and the reserve, goes into the UC-5 hint) or "other large";
     - a yearly event (linking, UC-5);
     - payment of a mandatory payment (UC-4);
     - a transfer between own accounts; if a transfer to a savings account — "to savings pot X / emergency cushion", if from it — "from savings pot X / from the cushion with a reason" (UC-6, UC-11). For a single credit "to savings pot X / emergency cushion" also asks "where is the money from": from an own account or from outside (the "Contribution deposited" rule, item 2);
     - spending from a savings pot or the cushion with a reason (UC-11);
     - a debt or loan (UC-20, if the module is enabled);
     - a shared expense with a chosen joint payer (UC-23, if the module is enabled);
     - a settlement with a joint payer (UC-23, if the module is enabled);
     - an exchange into or from the second currency (UC-21, if the module is enabled);
     - an inflow: payout (UC-9) or other income (UC-3).
  3. The two sides of one transfer between own accounts are merged automatically (the "Contribution deposited" rule, item 3). The two sides of an exchange are merged during review (UC-21). If only one side is visible, the user specifies the account of the second side, and for an exchange — also its amount.
  4. The amount, date and account can be corrected. A reviewed item leaves the queue.
  5. **Changing the assignment** later, from the transaction history: first the effect of the old assignment is removed (as in deletion per the UC-25 table, step 5), then the effect of the new one is applied. The transaction history remembers "assignment was → became". Snapshots of closed periods do not change.
  6. The action "mark as everyday" removes the item without an assignment.
  7. For an unrecognized item there is the action "dismiss": the item leaves the queue, no transaction is created. Alongside — "enter manually instead": manual entry opens (UC-15), after saving the item leaves the queue. Both actions are available on any device, including where there is no original text.
- **Alternative / error:**
  - The queue is empty — "nothing to review".
  - An item sits in the queue — it is already counted in the balance (the general rule "Account balance"), but does not go into the UC-4 and UC-5 hints as labelled until reviewed.
  - A repeated action on the same item (a double tap, two devices) is applied once.
  - No connection to the server — review is unavailable, "server connection needed" is shown (UC-26).
- **Result:** the large and the special are labelled, the everyday is not.

### UC-15. Manual quick entry (all platforms)
- **Actor:** user.
- **Trigger:** an expense, inflow or transfer did not come in automatically (iOS, desktop, web, cash); the balance needs correcting.
- **Main flow:**
  1. **Transaction:** amount, sign, account (by default the last one), date and time (by default now), assignment (as in UC-14, by default everyday). No more than 3 taps from the feed to saving with default values.
  2. **Balance:** the user enters the account's current balance and its kind (by default available). It becomes a snapshot with the source "manual" and the entry time.
  3. The difference between the entered balance and the current calculated one (the general rule "Account balance", item 7) is unaccounted transactions:
     - a negative difference below the threshold — everyday spending of the period;
     - a negative difference not below the threshold — an offer to review it as a large expense;
     - a positive difference below the threshold — reduces everyday spending of the period (as an unlabelled small inflow);
     - a positive difference not below the threshold — an offer to review it as an inflow.
- **Alternative / error:**
  - Amount 0 or empty — saving is impossible.
  - A double tap on "save" or a repeated send after a lost server response records the transaction once.
  - A date in the future — saving is forbidden with a message (the plan exists for the future).
  - A date in a closed period — allowed with the warning "period closed, only its fact will change, the plan does not change". The allocation snapshot of the closed period does not change, and the actual everyday spending of this period is recalculated.
  - Without a connection entry works and is sent later (UC-26). Assignments that require a connection (savings pot, cushion, debt, shared expense, exchange, payout) are unavailable without a connection. The transaction is saved as everyday or as large for review later.
- **Result:** any data can be entered without automation.

### UC-16. Statement import (all platforms)
- **Actor:** user, bank (file).
- **Trigger:** the user uploads a statement file.
- **Main flow:**
  1. Chooses a file: CSV, PDF, PDF with attachments (possibly with a password), a signed `.p7s` container with a PDF inside.
  2. The container is unpacked on the device. If a password is needed, it is requested for every import and is not stored anywhere.
  3. The app selects a template by file features (headers, file name). If none matched — it offers to choose manually or create a new one (UC-17).
  4. Preview: recognized lines, the statement period, the sum of the new lines only (what is already known, a possible duplicate or a hold is not in it), found duplicates and holds (UC-18), lines that could not be parsed.
  5. The user confirms. New transactions are recorded, large ones go to the "review" queue, transfers that matched rules are assigned. If the statement has a balance, it is recorded as a posted snapshot at the end of the day for which the statement states it (the general rule "Account balance", item 2). If this snapshot became the freshest and differs from the calculated balance, the difference is handled by item 7 of the same rule: below the threshold — everyday spending, not below — an unknown large transaction in the "review" queue.
  6. The file itself is not sent to the server. Only the recognized transactions, the balance snapshot and import details (file name, period, time, number of lines) go to the server.
- **Alternative / error:**
  - Wrong password — "wrong password", can retry, nothing is recorded.
  - The file is not recognized or is corrupted — "could not read the file: <reason>", nothing is recorded.
  - The file is larger than 20 MB (20,000,000 bytes) or has more than 10,000 lines — "file too large: at most 20 MB and 10,000 lines, export a shorter period", nothing is recorded. A file of exactly 20,000,000 bytes or 10,000 lines is accepted. For CSV the lines are counted before parsing; for PDF the parsed lines are counted, so a PDF is rejected after parsing.
  - Some lines were not parsed — they are shown separately with line numbers. The user can import the rest (unparsed ones are not recorded) or fix the template and repeat the preview.
  - The statement overlaps with an already imported one — already known transactions are not duplicated (UC-18).
  - Re-uploading the same file — the message "this file was already imported on <date>", no new transactions appear.
  - The `.p7s` signature is invalid (it does not match the content or the signer certificate contained in the file; the certificate chain is not checked) — the warning "signature invalid" is shown. The file goes on to the preview only after an explicit "Read it anyway"; it is imported, as always, from the preview.
  - No connection to the server — import is unavailable, "server connection needed" is shown.
- **Result:** transactions and balances from the statement are in the data, without double counting.

### UC-17. Parsing templates
- **Actor:** user.
- **Trigger:** a new bank or format; a template stopped matching.
- **Main flow:**
  1. A template is of two kinds:
     - for notifications: the source app, where to look for the amount, sign, balance and its kind, merchant, hold flag, code flag;
     - for statements: file type, recognition features, encoding, separator, decimal sign, date format, columns or PDF regions → fields, sign, balance.
  2. A template is edited with forms in the app, without hand-editing text. For advanced users the template text itself (JSON) is also available.
  3. Preview: on a sample one immediately sees what is recognized. A sample is pasted text or an uploaded file. For notification templates a sample can also be taken from notifications saved on this phone over the last 90 days.
  4. An account's templates are stored on the server and are the same on all of the user's devices. They are not visible to other accounts.
  5. Export to a file: without personal data (accounts, amounts, names, card numbers, sample text) and without the app's internal identifiers. Import from a file: on import the user ties the template to their own account.
  6. Re-run: on the phone that caught the notifications, the notifications saved there (not older than 90 days) can be re-run through the corrected template. New transactions from the re-run go through the duplicate check (UC-18). Already recorded transactions do not change. An "unrecognized" item whose notification now produces a transaction leaves the "review" queue. A dismissed item is not revived by a re-run; for an item replaced by a manual entry, the new transaction goes through the duplicate check against that entry.
- **Alternative / error:**
  - A template with an error (a required field not set) — saving is impossible, the error is visible in the field.
  - The imported template file is corrupted or from an incompatible version — "template not read", nothing changes.
  - A template deleted — already recorded transactions remain; new notifications from this app go to "unrecognized".
  - Re-run on a device without saved notifications — "there are no saved notifications on this device".
- **Result:** a new bank is connected without changing code.

### UC-18. Duplicates and holds
- **Actor:** user.
- **Trigger:** one transaction arrived from several sources (notification, statement, manual entry) or a hold became a posting.
- **Main flow:**
  1. If a statement has a transaction identifier and it matches with the same amount — it is the same transaction, merged without questions. With the same identifier and another amount of the same sign the line waits in the "review" queue as a possible duplicate: the bank may have corrected it. Merged, the amount that the bank sent last counts; different, both count. A statement without identifiers identifies a line by account, date, amount, description (letter case and repeated spaces ignored) and its position among identical lines of that day in the same file (first, second, …): such a line from an overlapping or repeated statement is the same transaction and is not recorded again. Two identical purchases on one day are therefore two lines.
  2. Otherwise a duplicate candidate is a pair of transactions from different sources (notification / statement / manual entry) on the same account with the same amount and a date within ± 3 days. Two transactions from one source are not a candidate: a repeat of the same notification is cut off by its app, identifier, text and time (UC-12, AC-34). Exception: a statement line from another import with the same account, date and amount as an already recorded statement line but a different description (a re-issued statement) is a candidate. Exception: an already reviewed unknown transaction from a snapshot discrepancy and a late-arriving transaction included in the same snapshot are offered for merging regardless of the source (the general rule "Account balance", item 7). The candidate goes to the "review" queue as "looks like the same" with the options "merge" and "these are different". Until decided, only the first one is counted in the balance (the general rule "Account balance").
  3. A hold (a transaction from a notification without a posting) is visible separately from the balance. When a statement line similar to it arrives (same account, amount within 10% of the posting amount, date within ± 3 days), or a notification of the same app with the same identifier and amount with a posting mark, a merge "hold → posting" is offered, and the final amount is taken from the posting.
  4. What was merged can be unmerged. The assignment chosen during review stays with the merged transaction. After unmerging, each transaction has the assignment it had before the merge; where that cannot be restored, it waits in the "review" queue.
  5. Two identical transactions on one day (two identical purchases) are no longer offered for merging after "these are different".
  6. **Order of rules.** An arriving transaction that fits several rules is checked in this order: the same transaction (step 1, notification repeat) → "hold → posting" and duplicate candidate → transfer between own accounts and transfer rules (UC-6) → large-transaction threshold. A duplicate candidate is not assigned by a rule and not queued as large until the user decides; after "these are different" it goes through the remaining rules. A late-arriving transaction (the general rule "Account balance", item 7) also reduces the unknown transaction of a discrepancy, whichever rule recorded it.
- **Alternative / error:**
  - The amount in the notification is in the purchase currency, and in the statement — in the account currency: not merged automatically, but offered as a candidate if the account is the same, the dates are within ± 3 days, and the amounts differ by no more than 10% of the posting amount (the statement line).
  - A hold hangs for more than 14 days without a posting — it is marked "not posted for a long time" with the actions "cancelled by the bank" (the hold stops reducing the available balance) and "keep".
- **Result:** one real transaction is counted once.

### UC-19. What-if scenarios (module)
- **Actor:** user.
- **Trigger:** the question "what happens if …".
- **Main flow:**
  1. Creates a scenario: a name and changes relative to the plan from dates. Examples: a different rate or hours, income 0 from a date, an additional expense, a different contribution.
  2. Turns the scenario on in the feed — a layer is shown over the main forecast: Fₖ by payouts and the forecast goal dates under the scenario next to the main ones.
  3. A scenario changes nothing in the plan. Several can be kept, turned on and off.
  4. "Apply scenario" turns its changes into a plan version (UC-10) with a reason. The scenario is then turned off and stays in the list.
- **Alternative / error:**
  - A change is dated before the start of the current period — "apply" is refused with the message "closed periods are not rewritten" (UC-10); neither the plan nor the scenario changes.
  - A scenario contradicts the plan (for example, a change to an already deleted payment) — such a change is marked "not applicable", ignored in the layer and does not enter the plan on "apply".
  - No scenarios — an empty state with an example.
- **Result:** the future under a different income is visible without changing the plan and without calculations outside the app.

### UC-20. Debts and loans with people outside the app (module)
- **Actor:** user (the counterparty is only a record).
- **Trigger:** the user lent or borrowed money, received or made a repayment.
- **Main flow:**
  1. Creates a counterparty (a name or nickname, set by the user).
  2. Records "lent", "borrowed" and repayments: amount, date, an optional expected repayment date. A record can be made from the "review" queue (UC-14) or manually.
  3. For a counterparty the balance "owed to me / I owe" and the history are visible.
  4. My debt with an expected repayment date before the next payout is subtracted from "can spend" (UC-8) and shown in the forecast on the corresponding payout. An expected repayment to me is shown only in the forecast (UC-7) as an inflow and is not part of "can spend".
- **Alternative / error:**
  - No counterparties yet — "no debts yet" with the action "add a counterparty".
  - The balance became 0 — the debt is closed, the history remains.
  - A repayment larger than the debt — before confirmation it is shown that the difference will become a debt in the opposite direction. After confirmation the balance changes sign.
  - The expected date has passed:
    - the mark "overdue";
    - the repayment to me is not counted in the forecast until the user sets a new date;
    - my overdue debt continues to be subtracted from "can spend".
- **Result:** loans with people are not mixed with spending and income and are visible in one place.

### UC-21. Second currency and exchange (module)
- **Actor:** user.
- **Trigger:** there is money in the second currency; an exchange.
- **Main flow:**
  1. Creates accounts in the second currency, with balances, transactions, notifications and import — like regular accounts. The large-transaction threshold in the second currency applies to them (UC-2).
  2. These accounts are not part of the feed, forecast or "can spend" of the primary currency and are not converted by rate. They are shown in a separate block.
  3. An exchange is one event of two sides: X (the real amount) is debited from account A, Y (the real amount) is credited to account B. The rate Y/X is remembered at the moment of the exchange as the exact pair of amounts X and Y and does not change afterwards; it is rounded only on display, where it is always how much of the smaller currency one unit of the larger one is (never below 1), in both directions.
     - An exchange is created manually or during review (UC-14): the debit and the credit are merged into one event.
     - If only one side is visible, the user enters the second amount and account.
  4. For the primary currency:
     - an exchange into the second currency is money leaving, visible as a separate line "exchange into the second currency" in the period;
     - an exchange back is an inflow as a separate line "exchange from the second currency";
     - neither counts as everyday or large spending and neither goes into the hints.
- **Alternative / error:**
  - Only one amount entered — saving is impossible: both real amounts are needed.
  - The module is turned off while second-currency accounts exist — see UC-24.
- **Result:** the second currency is accounted for but does not distort the plan in the primary currency.

### UC-22. Shared expenses: linking two accounts (module)
- **Actor:** user, joint payer.
- **Trigger:** the user wants to keep shared expenses with another user of the same server.
- **Main flow:**
  1. The user sends an invitation by the joint payer's login on the same server and chooses the currency of the ledger among their own: the primary one (chosen beforehand) or the second one, when its module is on. With only one currency there is nothing to choose, the form only names it.
     - The server checks that the joint payer has this currency too, as the primary or the second one. The primary currencies of the two do not have to be the same.
  2. The joint payer sees the invitation, also with the module "Shared expenses" off, and accepts or declines it; with the module off they can answer only after turning it on. The currency of the ledger is named before the answer. When it is their second one, the app says before the answer what this means (UC-23, step 7).
  3. At the acceptance the currency is checked again for both. After it the pair gets its own shared expense ledger and a shared balance in this currency. Each other's remaining data is not shown, neither their other currencies nor whether the currency of the ledger is their primary or second one.
     - One pair has one ledger in one currency. It does not change after the acceptance; for another currency the link is broken and a new one is made, with a new ledger.
     - Links that existed before this rule keep their currency. An invitation that was waiting then is in the primary currency of the one who sent it.
  4. A user can have several links with different joint payers. Each pair has a separate ledger and balance. A member of one pair does not see the partner's ledgers of other pairs.
- **Alternative / error:**
  - No links yet — "no joint payers yet" with the action "invite". A received invitation is shown above it.
  - Login not found — "user not found".
  - An invitation to oneself or to someone with whom there is already a link — rejected with a message, the invitation is not created.
  - The joint payer does not have the currency of the ledger — the invitation is rejected with the message "this person does not have <currency> in the app: choose another currency, or ask them to add it", and no invitation is created. When the one who invites has only one currency, the message is "this person does not have <currency> in the app: ask them to add it". It names no currency of the other one.
     - Accepted risk: by inviting in one currency after another the sender can find out which currencies the other one has. The number of tries is not limited: a server has 1–10 users, and the administrator creates them (UC-27).
  - The currency is the joint payer's second one and their module "Second currency" is off — the invitation is created. To accept it they have to turn that module on too (UC-24), the app says so; they can decline without it.
  - The one who sent the invitation has turned "Second currency" off since, and the ledger is in their second one — the other one can still accept. The ledger is hidden from the sender until the module is on again (UC-24).
  - At the acceptance one of the two does not have the currency any more — nothing is accepted. The one who answers is told whether it is missing with them (then it can be added as the second one) or that the other one cannot keep the ledger in it any more, and that the invitation can be declined.
  - The user wants another second currency while an active link has its ledger in the present one — it is not possible, the settings say why. After the link is broken it is (UC-2).
  - The other one has already sent an invitation to the user — the user is told to answer it, nothing is accepted by itself.
  - The invitation declined — the sender sees "declined" and can invite again. "Invite again" keeps the currency of the declined invitation; another one is chosen in the form of a new invitation.
  - The joint payer has the module off — the invitation waits. They see who invites them and that the module has to be on to answer (UC-24); the answer itself is given after turning it on. The form of the invitation says so.
  - An invitation that was sent cannot be taken back, but its currency can be changed while it waits: the user invites the same person again in another currency. There is still one invitation, now in the new currency. In the same currency nothing changes.
  - The joint payer answers an invitation whose currency has changed since they saw it — the answer, "accept" or "decline", is not taken, and the app says that the invitation has changed and has to be looked at again. The same when the link is active already, in another currency than the one that was answered.
  - Another device of the invited one was first: the same answer to the same currency changes nothing, another one says that the invitation does not wait any more.
  - Breaking the link by either side — new shared expenses in this pair are impossible, the history and final balance stay visible to both, read-only, in the currency of the ledger. This stays so for a user who has another second currency by now. The two can be linked again, with a new ledger.
- **Result:** two accounts are linked only by the shared ledger of this pair.

### UC-23. Shared expenses: recording and settlement (module)
- **Actor:** user, joint payer.
- **Trigger:** one of the pair paid for a shared purchase; settlement.
- **Main flow:**
  1. The payer records a shared expense (from "review" or manually), choosing the pair: amount, date, who paid, "what for" (optional, visible to both), shares (by default equal, can be in percent or amounts). Equal and percent shares are calculated for the one who did not pay, rounded to the cent half to even; the payer's share is the rest, so a remaining cent goes to the payer.
  2. How the expense is counted:
     - for the payer it is a real outflow of money — the whole amount: when it has an own transaction, it reduces their balance and "can spend" (for a ledger in the second currency only the balance, step 7);
     - each of the pair's spending is counted as only their share, it is part of their actual everyday spending of the period (UC-4). Exceptions: a ledger in the second currency and a payment from an account in another currency (step 7);
     - the other's share is not an expense or income of the payer, but a claim in the pair's shared balance: the other owes it to the payer;
     - one expense is counted once.
     - My share of what the joint payer paid lowers no balance of mine, so it does not change "can spend"; it does when we settle.
  3. The record is shared immediately: visible to both after synchronization, confirmation by the second is not required.
  4. The pair's shared balance shows who owes whom how much. It is not part of "can spend" and the forecast.
  5. Settlement: a transfer between them is recorded as "settlement" and reduces the balance. For each, the transfer in their records is neither an expense nor income, but a settlement. When the other one has recorded it first, I say of my own transaction that it is this settlement, instead of recording it again; the same for a shared expense of mine that the other one has recorded. The amounts may differ, for example by a fee: the record stays as it is. The same goes for a record that I have made without a transaction, when the bank tells of the money later. Only records that have no other transaction of mine and go in the same direction are offered. A record follows my transaction only when I have made it of that transaction: one that was linked later stays as it is when the transaction is edited or deleted.
  6. The pair's default shares (equal or in percent) are set on the ledger's page by either of the two. Shares remembered at the moment of the expense do not change later when the default shares change.
  7. **Currency.** All amounts of a ledger are in its currency: expenses, shares, settlements and the balance. Nothing is converted by rate.
     - A record can be linked only to an own transaction on an account in the currency of the ledger. What was paid from an account in another currency, or came to one, is recorded in the ledger without a transaction, with the amount in the currency of the ledger that the user enters; the own transaction stays what it was.
     - For this the form has the choice "From an account in another currency" beside "No account", for an expense that the user paid and for a settlement, while the user has two currencies. Only the user sees this choice: for the joint payer the record looks and counts like any other. It can be made and taken back in the edit of a record without an own transaction, also of one that the joint payer has recorded. While it is there, the record is not offered for an own transaction (step 5).
     - In a ledger in the user's primary currency a record with this choice does not change the user's everyday spending at all, neither by the own share nor by the joint payer's, and a settlement is not spending either: no money left or came to an account in the primary currency. The shared balance counts it as usual. Example: the user pays 100 this way, shares 50/50 — the user's everyday spending does not change, the joint payer owes 50; a settlement of 50 with the same choice closes the debt, and the everyday spending does not change again.
     - "No account" stays as it was: for cash and the like. The everyday spending becomes smaller by the joint payer's share, and a settlement counts with its whole amount.
     - For the one whose primary currency it is, everything else is counted as in step 2.
     - For the one whose second currency it is, the ledger changes only the balances of their accounts in this currency. Neither the own share nor the joint payer's is part of the everyday spending, the forecast or "can spend". The app says so before the invitation is sent or accepted, and in the ledger.
- **Alternative / error:**
  - A pair with no records yet — "no shared expenses yet", balance 0.
  - The sum of shares does not equal the expense amount — saving is impossible.
  - Editing or deleting a record — allowed to either of the pair. Every edit is saved in the record's history: who, when, "was → became". Both see the history. A deleted record stays in the ledger marked "deleted" and is not counted.
  - Editing or deleting a record from the ledger does not change the amount of the transaction linked to it. After deletion the transaction stays and loses its assignment: one at or above the large-transaction threshold returns to the "review" queue, a smaller one is everyday spending. For a transaction on an account in the second currency the threshold is the one of this currency (UC-2), and "everyday" is only its name there: it is in no everyday spending of a period (UC-21). The same holds for a debt record deleted from the counterparty's page (UC-20).
  - The other one deletes the record, or corrects who paid, of my transaction: nobody but me changes my transactions, so mine loses its assignment by the same rule when my app synchronizes next.
  - The joint payer records, edits or deletes something with a day in my closed period — the period, its snapshot, the reserve, "can spend" and the current period stay as they are. Only the hint of UC-4 follows, it is computed when it is shown.
  - Both edit a record at once — the last value of each field counts, both edits are in the history. An edit of a record that the other one has just deleted is refused.
  - My transaction turns out to be a duplicate (UC-18) — the record goes over to the transaction that came first. When that one is for something else already, the record stays in the ledger without a transaction. When both are shared with the same joint payer, the later record is deleted from the ledger. When the two are taken apart, the record goes back to its transaction; one that was deleted stays so, and its transaction waits in the "review" queue.
  - The shares are in amounts and the amount of my transaction changes — the change is mine alone, the joint payer's part stays; an amount below that part is refused.
  - The link is broken — the ledger is read-only for both. My transaction can still be edited and deleted, its record stays as it was; what it was for cannot be changed.
  - One record from two devices at the same time — one is saved.
- **Result:** a shared balance without double counting.

### UC-24. Modules
- **Actor:** user.
- **Trigger:** settings.
- **Main flow:** the user turns the modules "Debts", "Second currency", "Shared expenses", "What-if scenarios" on and off for themselves. This does not affect other users.
- **Alternative / error:**
  - Turning off a module that has data — the data is not deleted but hidden from this user's interface and calculations. Turning it on returns everything as it was.
  - Turning off "Debts" when transactions were a debt or a repayment — they stay in the history as they were said: they are neither spending nor income and do not wait in the review. They can be corrected and deleted, with their debt; what they were for can be changed after the module is on again.
  - Turning off "Shared expenses" when links exist — the links are kept, joint payers continue to see the shared ledgers and can add records. The user will see them when turning it on. Until then an own transaction that is a shared expense is still counted with the own share alone, and the shares of what the joint payer paid are not counted. It can be corrected and deleted, with its record; what it was for can be changed after the module is on again.
  - An invitation comes while "Shared expenses" is off — it is not hidden: "More" has a counter and says to turn the module on, and the settings say beside the switch who invites and that the module has to be turned on to answer. When it is on, the settings have "Answer", which opens the joint payers.
  - Turning off "Second currency" — second-currency accounts are hidden, their notifications continue to be recorded.
  - Turning off "Second currency" when a shared ledger is in the present second currency — the ledger is hidden too, active or read-only: the joint payers' screen shows the link without amounts and says that the module has to be turned on to see it. An active link can be broken there without turning the module on. Until then the link stays, the joint payer notices nothing and can add records, which the user sees after turning the module on. A read-only ledger in a currency that the user does not have any more does not depend on this module and stays visible. No number in the primary currency changes, because the ledger was in none. The own transactions of the ledger keep their purpose.
- **Result:** the interface contains only what this user needs.

### UC-25. Archive, deletion, editing transactions, data export
- **Actor:** user.
- **Trigger:**
  - an account is closed, a goal is no longer needed, a counterparty is settled;
  - a transaction was recorded wrongly;
  - the user leaves the server or wants a copy of their data.
- **Main flow:**
  1. **Accounts.**
     - An account with transactions cannot be deleted, only archived. It disappears from the feed and calculations, the history remains.
     - An account without transactions is deleted.
     - An account to which savings pots, the reserve or the emergency cushion are tied can be neither archived nor deleted until they are re-tied to another account. The same holds while it is the payout schedule's receiving account, the account of a mandatory payment or an account of a transfer rule: the message lists what must be changed first.
     - Archiving an account with a nonzero balance asks for confirmation: "the balance N will no longer be counted". Without confirmation nothing changes.
     - After archiving: notification apps bound to the account stay chosen but unbound (UC-12); its waiting "review" items stay in the queue and can be reviewed; its open holds stay as they are.
     - What was posted and named before the archiving stays in the calculations as it was: the money is spent, and so are the everyday spending, the line and the reserve of the period. What waited in the review and the holds of the account change nothing while it is in the archive, also after the user has answered, or the bank has posted or cancelled a hold; they count again when the account is restored, as if it had never been archived. There is one exception: when the reserve is too small for all expenses for people of the closed periods, it is shared out in another order, because an expense takes what is there at its moment and the archive gives a part back only when the account is restored. So the reserve can be larger or smaller than without the archive, but together with what it has covered it is the same. So archiving changes "can spend" only by the balance of the account and by its holds, and the screen shows this before the user confirms.
     - A transaction of an archived account cannot pay a mandatory payment: the payment would stay unpaid until the account is restored. For the same reason a payment that it has paid before stays paid until then: it cannot be marked in another way, and the transaction cannot be for something else, the app offers to restore the account first. The transaction itself can be corrected and deleted, that counts at once.
  2. **A savings pot with money on archiving or deletion.**
     - The user chooses where the money goes: to another savings pot, to the cushion or "release": it stays on its savings account and is not set aside for anything any more. "Can spend" does not change, because savings accounts are not part of it.
     - The transfer is remembered as a "transfer of accumulated amount" event: from where, to where, amount, date.
     - The contingency reserve, the emergency cushion and the "for people and the unexpected" line cannot be deleted.
  3. A mandatory payment, a yearly event, a savings pot are deleted as a plan version (UC-10). Past periods show them as they were.
  4. A counterparty with a nonzero balance — archive only.
  5. **Editing the amount or deleting a transaction** changes what depends on it by the difference (on deletion — by the whole amount). Every change is remembered as "was → became". Snapshots of closed periods do not change.
     - The account balance changes only if the transaction is not included in the freshest balance snapshot (the general rule "Account balance", item 4). If it is included, the balance stays: the snapshot is the truth, and its discrepancy is not recalculated. The other consequences in the table still apply. The removed amount becomes unlabelled, so for an expense from an everyday account it counts as everyday spending (UC-4).

     | Transaction assignment | What happens |
     |---|---|
     | Payout | Deletion is forbidden while the transaction is linked to a confirmed payout: first the payout must be corrected or the inflow transaction replaced (UC-9). Editing the amount = correcting the payout per UC-9 |
     | Other income | Only the transaction itself: the balance and "can spend" change |
     | Transfer between own accounts without savings | The transfer is edited or deleted as a whole, with both sides. The balances of both accounts change |
     | Transfer to a savings pot or the cushion | The accumulated amount changes by the difference |
     | Spending from a savings pot / transfer from a savings pot | The accumulated amount changes by the difference in the opposite direction |
     | Withdrawal from the cushion | The accumulated amount and status are recalculated, the reason is kept. Deletion = cancelling the withdrawal (UC-11) |
     | Yearly event | "Expected → spent" is recalculated |
     | Payment of a mandatory payment | On deletion the payment is unpaid again |
     | "For people / unexpected", current period | The consumption of the line and the reserve of this period is recalculated: first the line, then the reserve (UC-5) |
     | "For people / unexpected", closed period | The period snapshot does not change. The reserve changes now by the difference in the covered part: when the expense is reduced or deleted it grows by the part that was covered by the line or the reserve; when increased it decreases by the addition, but not below 0. The change is remembered in the reserve history as "was → became" |
     | Debt or repayment | The counterparty's balance is recalculated |
     | Shared expense | The record in the pair's ledger is changed or deleted, the joint payer sees this in the record's history (UC-23). A record that the joint payer has made, or one of a broken link, stays as it is |
     | Settlement | The settlement in the pair's ledger is changed or deleted, the shared balance is recalculated, the joint payer sees the change in the history; the same exceptions as of a shared expense |
     | Hold (not posted) | Deletion = "cancelled by the bank" (UC-18): the hold stops reducing the available balance. If the hold is already assigned, its assignment is removed by this table |
     | Exchange | Deleting or editing either side requires confirming both amounts again. The rate is recalculated and remembered as "was → became" |

     If a transaction was merged, unmerging is offered on deletion.
  6. **Data export.** The user exports all their data to one JSON file that can be read without the app: accounts, balances, transactions, the plan and its versions, periods, savings, debts, exchanges, their own shared ledgers, templates. The file states its format version (`formatVersion`, now 1) and has one named list per kind of data: `settings`, `accounts`, `balanceSnapshots`, `transactions`, `transactionHistory`, `transfers`, `reviewItems`, `imports`, `templates`, `notificationSources`, `transferRules`, `planItems`, `planVersions`, `periods`, `payouts`, `itemMarks`, `deviations`, `reserveEntries`, `savingsEvents`, `counterparties`, `debtRecords`, `exchanges`, `pairs`, `sharedExpenses`, `settlements`, `sharedHistory`, `scenarios`. Original notification texts are not part of the export: they are only on the phone.
  7. **Account deletion.**
     - The user deletes their account by entering the password again and confirming. Export is offered before deletion.
     - All the account's data is deleted from the server, including its sign-in log entries; all its sessions are terminated.
     - Server backups keep a copy for up to 15 days. This is stated before confirmation.
     - Shared ledgers remain with the joint payers, read-only, the author of the records is shown as "deleted account". The links count as broken, so they do not fix the joint payer's second currency (UC-2).
     - Invitations that the user has sent or received disappear, also for the other one.
- **Alternative / error:**
  - Deletion by mistake — an archived account, savings pot or counterparty can be restored, deleting a transaction is confirmed. Money moved out of a savings pot when it was archived does not return with it.
  - Account deletion is irreversible, this is stated before confirmation.
  - Wrong password on account deletion — deletion is not performed.
- **Result:** no "dangling" entities, the history does not break, the user can take their data and leave.

### UC-26. Several devices and working offline
- **Actor:** user.
- **Trigger:** the user works from several devices; the server is unavailable.
- **Main flow:**
  1. The account's data is stored on the server, except the original notification texts: they are only on the phone that caught them. A change on one device is visible on another no later than 1 minute later, when both are online.
  2. Without a connection the client shows the latest data with the mark "data as of <time>". These work: viewing, auto-entry from notifications and manual entry of transactions and balances (UC-15). They are saved on the device and sent when the connection appears.
  3. Everything else is unavailable without a connection: the plan and its versions, payout confirmation, queue review, import, templates, modules, shared expenses, debts. Such an action shows "server connection needed".
  4. After the connection is restored everything accumulated is sent once, without duplicates.
- **Alternative / error:**
  - The same thing changed on two devices — the latest change is kept. For plan versions and payout confirmation the rule "one event — once" applies (UC-9, UC-10).
  - A device was offline for a long time (more than 30 days) — after connecting, it is shown how many records were sent.
  - The server rejects a record made offline (for example, its account was deleted on another device meanwhile) — the record is shown on that device as "not sent: <reason>" with the action "discard". Other records are sent as usual.
- **Result:** data is the same on all devices, notifications are not lost on a poor connection.

### UC-27. Starting and administering the server (console)
- **Actor:** server administrator.
- **Trigger:** first server start; a new user; a forgotten password.
- **Main flow:**
  1. **First start.** The administrator deploys the server for themselves and starts it. The server starts with no accounts. In the app one can neither sign up nor create an administrator.
  2. **Creating an account** — a console command on the server with a login: 1–200 characters without spaces, upper and lower case differ. The command generates a temporary password and prints it once; the password is not passed as a command argument. The password must be changed at first sign-in (UC-1).
  3. **Password reset** — a console command: a new temporary password is generated and printed once. All of the user's sessions are terminated, and a suspension of sign-in for this login ends (UC-1).
  4. **List of accounts** — a console command: logins and the last sign-in date, without financial data.
  5. The app has no administrator screens or rights. Users' financial data is not shown through console commands.
- **Alternative / error:**
  - Login taken — the command ends with the error "login already exists", nothing is created.
  - Login empty, longer than 200 characters or with spaces — an error, nothing is created.
  - Password reset for a non-existent login — the error "user not found".
  - Signing in to the app on a server with no accounts — the usual "wrong login or password".
- **Result:** the server has several independent accounts, managed only from the console.

## 4. Data

Business entities in the user's terms. Everything belongs to one account unless stated otherwise. Orders of magnitude are per user.

| Entity | Fields (business) | Relations | Source | How many | Sensitivity |
|---|---|---|---|---|---|
| Account | login, password (temporary or permanent), language (English / Russian / Ukrainian), primary currency, second currency (once it is chosen; kept while its module is off), time zone, large-transaction threshold (one for each currency), enabled modules, last sign-in date | — | administrator console, UC-2 | 1–10 per server | login and password — secret |
| Device session | device (a stable identifier created when the app is installed; the device name is only for display — names can repeat and change), time of last request | account | UC-1 | 1–5 | — |
| Settings of the device | mode (as in the system / light / dark), palette, "Icon follows the theme" (Android and web). **Stored only on the device**, stay after a sign-out | — | settings (section 6, "Theme") | 1 per device | — |
| Account (bank) | name, type (everyday / savings), currency (primary / second), status (active / archived) | account | UC-2 | 2–10 | financial |
| Balance snapshot | value, kind (available / posted), source (notification / statement / manual), moment | account, transaction (if it arrived in the same notification) | UC-12, UC-15, UC-16 | tens per month | financial |
| Transaction | amount, sign, date (and time, if known), account, kind (everyday / large), assignment (UC-14), status (hold / posted / cancelled), source, links to merged sources, original statement line, edit history "was → became" | account; when assigned — savings pot, emergency cushion, reserve, event, payment, counterparty, shared expense, exchange, payout | UC-12, UC-15, UC-16 | 50–300 per month | financial; merchants |
| Notification source | banking app, template, account (empty after the account is archived), time of last notification, silence threshold (default 3 days), whether the warning is hidden | template, account, device (by its stable identifier) | UC-12, UC-13 | 1–5 | — |
| Original notification | source app, full text, time, parsing result. **Stored only on the phone that caught it, 90 days** | transaction (if created) | UC-12 | 50–300 per month | may contain part of a card number, names |
| "Review" queue item | kind (large transaction / unrecognized notification / duplicate candidate), source app (for notifications), time, name of the catching device (for unrecognized), status (waiting / reviewed / dismissed). Contains no original text | transaction (for a large one, including an unknown one from a snapshot discrepancy), a pair of transactions (for a duplicate candidate), the original notification on the catching phone (for unrecognized) | UC-12, UC-14, UC-15, UC-16, UC-18 | units–tens per month | financial |
| Dismissed duplicate pair | two transactions the user called different, time of decision | transactions | UC-18 | units per month | — |
| Statement import | file name, "same file" flag, period, time, number of lines, template | transactions | UC-16 | 1–4 per month | the file itself and the password do not reach the server |
| Parsing template | kind (notification / statement), recognition rules, version; account binding — separate | account (binding) | UC-17 | 1–20 | the exportable part — without personal data and internal identifiers |
| Transfer rule | destination account, source account (optional), amount, savings pot or emergency cushion | accounts, savings pot / cushion | UC-6 | 1–10 | — |
| Payout schedule | day of month, receiving account | account | UC-3 | 1 | — |
| Expected income | usual and cautious (amount or rate × hours), effective from a date | plan version | UC-3 | units per year | financial |
| Payout | expected date, expected amounts at the moment of confirmation, forecast at the moment the previous period opened, actual amount (can be 0 — "no payout") and date, inflow transaction (replaceable), history of corrections and replacements | period | UC-9 | 12 per year | financial |
| Period | from a payout to the next payout (initial — from the completion of setup to the first payout), kind (initial / regular), status (open / closed), allocation snapshot, closing marks per item, actual everyday spending | payout | UC-2, UC-9 | 12 per year | financial |
| Mandatory payment | name, amount, frequency, day, account, from / to; in a period: paid / skipped / carried over / not marked | plan version, transaction | UC-4 | 5–20 | — |
| Everyday spending per period | amount; hint (average over 6 closed periods) at the moment of display | plan version | UC-4 | 1 | — |
| Yearly event | name, date or month, amount, repeat; fact: linked expenses, "expected → spent" | plan version, transactions | UC-5 | 5–20 per year | — |
| "For people and the unexpected" line | amount per period; spent in the period; hint at the moment of display | plan version, reserve | UC-5 | 1 | — |
| Contingency reserve | everyday account, accumulated; replenishments (line remainders at period closing), expenses (covered spending), corrections "was → became" after editing transactions of closed periods | account, periods, transactions | UC-5, UC-9, UC-25 | 1 | financial |
| Savings pot (goal) | name, savings account, kind (by a date / as early as possible), target amount, date, contribution, accumulated, status; in a period: planned contribution, deposited (assigned transfers), closing mark | plan version, transactions | UC-6 | 1–10 | financial |
| Emergency cushion | savings account, size (status threshold), contribution, accumulated, status (building / full / recovering) | withdrawals, transactions | UC-6 | 1 | financial |
| Order of priorities | an ordered list of plan items | plan version | UC-6 | 1 | — |
| Cushion withdrawal | amount, reason, "was → became", forecast recovery date at the moment of the withdrawal | cushion, transaction | UC-11 | units per year | personal (reason) |
| Transfer of accumulated amount | from (savings pot), to (savings pot / cushion / released), amount, date | savings pots, cushion | UC-25 | units per year | financial |
| Plan version | effective date, kind (added / changed / deleted / undo), reason (required for change and deletion), what changed "was → became", for goals — the forecast date before and after | all plan entities | UC-10 | 10–30 per year | personal (reason) |
| One-off deviation | period, item, what was changed, reason (optional) | period | UC-9, UC-10 | units per period | — |
| Scenario | name, changes relative to the plan with dates, on / off | — | UC-19 | 1–5 | — |
| Counterparty | name or nickname, balance, status | debt records | UC-20 | 1–10 | third parties' personal data (name) |
| Debt record | kind (lent / borrowed / given back to me / given back by me), amount, date, expected repayment date | counterparty, transaction | UC-20 | units per month | financial |
| Exchange | debit account and amount, credit account and amount, rate at the moment of the exchange, date, transactions of both sides | two accounts | UC-21 | units per month | financial |
| Account link (pair) | two accounts, currency of the ledger (the primary or second one of each at the acceptance, fixed from then on), status (invitation / active / broken), default shares | — | UC-22 | 0–5 per user | shared by two accounts |
| Shared expense | amount, date, who paid, "what for" (optional), shares at the moment of the expense, edit history (who, when, was → became); the payer's own mark "from an account in another currency" | pair, payer's transaction | UC-23 | tens per month | visible to both in the pair, except the mark and the transaction |
| Settlement | amount, date, who to whom; the same mark, for each of the two their own | pair, transactions | UC-23 | units per month | visible to both in the pair, except the marks and the transactions |

Personal and sensitive: all financial data, notification texts, reasons for withdrawals and revisions, counterparty names.

Retention periods:
- the original notification text — only on the phone that caught it, 90 days, then deleted (transactions created from it remain);
- the sign-in log on the server (time, login — only of an existing account, device, IP address, result, wrong current passwords, session ends) — 90 days, then deleted; deleted at once with the account (UC-25);
- server backups keep deleted data and old log entries for up to 15 days more, while backups run normally;
- everything else is kept until the user deletes it or deletes the account (UC-25);
- statement files and their passwords are not stored anywhere.

## 5. External systems

| System | What for | Direction | Who owns the account/key |
|---|---|---|---|
| Own server (self-hosted, homelab) | Storing account data, device synchronization, sign-in, shared expenses; administrator console | client ↔ server; administrator → console | Server administrator |
| Banking apps on Android (their notifications) | Transactions and balances in real time | bank → client (read-only of notifications on the device) | User (their banking apps) |
| Android: notification access, "Allow restricted settings", battery and autostart | Operation of the notification listener | system settings, granted by the user | User |
| Bank statement files (CSV, PDF, containers) | Full history of posted transactions, reconciliation | file → client (uploaded by the user) | User (downloads from their bank) |
| Release repository (public) | Distributing the APK and desktop builds | repository → user | Project author |
| Android developer registration (from 2027, "limited distribution") | So that the APK installs on certified devices | — | Project author (a step outside the app) |

There are no paid external APIs. There are no bank APIs or Open Banking (section 9).

## 6. Non-functional requirements

- **Platforms:** Android on 64-bit ARM phones (arm64-v8a; all functions, including auto-entry), iOS (without auto-entry: manual entry and import), desktop — macOS and Linux, web. On all of them except auto-entry and the icon that follows the theme (below) the functions are the same.
- **Size of the APK:** the released file has the code for arm64-v8a only and is not larger than 40 MB, that is 40,000,000 bytes (about 34 MB expected). Check: AC-212.
- **Window width:** on a wide window every screen uses the whole width, in up to 4 columns of cards, and no screen is cut to the height of a phone. The order of reading and of the keyboard is the same as on a phone, and a screen scrolls as a whole. The only exception to these two is the editor of a statement template: what is recognized and the page of the file stay in sight beside the fields, and are read after them. Widths and rules: `docs/ui.md`. Check: AC-207.
- **Load:** up to 10 accounts per server, up to 300 transactions and 300 notifications per month per account, history of years. Check: manual check M-2 on the reference phone with a 5-year account (feed below).
- **Latency:**
  - notification → updated balance and "can spend" on this device — no longer than 5 s. Check: AC-16 (automated on the Android emulator in CI) and M-2 on the reference phone;
  - a change on another online device — no later than 1 min. Check: AC-48;
  - the feed of 12 payouts with one scenario turned on opens in no more than 1 s on the reference phone — a 2022 Android smartphone with 4 GB of RAM. Check: M-2;
  - the preview of importing a 1,000-line file — no longer than 10 s on the same phone. Check: M-2; in CI the same preview on desktop must also fit 10 s.
- **Retention and time limits** (90 days for notification texts and the sign-in log, 72 hours, 15 minutes, 90 days of idle session, 30 days offline) — check: AC-166, AC-167, AC-175.
- **Availability:** the server is a home server, there are no uptime guarantees. Without the server the client remains usable for viewing, auto-entry and manual entry (UC-26).
- **Privacy:**
  - account data is isolated, except the shared expense ledgers within each pair and the answer to an invitation, from which the sender can learn whether the other one has a currency (UC-22);
  - parsing of notifications and statements is on the device;
  - original notification texts and statement files are not sent to the server;
  - client ↔ server communication only over an encrypted channel;
  - PDF passwords are not saved;
  - the original notification text is stored on the phone for 90 days;
  - template export is without personal data and internal identifiers;
  - the user can export all their data and delete the account (UC-25);
  - the server keeps a sign-in log with IP addresses for 90 days only;
  - the administrator manages only accounts from the console and does not see financial data;
  - the public repository contains no user data and no real examples of notifications and statements — only made-up ones.
- **Interface languages:** English, Russian and Ukrainian. The language is chosen per account and is the same on all of the user's devices; changed in settings.
- **Theme:** two separate choices in settings, both per device, both work without a connection and stay after a sign-out. Check: AC-208.
  - Mode: as in the system (by default), light or dark.
  - Palette: Warm road (by default), Sea, Forest or Graphite. Each has a light and a dark variant and keeps the contrast rule of `docs/ui.md` (text at least 4.5, icons and focus rings at least 3). Check: AC-209.
- **Icon of the app:** a separate switch "Icon follows the theme", off by default: the icon is then that of Warm road. With the switch on, the icon has the colours of the chosen palette; light and dark have the same icon. The choice is per device, like the palette. Check: AC-210, AC-211.
  - Android: the icon of the app changes not at the tap, but when the user leaves the app or the screen is locked. The app closes then, and what was typed and not saved is lost; its shortcut on the home screen may disappear or move. A text beside the switch says all this beforehand. Before Android 13 two icons can be seen for a moment while the change is made.
  - Web: the icon of the browser tab changes at once. The icon of an installed web version does not change.
  - macOS, Linux and iOS: there is no switch, the icon is always that of Warm road.
- **Budget for external APIs:** 0.
- **Money precision:** amounts are stored and calculated without rounding loss (to the cent). Rounding only on display and where a formula states it. Check: AC-146, AC-159, AC-160, AC-192, AC-193.

## 7. Constraints

- **Stack (confirmed by the user):** client — Flutter (Android, iOS, desktop, web); own server deployed in the user's home environment (homelab). Server administration — console commands only.
- **Android distribution:** APK from the releases of the public repository, without Google Play and F-Droid. One file, for arm64-v8a only: it cannot be installed on a 32-bit phone or an x86 device, there the web version remains. Consequences described in onboarding:
  - Android 13+ requires the "Allow restricted settings" step before granting notification access;
  - from 2027, certified devices require developer registration (free "limited distribution" — up to 50 devices). This is a step of the project author outside the app.
- **iOS:** the platform does not allow reading other apps' notifications, so there is no auto-entry. The iOS app is not in the releases: the project author builds it by hand from a Mac for their own device; others use the web version.
- **Android 15+:** notifications with one-time codes arrive hidden — such ones are ignored.
- **Public repository (confirmed, `public: yes`):** the code is open, personal data in documents and test examples is forbidden.
- **Deadlines and course:** there are no hard requirements or deadline. This is a learning project.
- **Previous version:** data from it is not migrated, the user starts with a clean account.

## 8. Acceptance criteria

**Sign-in, setup, server**
- AC-1 (UC-1): with a wrong password sign-in fails, the error text is the same for a wrong login and a wrong password. After 5 wrong attempts in a row sign-in is suspended and the user sees when they can retry (exact time edges: AC-166).
- AC-2 (UC-1): user A cannot get a single record of user B: neither through the client nor by a direct request to the server with A's session. The exception is the shared ledger of their pair (AC-41).
- AC-3 (UC-1): terminating a device session in the device list means the next request from that device requires sign-in. (Idle expiry after 90 days: AC-166.)
- AC-70 (UC-1): when the server is unavailable, a sign-in attempt shows "server unavailable", no session is created. After reopening the sign-in screen the address and login are filled in.
- AC-149 (UC-1): setting a new password of 9 characters, equal to the login or equal to the temporary password is rejected with the reason; a 10-character password different from both is accepted. Until it is accepted, every other action shows "change the password first".
- AC-150 (UC-1): after sign-out (and after confirming the unsent-records warning) this account's data, original notification texts and unsent records are no longer on the device. A device whose session was terminated from another device deletes them at its next request; a device whose session expired after 90 idle days keeps them, and they are sent after the next sign-in of the same user. If the account was deleted meanwhile and another user signs in on this device with the same login, they are deleted before that user sees or sends anything.
- AC-151 (UC-1): changing the password on device A makes the next request from device B require sign-in; A stays signed in.
- AC-144 (UC-1): a device has 3 unsent offline records. Signing out shows "3 unsent records will be lost"; cancelling keeps the user signed in and the 3 records are sent after the connection appears. With no unsent records sign-out has no warning.
- AC-4 (UC-2): a new account without accounts shows one empty state in the feed, "add an account and the current balance". With an account but no income — the balances, "can spend" and the hint "set up payouts".
- AC-5 (UC-2): setup interrupted after entering accounts continues on the next sign-in from the threshold step, the entered accounts are saved.
- AC-51 (UC-2, NFR): the language chosen on one device is applied on another device of this account after the next synchronization.
- AC-71 (UC-2): if the "Second currency" module is not enabled, the second currency cannot be chosen when creating an account. After enabling it can, and the threshold field in the second currency appears.
- AC-50 (UC-27, UC-1):
  - a console command creates an account with a temporary password, and the first sign-in to the app requires changing the password;
  - a console password reset terminates all of the user's sessions;
  - no console command outputs transactions or balances;
  - creating an existing login again ends with the error "login already exists", and the original account does not change.
- AC-145 (UC-27): the create-account and password-reset commands accept no password argument; each prints a generated temporary password exactly once, and the server stores only its hash.
- AC-152 (UC-27, UC-1): signing in with a temporary password 73 hours after it was issued is rejected with "temporary password expired, ask the administrator"; after a new reset it works.
- AC-155 (UC-1): 5 wrong current passwords when changing the password (or deleting the account) suspend sign-in and these actions for this login for 15 minutes, and the sixth attempt with the correct password is rejected. When the server answers "server busy", the attempt is not counted.
- AC-87 (general rule "Time"): after the account's time zone changes, the dates of closed periods and recorded transactions in the history do not change. "Days until payout" is recalculated.

**Account balance**
- AC-72 (UC-15, UC-12): a balance snapshot of 1,000 was entered manually at 10:00. A notification about a 50 expense without a balance at 12:00 — the current balance is 950.
- AC-73 (UC-12): a notification at 12:00 contains a 50 expense and the balance after it, 950, with the previous snapshot 1,000 — the current balance is 950, not 900.
- AC-74 (UC-16): with a snapshot for the 15th, importing a statement with transactions of the 14th and 15th does not change the current balance. A statement transaction of the 16th (not a duplicate) changes it by its amount.
- AC-75 (UC-18): a notification about a 45 expense and the same statement line a day later, before review, reduce the balance by 45 once. After "these are different" — by 90.
- AC-57 (UC-8): an account has a posted balance 1,000 from yesterday's statement and an available 950 from today's notification — "can spend" is calculated from 950. If a statement with a posted balance for today's date (moment — end of today) is then imported, it becomes the truth, and its source and date are visible in the feed.
- AC-124 (general rule "Account balance", UC-18): a posted snapshot 1,000 from a statement for the 15th. Two holds are open: 40 from the 15th 18:00 and 60 from the 16th 10:00. The current available balance is 900: each hold is subtracted exactly once (the first — as a hold up to the snapshot moment, the second — as a transaction after the snapshot).
- AC-125 (general rule "Account balance", UC-16): a notification on the 15th at 20:00 with balance 950. Then a statement with a posted balance 1,000 for the 15th is imported — the statement becomes the truth (moment — end of the 15th). A notification on the 16th at 09:00 with balance 980 — the notification becomes the truth again.
- AC-127 (general rule "Account balance", item 7, UC-12, UC-16), threshold 200, calculated balance 1,000:
  - a notification about a 50 expense with balance 700 (calculated after the expense — 950) — an unknown large expense of 250 appears in the "review" queue, the 50 expense is recorded as everyday;
  - a notification about a 50 expense with balance 900 — the period's everyday spending grows by 50 + 50, the queue does not change;
  - a statement for today's date with a posted balance 1,300, without new lines and without open holds — an unknown inflow of 300 in the queue;
  - the same, but with an open hold of 300 today (already counted in the calculated 1,000) — the snapshot is compared as 1,300 − 300 = 1,000, there is no discrepancy and no queue item.
- AC-138 (general rule "Account balance", item 7, UC-15, UC-26), threshold 200, calculated balance 1,000: a phone without a connection recorded an expense of 300 at 10:00. At 12:00 on another device a balance of 700 is entered — an unknown expense of 300 in the queue (source "manual"). After synchronization the 300 expense from 10:00 arrives: the unknown expense decreases to 0 and leaves the queue, the balance stays 700, the 300 expense is counted once and keeps the kind it was entered with. (Already reviewed unknown: AC-194.)
- AC-139 (general rule "Account balance", items 4 and 7, UC-16), threshold 200: a notification on the 15th at 12:00 with balance 1,000, no other transactions. Importing a statement with a line −300 dated the 15th and a posted balance 700 for the 15th: the line is not considered included in the 12:00 snapshot, the calculated balance at the end of the 15th is 700, there is no unknown transaction in the queue, the 300 expense is counted once.
- AC-142 (general rule "Account balance", items 4 and 7, UC-16), threshold 200: on the 15th at 09:00 300 was debited without a notification. A notification on the 15th at 12:00 with balance 1,000 against a calculated 1,300 — an unknown expense of 300 in the queue. Importing a statement with a line −300 dated the 15th and a posted balance 1,000 for the 15th: the line settles the unknown expense down to 0 (the item leaves the queue), and when comparing the statement snapshot the line is considered included in the 12:00 snapshot, so the calculated balance is 1,000 (not 700), and there is no unknown inflow in the queue. The balance is 1,000, the 300 expense is counted once; the −300 line itself is in the "review" queue as a large expense.

**Income, plan, forecast**
- AC-6 (UC-3): with usual income 2,400 and cautious 1,800 from date D, every future payout from date D shows the corridor 1,800–2,400. An attempt to save cautious 2,500 with usual 2,400 is rejected with a message.
- AC-76 (UC-3, UC-10): the current period was opened by the payout of January 15. Today is February 17, the February 15 payout is not confirmed (delayed). Changing expected income with effective date February 1 changes the expected amounts of the delayed February 15 payout and all following ones; the snapshot of the January 15 payout (expected amounts at the moment of confirmation) does not change. The same change with effective date January 5 is rejected with the message "closed periods are not rewritten".
- AC-7 (UC-3, UC-7): if income 0 is set from date X, the feed shows 0 on payouts after X (all of them are seen after "Show all 12") and marks the first payout where Fₖ in the cautious variant is below zero with the label "short by N".
- AC-8 (UC-7): 12 future payouts are available in the feed: the chart shows all of them, the list shows some at once and all 12 after "Show all 12" (which ones: AC-203). For each, income in two variants, deductions by group (mandatory, events, "for people and the unexpected", everyday, contributions to savings pots and the cushion) and Fₖ in two variants are visible.
- AC-9 (UC-7): a large expense of 200 labelled "other large" reduces F₀ and Fₖ of all future payouts by 200 in both variants.
- AC-77 (UC-7): given "can spend" 400, everyday spending plan 900, actually spent 600 (unspent part 300). Then F₀ = 100. Payout 1: usual income 2,000, deductions 1,800 — F₁ = 300. Payout 2: usual income 2,000, deductions 2,500 — F₂ = −200, on payout 2 "short by 200" is visible.
- AC-10 (UC-5): a yearly event of 300 falls into the period that contains its date. An event "in month M" without a date — into the period that contains the 1st of month M. Example: payouts on the 15th, the event "December" falls into the period from November 15 to December 14. The event reduces Fₖ of this period by exactly 300 in both variants and does not affect other payouts.
- AC-11 (UC-5): 2 periods are closed. In the first, large expenses of 150 and 250 are labelled "for people / unexpected", in the second there are no labelled ones. The line hint shows 200 (400 ÷ 2 periods). Until the hint is accepted, the line amount does not change.
- AC-12 (UC-5): if the "for people and the unexpected" line is not set, the feed has a warning about an overstated forecast.
- AC-156 (UC-3): the payout day is the 15th; on March 3 it is changed to the 20th. The expected date of the next payout stays March 15; the April payout is expected on April 20. Variant: with no schedule yet, setting the 20th on March 3 makes March 20 the next expected payout.
- AC-52 (UC-3): the payout schedule is for the 15th. If the 15th is a Saturday, the expected date in the feed stays the 15th. Confirming the payout with an actual date of the 17th (Monday) makes the 17th the start of the new period.
- AC-53 (UC-3, UC-14): a one-off inflow labelled "other income" increases the balance and "can spend", but does not open a new period and does not appear in the forecast of future payouts.
- AC-54 (UC-4): everyday spending per period 900 reduces Fₖ of every future payout by 900 in both variants. The hint alongside shows the average actual amount over closed periods and does not change 900 until accepted.
- AC-140 (UC-4, UC-5, general rule "Initial period"): after the first payout only the initial period is closed — the everyday spending hint and the "for people and the unexpected" line hint show "not enough data: at least 1 closed period needed" (for the line — "… with labelled expenses"), although there were expenses and a labelled expense in the initial period. After the first regular period closes, the hints are calculated from it alone.
- AC-78 (UC-4): for a period on an everyday account:
  - at the start 1,000, at the end 1,500;
  - labelled inflows: payout 2,000;
  - labelled outflows: transfer to a savings pot 300, large expense 400;
  - a small unlabelled refund of 20 is already part of the balance.

  Actual everyday spending of the period = 1,000 + 2,000 − 1,500 − 300 − 400 = 800. A transfer of 100 to another everyday account in the primary currency and back does not change the result.
- AC-79 (UC-4): a transaction −290 from the same account 3 days after the payment date of 300 is offered as its payment. A transaction −280 (difference over 5%) or 4 days later — is not offered. Until the offer is confirmed the payment stays unpaid.
- AC-80 (UC-15): manual balance entry:
  - 30 above the calculated one (threshold 200) — the period's everyday spending decreases by 30;
  - 500 above — an inflow of 500 appears in the "review" queue;
  - 500 below — a large expense of 500 in the queue.

**"Can spend"**
- AC-13 (UC-8): with an available balance of 1,000, set aside 200, an unpaid payment of 300 before payout, an unspent line of 100 and 5 days until payout (including today), "until payout 400, per day 80" is shown. The breakdown lists these four terms with amounts.
- AC-14 (UC-8): an expected but unconfirmed payout does not change "can spend" by a single cent, even if its day has already come.
- AC-15 (UC-8): a negative result is shown as a negative number, not 0.
- AC-16 (UC-8, UC-12): after a caught notification about an expense of 30 below the threshold, "can spend" decreases by 30 no later than 5 s later, and the "review" queue does not change.
- AC-55 (UC-8): on the expected payout date itself, if the payout is not confirmed, "per day" is not shown and "until payout: X" is visible without the mark "delayed". The day after the expected payout date, if the payout is not confirmed, "per day" is not shown, and "payout delayed, until payout: X" is visible.
- AC-137 (UC-8, UC-7): a payout with an expected date of the 15th is delayed, today is the 17th. An unpaid payment of 100 dated the 14th is subtracted from "can spend"; a payment of 200 dated the 16th and a yearly event of 300 dated the 18th are not subtracted and are visible in the deductions of payout 1 in the feed.
- AC-141 (UC-4, UC-8, UC-9): while the payout of the 15th is delayed, a payment of 200 dated the 16th (in the deductions of payout 1) is marked paid by a transaction −200 from the 16th. After the payout is confirmed the payment in the new period is immediately "paid" and is not subtracted from "can spend", and the −200 transaction is not part of actual everyday spending.
  - Variant: the payment of the 16th is not paid, the payout is confirmed on the 18th. It is not in the old period's closing list; in the new period it is unpaid and is subtracted from "can spend".
  - Early payout variant: the payout was expected on the 15th, confirmed on the 13th, the payment of the 14th is not paid. It is not in the old period's closing list; in the new period it is unpaid.
- AC-128 (UC-7, UC-8): while the delayed payout is not confirmed, it is first in the feed (k = 1) with the mark "delayed", followed by 11 more future payouts (after "Show all 12"), and F₁ is calculated from its expected income.
- AC-131 (UC-8): a yearly event of 300 before the next payout, with an expense of 120 linked to it — 180 is subtracted from "can spend"; with a linked expense of 350 — 0. A payment of 300 marked paid by a transaction −290 is no longer subtracted either as 300 or as 10.
- AC-56 (UC-8, UC-20): my debt of 150 with a repayment date before the next payout reduces "can spend" by 150. An expected repayment to me of 150 with the same date does not change "can spend", but increases F₁ in the forecast by 150.

**Contributions and savings**
- AC-81 (UC-6, UC-8): a planned contribution to a savings pot of 300. Before the transfer "can spend" is reduced by 300 as an "undeposited contribution", the accumulated amount does not change — even after payday. A transfer of 300 to a savings account assigned "to savings pot X" increases the accumulated amount by 300, the contribution is marked deposited, the "undeposited contribution" line disappears.
- AC-82 (UC-6): the rule "transfer of 100 to a savings account → emergency cushion" is set with a threshold of 200. The next transfer of 100 is assigned to the cushion automatically and does not go into everyday spending. The feed shows "set aside by rule". "Cancel assignment" returns the cushion's accumulated amount to its previous value.
- AC-83 (UC-9): an "as early as possible" savings pot (or the cushion), contribution 300, 100 transferred. When the period closes the list shows "undeposited 200" with the options "skipped", "carry over", "the transfer happened". Without a choice the item stays "not marked", the accumulated amount does not change, and in the new period the contribution is per plan (300), without an addition of 200. For a "by a date" savings pot in the same situation there is no "carry over" option, and the new period's contribution is calculated by the UC-6 formula (as in AC-26).
- AC-113 (UC-6, UC-12): the rule "transfer of 100 to savings account A → emergency cushion". Two notifications arrived — a debit of 100 from an everyday account and a credit of 100 to A — within 3 days. They are merged into one transfer, the cushion's accumulated amount grew by 100 once. A transfer of 101 to A is not assigned by the rule.
- AC-126 (rule "Contribution deposited", UC-12, UC-4), threshold 200: a debit of 100 from everyday account P1 and a credit of 100 to everyday account P2 within 3 days are merged into one transfer with the assignment "transfer between own accounts", although 100 is below the threshold: the period's actual everyday spending does not change, there is no item in the queue. A single debit of 100 from P1 without a pair is recorded as everyday; a single debit of 500 without a pair — in the "review" queue. A merged transfer of 500 from P1 to a savings account without a rule sits in the queue so that a savings pot or the cushion is chosen.
- AC-134 (UC-6, UC-14): a transfer of 500 to a savings account is split during review: 300 — to savings pot X, 200 — to savings pot Y. The accumulated amount of X grows by 300, of Y — by 200, the transfer is counted in the balance once.
- AC-114 (UC-6): for an account without a savings account a savings pot or cushion cannot be created: "savings pots and the cushion need a savings account" and the action "create a savings account" are visible. After the account is created the creation form is available.
- AC-22 (UC-9): the contribution of a "by a date" savings pot, fixed when the period opens, does not change within the period on a withdrawal from this savings pot or a change of balances.
- AC-84 (UC-6): a "by a date" savings pot:
  - goal 1,200, accumulated 0, payouts on the 15th;
  - the goal date is March 15, the current period opens with the January 15 payout. There are 3 remaining payouts (January, February, March), the contribution is 400;
  - if the goal date is March 14 — 2 payouts, the contribution is 600.
- AC-146 (UC-6, UC-8): a "by a date" savings pot, goal 1,000.00, accumulated 0, 3 remaining payouts — the contribution is 333.34; after two deposited contributions of 333.34 the last one is 333.32. "Until payout" 100.00 with 3 days to the payout — "per day" is 33.33.
- AC-27 (UC-6): a "by a date" savings pot is marked "not on track for the date" if on at least one of the remaining payouts in the cautious forecast its contribution is greater than the remainder of the cautious income after the items ranked higher in priority. The deadline and amount do not change until the user makes a revision.
- AC-85 (UC-6): a "by a date" savings pot, goal 1,200, deadline March 15, payouts on the 15th.
  - The March 15 payout was delayed and confirmed on March 18: when the period opens the contribution is calculated as for the last remaining payout (the whole missing amount), there is no "deadline passed" mark — neither on March 16 nor after the period opens.
  - When the next payout (April 15) is confirmed, the period from March 18 closes. If 800 of 1,200 is reached, the savings pot is marked "deadline passed, 800 of 1,200 reached", and the contribution in the open period is 0.
- AC-130 (UC-6): a "by a date" savings pot, goal 1,200, accumulated 1,250 (transferred above the plan) — the contribution when the period opens is 0, not negative; the savings pot is marked "reached", and the "deadline passed" mark does not appear after the goal date. An "as early as possible" savings pot with a contribution of 300 and 100 missing — this period's planned contribution is 100.
- AC-28 (UC-11): spending 500 from a savings pot with 800 accumulated leaves 300 in it and creates no cushion withdrawal and no plan version.
- AC-86 (UC-11): spending 1,000 from a savings pot with 800 accumulated — before confirmation "the savings pot will go to 0, 200 will become a large expense" is visible. After confirmation the savings pot is 0, in the history there is a large expense of 200.
- AC-29 (UC-11): a cushion withdrawal without a reason is impossible. After the withdrawal "was → became", the status "recovering" and the forecast recovery date are visible. These values in the history do not change with subsequent income changes. The cushion's contribution after the withdrawal is the same as before it.
- AC-88 (UC-11): cancelling a withdrawal of 300 returns the cushion's accumulated amount and status to the values before the withdrawal. The transaction is back in the "review" queue, there is a record of the cancellation in the history.
- AC-89 (UC-6): a cushion of size 3,000 with 3,000 accumulated — status "full". In the next period the forecast and plan still contain its contribution, and after a transfer the accumulated amount becomes more than 3,000.
- AC-30 (UC-6): the forecast date of an "as early as possible" goal is visible in the usual and cautious variants. If the goal is not reached within 12 payouts — "not earlier than in 12 payouts".
- AC-62 (UC-6): for each savings pot and the cushion the account is visible. If the savings account's available balance is 500 and 700 of set-aside money is tied to it, the account shows "set aside more than is in the account: 200".

**Contingency reserve**
- AC-60 (UC-5, UC-9): line 300, in the period "for people / unexpected" is labelled 120. When the period closes the reserve increases by 180, and the cushion does not change.
- AC-61 (UC-5): in a period with line 300 and reserve 180 a large expense of 400 is labelled "for people / unexpected". The line is used up by 300, the reserve — by 100 (80 remains). The cushion does not change, and it is visible what the expense was covered from.
- AC-90 (UC-5): when the line is first set, the app asks to choose the reserve account. The list has only everyday accounts in the primary currency, by default the payout's receiving account is suggested. The accumulated amount in the reserve reduces "can spend".
- AC-115 (UC-25, UC-5): in a closed period an expense of 120 "for people / unexpected" was covered by the line. Deleting it does not change that period's snapshot, and the reserve now grows by 120, with a "was → became" entry in the reserve history.

**Payout and period**
- AC-17 (UC-9): confirming a payout closes the previous period and opens a new one. A double tap, confirmation from a second device or a repeated inflow of the same transaction from a statement does not create a second payout or a second period.
- AC-18 (UC-9): a mandatory payment marked "skipped" in period N does not appear as unpaid in period N+1. A payment not marked in any way stays in period N as "not marked" and also does not appear in N+1. In N+1 there is only its own planned occurrence, if the payment date falls into it.
- AC-19 (UC-9): an item carried over "to the new period" appears only in N+1, and in N+2 it does not (if its date does not fall there by plan).
- AC-20 (UC-9): a payout of 1,500 with an allocation plan of 1,800 (including everyday spending 900) — "short by 300" is visible and an offer to cut items from the end of the priority list by 300 in total. Mandatory payments are never in the offer: if the payout is 700 and the payments are 800, the offer takes the other 1,000 away in full, and "100 still missing" is shown on its own. Without confirmation no item is reduced. The accepted cut is visible as one-off deviations, a plan version is not created.
- AC-58 (UC-9): a payout of 2,000 with a plan of 1,800 (including everyday spending 900) — 200 is visible as "not allocated" and is part of "can spend". Accepting the offer "to the cushion" adds a planned cushion contribution of 200 in this period. The cushion's accumulated amount grows only after a transfer of 200 assigned to the cushion. The next period's plan does not change.
- AC-91 (UC-9): "no payout" with an expected date of the 15th:
  - records a payout 0 with the date of the 15th;
  - closes the previous period per step 2 and opens a new one from the 15th;
  - shows "short" for the whole allocation plan amount.

  A repeated tap does not create a second period.
- AC-116 (UC-9): after "no payout", in the same period an inflow of 1,900 arrives on the payout account, and the app asks "is this the delayed payout?".
  - "Yes" — the payout is corrected 0 → 1,900, the snapshot shows "0 → 1,900", and the allocation shows 1,900 against the plan with a shortfall or surplus. A new period is not opened.
  - "No" — 1,900 is counted as other income, the payout stays 0.
- AC-129 (UC-9): after "no payout" (threshold 200) an inflow of 150 on the payout account and a merged transfer of 1,000 from another own account to the payout account do not trigger the question "is this the delayed payout?".
- AC-117 (UC-9, UC-25): for a confirmed payout the inflow transaction is replaced with another with the same amount — the snapshot and allocation do not change, and the previous transaction can now be deleted. Replacing with a transaction with a different amount requires a reason and is recorded as an amount correction.
- AC-92 (UC-9): if confirmation is cancelled midway, the period is not opened, no closing mark is saved, the feed shows "payout awaiting confirmation".
- AC-93 (UC-9): correcting a confirmed payout from 2,000 to 1,800 without a reason is not saved. With a reason the snapshot shows "2,000 → 1,800", the allocation does not change, "short by 200" is visible with an offer to cut.
- AC-21 (UC-9): the period snapshot stores the expected amounts, the actual amount and the allocation. Changing them later (a new version of expected income) does not change the closed period's snapshot.
- AC-59 (UC-9, UC-7): the payout forecast shown at the moment a regular (not initial) period N opened (usual 2,400, cautious 1,800), after the payout of 2,100 is confirmed, is visible in the closed period as "forecast 1,800–2,400 → fact 2,100", and does not change with subsequent changes of expected income.
- AC-122 (general rule "Initial period", UC-2, UC-4, UC-5, UC-8, UC-9): setup was completed on the 3rd, the first payout is expected on the 15th, a savings pot has a contribution of 300, a payment of 100 is dated the 8th.
  - Until the first payout the "can spend" breakdown has no lines "undeposited contribution" and "for people and the unexpected" (although the line is set to 300), while the payment of 100 and a yearly event of 200 dated the 12th are subtracted until the payment is marked paid and an expense is linked to the event.
  - The everyday spending plan of the initial period is the full plan amount (900), although the period is shorter than a regular one.
  - Actual everyday spending of the initial period is calculated from the balances entered during setup.
  - Confirming the first payout does not show a list of open items, does not replenish the reserve and goes straight to the allocation; an unpaid payment stays in the initial period "not marked" and is not carried over to the new period.
  - In the closed initial period "forecast → fact" is not shown for the first payout.

**Plan versions and deviations**
- AC-23 (UC-10): changing or deleting an existing plan item without a reason is not saved. With a reason — it appears in the version history with the effective date, reason and "was → became".
- AC-94 (UC-10, UC-2): creating a new plan item (including during initial setup) is saved without a reason and appears in the history as "added".
- AC-95 (UC-10): a revision with an effective date earlier than the start of the current period is rejected with the message "closed periods are not rewritten".
- AC-96 (UC-10): undoing the latest version of an item before the next period begins returns the item to "was", and a record of the undo appears in the history. After the next period opens the undo action is unavailable.
- AC-24 (UC-10): a closed period after a revision of a mandatory payment amount shows the former amount.
- AC-25 (UC-10): a one-off skip of an "as early as possible" goal's contribution in period N shifts the forecast date by one payout (with unchanged income) and does not change the contribution in N+1. The version history is not extended by it.
- AC-26 (UC-10): a one-off skip of a "by a date" savings pot's contribution increases the contribution fixed when N+1 opens by (skipped ÷ remaining payouts), and no new version appears in the version history.

**Manual entry**
- AC-49 (UC-15): manually entering an expense with default parameters takes no more than 3 taps from the feed.
- AC-97 (UC-15): an expense dated tomorrow cannot be saved. An expense dated in a closed period is saved after a warning. That period's allocation snapshot does not change, and its actual everyday spending increases by its amount.

**Auto-entry (Android)**
- AC-31 (UC-12): without notification access granted, the connection screen shows "access not granted" and the step where it stopped. After granting — "access granted" without restarting the app.
- AC-32 (UC-12): a notification of a chosen app with an amount not below the threshold appears in the "review" queue and updates the balance if the text contains it. An everyday transaction is not created in that case.
- AC-33 (UC-12): a notification that the template did not parse appears in "review" as "unrecognized". The full original text is visible on the phone that caught it. A notification with hidden content creates neither a transaction nor a queue item.
- AC-118 (UC-14, UC-12): on a device where there is no original text, an unrecognized item can be dismissed — it leaves the queue without a transaction. "Enter manually instead" also removes the item after the manual transaction is saved.
- AC-34 (UC-12): the same notification delivered again (same app, identifier, text and time) does not create a second transaction.
- AC-35 (UC-13): if notification access is revoked, the banner "bank notifications are not being read" appears in the feed on the next opening. If there are no notifications from a chosen app for more than 3 days (exact edge: AC-185), a banner and, if Vektor is allowed to show notifications, exactly one system notification for this silence episode appear.
- AC-63 (UC-12, UC-17, NFR):
  - the server has no original notification texts: there are only parsed transactions and queue items about unrecognized notifications without text;
  - (the other device's view: AC-177; the 90-day limit on the phone: AC-175)

**Import, templates, duplicates**
- AC-36 (UC-16): a PDF with an attached CSV and a password is imported after entering the correct password. With a wrong one — "wrong password" and not a single recorded transaction. After import the password is not stored anywhere, and on the next import of the same kind it is asked for again.
- AC-37 (UC-16): a signed `.p7s` with a PDF inside is unpacked and parsed without external tools.
- AC-98 (UC-16): a `.p7s` with an invalid signature shows "signature invalid". Without "Read it anyway" not a single transaction is recorded.
- AC-99 (UC-16): the file has 100 lines, 3 of which were not parsed. The preview shows 97 and 3 separately with line numbers. After "import the rest" 97 transactions are recorded.
- AC-154 (UC-16): a file of 25 MB or with 12,000 lines is rejected before the preview with "file too large", and nothing is recorded (exact edges: AC-169).
- AC-38 (UC-16, UC-18): re-importing the same file adds no transactions and shows the date of the first import. Importing a statement that overlaps the previous one by 10 transactions adds only the new ones.
- AC-64 (UC-16, NFR): during and after import the server does not receive the statement file's contents: the server has only transactions, the balance snapshot and import details (file name, period, time, number of lines).
- AC-39 (UC-17): changing a template field in the form immediately changes the preview on the sample. The exported template file contains no account names, amounts, sample texts or internal identifiers of the app. Importing the file on another account requires binding an account.
- AC-157 (UC-17): an "unrecognized" item dismissed earlier does not come back and creates no transaction after a re-run with a corrected template. For an item replaced by a manual expense of 45.00, the re-run transaction of 45.00 is offered as a duplicate of that entry.
- AC-100 (UC-17): after a template is deleted, the transactions it already recorded remain, and a new notification from this app goes to "unrecognized".
- AC-101 (UC-17): re-running a corrected template on the phone that caught the notifications creates transactions from previously unrecognized notifications. For notifications that already have a transaction, a second transaction does not appear. The "unrecognized" items of the notifications that now have a transaction leave the "review" queue.
- AC-40 (UC-18): a transaction from a notification of 45.00 and a statement line of 45.00 on the same account 2 days later are offered for merging. After "merge" one transaction remains with the assignment from review. After "these are different" the pair is no longer offered. A merge can be undone.
- AC-102 (UC-18): a hold marked "not posted for a long time" (when: AC-165): if there were no balance snapshots after the hold, after "cancelled by the bank" the available balance increases by the hold amount.
- AC-103 (UC-18): a notification for 50.00 (in the purchase currency) and a statement line for 54.00 on the same account 2 days later are offered as a candidate (difference 4.00 — 7.4% of the posting amount). At 56.00 (difference 6.00 — 10.7%) or at the same 54.00 4 days later — not offered.
- AC-148 (UC-12): two purchases of 45.00 whose notifications reuse the same identifier but have different times create two transactions.
- AC-123 (UC-18): two transactions of 45.00 on the same account from notifications with different identifiers on adjacent days are both recorded and do not become a duplicate candidate: the "review" queue has no "looks like the same" item.

**Modules**
- AC-41 (UC-22, UC-23): a shared expense of 100 paid by A, with 50/50 shares:
  - reduces A's "can spend" by 100 (the real outflow of money);
  - goes into the actual everyday spending of A and B at 50 each;
  - the shared balance shows both "B owes A 50".

  A settlement of 50 zeroes the balance, and neither gets an expense or income of 50.
- AC-42 (UC-22): before accepting the invitation B sees not a single record of A. After the link is broken new shared expenses cannot be created, the history is visible to both read-only.
- AC-65 (UC-22): A has two pairs — with B and with C. An expense in the A–B ledger is not visible to C, and the A–C balance does not change.
- AC-119 (UC-22): an invitation by a non-existent login shows "user not found", and no invitation is created.
- AC-104 (UC-22): an invitation to oneself, a repeated invitation to an already linked user, or an invitation with a ledger currency that the other one has neither as the primary nor as the second one is rejected with a message, and no invitation is created. Different primary currencies alone are not a reason (AC-204).
- AC-66 (UC-23): B changes the amount of a shared expense recorded by A from 100 to 120. The record is shared immediately, both see the new value and a history line "B, <time>, 100 → 120", the balance is recalculated by the new shares.
- AC-43 (UC-20): a debt "lent 200" and a repayment of 200 give the counterparty a balance of 0 and the status "closed". Neither record goes into the period's expenses or income.
- AC-105 (UC-20): a repayment of 250 on a debt "lent 200", before confirmation, shows "the difference of 50 will become a debt in the opposite direction". After confirmation the balance is "I owe 50".
- AC-106 (UC-20): a debt to me whose expected repayment date has passed has the mark "overdue", and the repayment disappears from the forecast. My overdue debt continues to be subtracted from "can spend".
- AC-44 (UC-21): an exchange of 400 of the primary → 9,000 of the second currency:
  - saves both amounts and the rate 22.5; a later change of balances does not change this exchange's rate;
  - second-currency accounts are not part of "can spend" and the forecast;
  - the period shows the line "exchange into the second currency: 400", and it is not part of the spending hints.
- AC-107 (UC-21, UC-14): a debit of 400 from a primary account and a credit of 9,000 to a second-currency account, reviewed as an exchange, are merged into one exchange event. If only one side is visible, the exchange cannot be saved without entering the second amount.
- AC-136 (UC-21): an exchange created manually without transactions (primary account → second-currency account, 400 → 9,000) is saved as one event with both amounts and the rate 22.5, and the period shows the line "exchange into the second currency: 400". Without one of the two amounts or accounts saving is impossible.
- AC-45 (UC-19): turning on the scenario "income 0 from date X" shows a second layer in the feed and does not change a single number of the main forecast and "can spend". "Apply" creates a plan version with a reason; after it the scenario is off and still in the list.
- AC-108 (UC-19): a scenario change relating to a deleted payment is marked "not applicable". The layer is calculated without it, and on "apply" it does not enter the plan. "Apply" of a scenario with a change dated before the start of the current period is refused with "closed periods are not rewritten", and nothing changes.
- AC-46 (UC-24): turning off the "Debts" module hides counterparties and debts from the interface and calculations. Turning it back on shows the same records without loss.
- AC-109 (UC-24): A turned off "Shared expenses". B adds a record to the pair's ledger, and it is saved for B. After the module is turned on A sees this record and the updated balance.
- AC-133 (UC-24, UC-21): after turning off "Second currency" its accounts are not visible in the interface. A notification about an expense on such an account, caught at that time, is recorded, and after the module is turned on again the transaction is visible and the account balance accounts for it.

**Archive, deletion, editing, export**
- AC-47 (UC-25): an account with transactions cannot be deleted, only archived. After archiving it is not part of "can spend" and the forecast, and its transactions are visible in the history.
- AC-110 (UC-25): an account to which a savings pot is tied can be neither archived nor deleted: it is visible which savings need re-tying. The reserve and the cushion cannot be deleted.
- AC-132 (UC-25, UC-20): a counterparty with the balance "owed to me 50" has no "delete" action, only "archive". After archiving its debt records remain in the history.
- AC-111 (UC-25): archiving a savings pot with 500 accumulated and choosing "to the cushion" increases the cushion's accumulated amount by 500. In the history the event "transfer of accumulated amount: savings pot X → cushion, 500".
- AC-112 (UC-25): editing the amount of a transaction "from savings pot X" from 500 to 400 increases the savings pot's accumulated amount by 100, "was → became" is visible in the history. Deleting a transaction linked to a confirmed payout is forbidden with a message that the payout must first be corrected or the inflow transaction replaced.
- AC-67 (UC-25): export produces a file containing all of the account's accounts, transactions, plan versions, periods and savings, and it opens without the app.
- AC-120 (UC-25): deleting an account with a wrong password is not performed: signing in to this account works, the data is in place.
- AC-153 (UC-25): deleting a savings pot with 300 accumulated asks where the money goes (another savings pot, the cushion, "release"); after choosing the cushion it grows by 300 and the history has "transfer of accumulated amount". The cushion, the reserve and the "for people and the unexpected" line have no "delete" action.
- AC-147 (UC-25): an archived account, savings pot or counterparty is restored by one action and is again visible and part of calculations as before archiving. A savings pot whose 500 were moved to the cushion when archived is restored with 0 accumulated, and the cushion keeps the 500.
- AC-121 (UC-14, UC-25): changing the assignment of a transaction of 300 from "to savings pot X" to "to the cushion" decreases X's accumulated amount by 300 and increases the cushion's accumulated amount by 300. In the transaction history "assignment was → became" is visible.
- AC-68 (UC-25): after A's account is deleted, signing in as A is impossible, A's data and A's sign-in log entries are not found on the server. B sees the pair's shared ledger read-only, A's records are signed "deleted account". An invitation from A to another user, or from another user to A, is gone for that user too.

**Synchronization and working offline**
- AC-48 (UC-26): 5 notifications caught without a connection reach the server exactly once each after the connection appears and are visible on another device no later than 1 minute later.
- AC-69 (UC-26): without a connection manual entry of an expense is saved and visible in this device's feed. An attempt to confirm a payout, change the plan, review the queue or import a statement is refused and changes nothing (the texts on screen: AC-195).
- AC-135 (UC-26): a device was offline for 31 days and accumulated 40 transactions. After connecting, they are sent once each, and the user sees "40 records sent". After a 2-day break there is no such message.
- AC-143 (UC-26): device A offline records an expense on account P; meanwhile P is deleted on device B (it had no transactions). After A connects, the expense is shown on A as "not sent: <reason>", the other records from A are sent, and "discard" removes it from A.

**Added 2026-12-08 (exact edges, identity, rounding, archive, empty states)**
- AC-158 (UC-16, UC-18): a statement without transaction identifiers has two lines −45.00 "Coffee  Shop" dated the 15th — both are recorded. Importing an overlapping statement with the same two lines written "COFFEE SHOP" adds nothing. A re-issued statement where one of them has the description "Coffee Shop #12" offers that line as "looks like the same" and does not record it until decided.
- AC-159 (UC-23): an expense of 100.01 paid by A with equal shares — B's share is 50.00, A's is 50.01, the balance shows "B owes A 50.00". With shares 33% / 67% (B / A) of 100.00 — B's share is 33.00, A's 67.00.
- AC-160 (UC-3): expected income "rate × hours" 10.25 × 0.5 is 5.12 and 10.35 × 0.5 is 5.18 (half to even).
- AC-161 (UC-25): archiving the payout schedule's receiving account, the account of a mandatory payment or of a transfer rule is rejected with the list of what must be changed first, and nothing changes. Archiving an account with balance 120 asks "the balance 120 will no longer be counted"; cancelling keeps the account active, confirming archives it.
- AC-162 (UC-25, UC-12): an account with a bound banking app, a waiting "review" item and an open hold of 40 is archived. A new notification from the app creates no transaction and appears in the queue as unrecognized with "not bound to an account"; the waiting item is still in the queue; "can spend" does not include the account or the hold, and answering the waiting item "for people / unexpected" or cancelling the hold changes neither "can spend" nor the line nor the reserve until the account is restored. After that the numbers are as without the archive; when the reserve was too small for all, only the reserve with what it has covered is the same together. A payment that an expense of the account had paid before stays paid: to undo it is refused until the account is restored, a deletion of the expense makes it unpaid at once. After binding the app to another account a re-run creates the transaction and the "not bound" item leaves the queue.
- AC-163 (UC-12, general rule "Account balance", item 7), threshold 200.00: a notification expense of exactly 200.00 goes to the "review" queue, 199.99 is recorded as everyday; a snapshot discrepancy of exactly 200.00 is an unknown large transaction in the queue, 199.99 is everyday spending.
- AC-164 (UC-4, UC-6, UC-18, general rule "Time"): a debit and a credit of 100 exactly 3 days apart merge into one transfer; a notification and a statement line of 45.00 exactly 3 days apart are a duplicate candidate; a transaction −285.00 (exactly 5% below a payment of 300.00) 3 days after the payment date is offered as its payment, −284.99 is not. A notification of 49.50 and a statement line of 55.00 (exactly 10% of the posting) are a candidate, 49.49 is not.
- AC-165 (UC-18): a hold dated the 1st without a posting is not marked on the 15th (14 days) and is marked "not posted for a long time" on the 16th.
- AC-166 (UC-1, UC-27): after the 5th wrong password the correct password is rejected 14 min 59 s after the lock and accepted 15 min after it. A temporary password works 71 h 59 min after it was issued and is expired at 72 h. A session whose last request was 89 days 23 h ago works; one whose last request was 90 days ago requires sign-in. A sign-in log entry older than 90 days is deleted from the server; one of 89 days stays.
- AC-167 (UC-26): a device offline for exactly 30 days sees no "N records sent" message after connecting.
- AC-168 (UC-3, UC-4, general rule "Belonging to a period"): with the payout day set to the 31st, the expected payouts are January 31, February 28 (February 29 in a leap year), March 31 and April 30. With payouts on the 15th, a payment dated exactly the 15th belongs to the period that the payout of the 15th opens, and a payment of the 14th to the closing period.
- AC-169 (UC-16): a CSV of exactly 20,000,000 bytes with 10,000 lines of up to 1,000 characters reaches the preview, also through the server's preview request; a file of 20,000,001 bytes or a CSV with 10,001 lines is rejected with "file too large"; a PDF that parses into 10,001 lines is rejected after parsing with the same message.
- AC-170 (UC-18, UC-6): a statement line of 100 that is a duplicate candidate of a notification of 100 and also matches the transfer rule "100 → cushion" is neither assigned by the rule nor queued as large while the candidate is undecided. After "these are different" the rule assigns it to the cushion; after "merge" the transaction keeps the notification's assignment and the cushion grows by 100 once.
- AC-171 (UC-25): the export file has `"formatVersion": 1` and every list named in UC-25, step 6, each present even when empty; it parses as plain JSON and contains no original notification texts, no password hash, no session tokens and no session token hashes.
- AC-172 (UC-13): on Android with no chosen banking apps the sources screen shows "no banking apps connected" and "connect"; on desktop and web it shows "auto-entry from notifications is available only on Android". A chosen app without caught notifications shows "never".
- AC-173 (UC-20, UC-22, UC-23): with the modules on and no data, the debts screen shows "no debts yet" with "add a counterparty", the links screen shows "no joint payers yet" with "invite" (a received invitation above it), and a new pair's ledger shows "no shared expenses yet" with balance 0.
- AC-174 (UC-12): after app X is removed from the chosen apps, a new notification from X creates no transaction, no queue item and no saved original; transactions recorded from X earlier remain, and its saved originals are still available for re-run until the 90-day deletion.
- AC-175 (UC-12): a notification text caught 90 days ago is still on the phone (in the template preview and for re-run); one caught 91 days ago is gone, and the transaction created from it remains.
- AC-176 (UC-2, NFR): every interface text exists in English, Russian and Ukrainian: a build with a text missing in any of them fails.
- AC-177 (UC-12): on a device that did not catch the notification, an unrecognized item is shown without text, with the mark "text on device <name>", where the name is the catching device's name at the time of the item.
- AC-178 (UC-12, UC-18): a notification about a hold of 45.00 followed by one with the same app, identifier, amount 45.00 and a posting mark — the merge "hold → posting" is offered, and until it is decided the balance changes by 45.00 once. A statement line of 45.00 on the same account 2 days after a hold of 45.00 is offered the same way.
- AC-179 (UC-27, UC-1): the server has no sign-up route and no administrator route: a request to create a user or act as an administrator through the app's server interface is rejected, and the app has no such screens.
- AC-180 (UC-25), the transactions are not included in the freshest balance snapshot: editing an "other income" transaction from 300 to 250 lowers the balance and "can spend" by 50 and changes nothing else. Deleting a transfer of 100 between two everyday accounts deletes both sides and restores both balances.
- AC-181 (UC-25): deleting a cushion withdrawal of 300 is its cancellation: accumulated amount and status return, the reason stays in the history. Editing an expense linked to a yearly event of 300 from 120 to 200 changes "expected → spent" to 300 → 200. Deleting the transaction that paid a mandatory payment makes the payment unpaid again.
- AC-182 (UC-25): in the current period, an expense of 400 "for people / unexpected" (line 300, reserve 100 used) edited to 250 uses the line 250 and the reserve 0. Deleting a debt repayment of 200 returns the counterparty balance by 200. Editing a shared expense from 100 to 80 recalculates the pair balance by the stored shares, and deleting a settlement of 50 restores the shared balance; the joint payer sees both in the history.
- AC-183 (UC-25): deleting an assigned hold of 40 makes it "cancelled by the bank": it stops reducing the available balance and its assignment is removed. Editing either side of an exchange 400 → 9,000 cannot be saved without both amounts; after saving 400 → 8,800 the rate is shown as "22.5 → 22".
- AC-184 (UC-12): user A signs out on a phone, user B signs in on the same phone and binds the same banking app to B's account. A's binding of that app on that phone is unchanged, and B sees only B's binding.
- AC-185 (UC-13): with the silence threshold of 3 days, an app whose last notification was 72 hours ago has no banner; at 72 hours and 1 minute the banner appears.
- AC-186 (UC-7, UC-8): a balance updated exactly 72 hours ago has no "updated N days ago" and "can spend" has no "by the balance as of" mark; at 72 hours and 1 minute both appear.
- AC-187 (UC-1): 4 wrong passwords, then a successful sign-in, then 4 wrong passwords do not suspend sign-in; the same holds when the success is a correct current password in a password change. After a 15-minute suspension ends, one more wrong password does not suspend it again.
- AC-188 (UC-5): with line 300 and reserve 100, an expense of 500 labelled "for people / unexpected" uses the line 300 and the reserve 100; the uncovered 100 reduces "can spend", and the cushion does not change.
- AC-189 (UC-14): "mark as everyday" on a large expense of 250 removes it from the queue without an assignment, and the period's actual everyday spending includes it.
- AC-190 (UC-12): a notification from a banking app that is not chosen is not read: no saved text, no transaction, no queue item.
- AC-191 (UC-14): a waiting large expense of 200 already reduces the balance and "can spend", but is not part of the everyday spending and "for people and the unexpected" hints until it is reviewed.
- AC-192 (UC-4, UC-5): with two closed periods whose actual everyday spending is 100.00 and 100.01, the hint is 100.00 (100.005 rounded half to even); with 100.01 and 100.02 it is 100.02.
- AC-193 (UC-21): an exchange of 400.00 → 9,001.00 stores both amounts exactly: the rate is kept as the pair 400.00 / 9,001.00 (22.5025), not as a rounded number, and the second account's balance grows by exactly 9,001.00.
- AC-194 (UC-15, UC-18): in the AC-138 situation, if the unknown expense of 300 was already reviewed as "other large" before synchronization, the arriving expense is offered for merging with it, and nothing is reduced or counted twice until the user decides.
- AC-195 (UC-26): without a connection the feed shows the mark "data as of <time>" and the offline-saved expense in it, and a refused online-only action shows "server connection needed".
- AC-196 (UC-25, general rule "Account balance", item 4): the account has a balance of 1,000 from a notification at 14:20. Deleting an expense of 240 made the day before and labelled "for people / unexpected" (line 180 and reserve 60 used) leaves the balance at 1,000, returns 180 to the line and 60 to the reserve, creates no item in the "review" queue, and the period's actual everyday spending grows by 240.
- AC-197 (UC-4): a payment of 24 skipped in the current period and then brought back is unpaid and is subtracted from "can spend" again. After the period is closed a skipped payment cannot be brought back.
- AC-199 (UC-25): before confirmation the account deletion screen says that the deletion cannot be undone and that server backups keep a copy for up to 15 days, in the user's language.
- AC-198 (UC-23): A records a shared expense of 100 with "what for" = "Groceries": both see the text. B changes it to "Dinner": both see "Dinner" and a history line "B, <time>, Groceries → Dinner", the balance does not change. A record without "what for" is saved too.
- AC-200 (rule "Contribution deposited", UC-6, UC-9, UC-14): the contribution of a regular period to a savings pot is 300 and nothing is set aside yet. A single credit of 500 to its savings account is assigned to the pot. Without an answer to "where is the money from" it is not saved. With "money from outside" the accumulated amount grows by 500, the undeposited contribution stays 300, "can spend" and "not allocated" do not change. With "a transfer from my own account" the contribution is deposited. Changing the answer and changing it back gives the first numbers again; in a closed period it does not change its snapshot. A debit of 500 that arrives after "money from outside" waits in the "review" queue and changes nothing in the pot; named a transfer to that account there, it becomes one transfer with the credit, from an own account. When money from outside fills the pot, its undeposited contribution is 0.
- AC-201 (UC-22, UC-24): A invites B, who has "Shared expenses" off. B sees a counter 1 at "More", and beside the switch in the settings that A invites them and that it has to be turned on to answer. With two invitations their number is there instead of the login. B cannot answer while the module is off. After turning it on "Answer" under the switch opens the joint payers screen and leaves the switch as it is. B accepts the invitation there, and the counter is gone.

**Added 2027-01-01 (day grid, shorter feed, currency of a ledger, wide window, palettes, APK)**
- AC-202 (UC-3, UC-4): the payout day is chosen in a grid of 31 numbers, 7 in a row. A tap on 20 closes the panel, and the form shows the 20th; closing the panel without a tap changes nothing. After the 31st is chosen, the form says that a short month has its last day instead. For a payment of every period the grid is the same; one on the 31st is due on April 30 in April. For a payment once a year it has 31 numbers until a month is chosen, 30 in April and 29 in February; when the 31st is chosen and then the month April, the form shows the 30th. A specific date is still chosen in a calendar.
- AC-203 (UC-7): the first shortfall is on payout 6 — the list shows payouts 1, 2, 3 and 6 and "Show all 12"; after a tap it shows all 12 in their order. With the first shortfall on payout 2, or with none, it shows payouts 1, 2 and 3. The chart has all 12 in every case. A delayed payout is payout 1. A scenario that is turned on and has its first shortfall on payout 5 does not change which payouts the list shows.
- AC-204 (UC-22, UC-24): each case begins anew. A has the primary currency X and the second one Y with its module on; "Shared expenses" is on for everybody; there is no link and no invitation.
  - B has only Y. A invites B and chooses Y: B sees the currency Y before the answer and accepts, the ledger is in Y.
  - B has only Y. A chooses X: the invitation is rejected with "this person does not have X in the app: choose another currency, or ask them to add it", no invitation is created, and the message names no currency of B.
  - B has only Y, and D has only X. D sees X in the form without a choice and invites B: the message is "this person does not have X in the app: ask them to add it".
  - C has the primary currency Z and the second one Y with its module off. An invitation from A in Y is created; C can decline it at once, and accept it only after turning the module on.
  - B has only Y, A has no account in Y, and an invitation from A in Y waits. A replaces the second currency with Z: B's acceptance is refused with a message that A cannot keep the ledger in Y any more, no ledger appears, and B can decline.
  - B has X and Y. A invites B in X and, before the answer, again in Y: B has one invitation, in Y. An answer from a screen that still shows X is refused with "the invitation has changed", and B can then accept the one in Y. When B has accepted it in Y on another device, the answer to X is refused too, and the ledger stays in Y.
  - B has only Y. A invites B in Y and turns "Second currency" off: B can accept, and A sees the link without amounts.
  - B has only Y and has declined an invitation in Y. "Invite again" sends one in Y.
- AC-205 (UC-23, UC-4): the ledger of A and B is in Y, the second currency of A and the primary one of B, shares 50/50.
  - A pays 200 Y from an account in Y: this balance of A is lower by 200; A's "can spend", forecast and everyday spending do not change; B's everyday spending grows by 100; both see "B owes A 100".
  - B pays 60 Y from an everyday account: B's "can spend" is lower by 60, B's everyday spending grows by 30, none of A's numbers in X changes; both see "B owes A 70". A settlement of 70 Y makes the balance 0.
  - A cannot link a record to a transaction on an account in X. In the ledger A sees that it is not part of the everyday spending, the forecast and "can spend".
  - Another ledger, of A and C, is in X, the primary currency of both, shares 50/50, balance 0. A pays from an account in Y and records 100 X with "From an account in another currency": A's everyday spending, forecast and "can spend" do not change, and the transaction in Y stays as it was. C's everyday spending grows by 50, both see "C owes A 50", and C sees nothing of the choice. A settlement of 50 X with the same choice by A makes the balance 0, and A's everyday spending does not change again. With "No account" instead, A's everyday spending is lower by 50 after the expense and higher by 50 after the settlement, as before.
- AC-206 (UC-2, UC-22, UC-24): A has the primary currency X and the second one Y, without any account in Y. An active ledger with B is in Y, its balance is "B owes A 70". Each case begins anew.
  - A turns off "Second currency": A sees the link, but neither the records nor the balance, and a text says which module to turn on; A's "can spend" and forecast do not change. B adds a record, and A sees it after turning the module on.
  - With the module off A breaks the link: B sees "the link is broken" and the ledger read-only.
  - A tries to change Y to Z in the settings: it is not possible, and the settings name the link as the reason. After the link is broken it is possible. The old ledger is then still there for A, read-only, in Y and with "B owes A 70", also with "Second currency" off.
  - The primary currency X cannot be changed in any of these cases, also after the link is broken.
  - A link made before this rule keeps its currency and balance.
- AC-207 (NFR, window width): at a window width of 1,920 no screen of the app after the sign-in has an empty field at the sides wider than its usual edge, no column is narrower than a phone card, and a long screen scrolls as a whole, not in a frame of the height of a phone. This holds for a section, the page of a payout, the breakdown, a savings pot and a form. No field is wider than 480. With letters of the usual size and at least 4 cards, a content of 799 has 1 column, 800 has 2, 1200 has 3, 1600 and more have 4; with fewer cards there are as many columns as cards, and from 2 columns on each is at least 366 wide. The Tab key and a screen reader go through the same elements in the same order as on a phone. The only exception to this order and to the scrolling as a whole is the editor of a statement template.
- AC-208 (NFR, theme): on device 1 the palette Sea and the mode "dark" are chosen without a connection. They are applied at once and stay after a restart, after a sign-out and on the sign-in screen; device 2 of the same user keeps its own. Changing the palette does not change the mode, and the other way round. On a new device it is Warm road and "as in the system".
- AC-209 (NFR, theme): in each of the 8 variants (4 palettes, light and dark) every pair of a text and its background that the app uses has a contrast of at least 4.5, and icons and focus rings at least 3. An automated test fails when a pair is below.
- AC-210 (NFR, icon): with the switch off the icon is that of Warm road with any palette. On Android the warning is seen before the switch is turned on; it says that the change comes when the app is left, that the app closes then, that what is not saved is lost, and that the shortcut may disappear or move. With the switch on and the palette Forest nothing closes while the app is in use; after the app is left, or the screen is locked, it has the icon of Forest. After turning the switch off and leaving the app it has that of Warm road again. When the change is finished, there is exactly one icon of Vektor in the list of apps. In the web version the icon of the tab changes at once, that of an installed web version stays. On macOS, Linux and iOS there is no switch.
- AC-211 (NFR, icon, UC-12): notification access is given and a banking app is connected. After a change of the icon, also when Android has closed the app and it was not opened again, a new notification of this app is caught and recorded, the access is still given, and the chosen apps, saved notifications, unsent records and the session are in place.
- AC-212 (NFR, size): the APK of a release has native libraries for arm64-v8a only and is not larger than 40,000,000 bytes. It installs as an update over a version that had three architectures, and the data of the app stays.

## 9. Out of scope

- Synchronization with banks via API, Open Banking, banks' personal APIs — and without groundwork "for the future".
- Auto-entry on iOS (Shortcuts "Transaction", FinanceKit). On iOS — only manual entry and import.
- Reading SMS.
- Publishing to Google Play and F-Droid at the start.
- Monte Carlo and probabilistic forecasts.
- A forecast based on 12-month averages.
- The pace "balance ÷ remaining payouts" for "as early as possible" goals.
- Allocating every expense to envelopes and categories, auto-categorization of everyday spending.
- A separate "buffer: live on the previous period's income" entity (if desired — an ordinary savings pot).
- Savings pots without a target amount (except the contingency reserve).
- Investments.
- Shared expenses with people outside the app (for them — the Debts module). A ledger in several currencies or in a currency that one of the two does not have, a change of its currency, and any conversion between currencies in it. Shared access to data, except the pair's shared expense ledger.
- APKs for 32-bit ARM and x86.
- Own palettes of the user; an icon that follows the theme on macOS, Linux and iOS.
- Statement formats MT940, CAMT, OFX, QIF.
- A public template catalog (exchange — by file only).
- Converting the second currency to the primary one by rate for the forecast.
- Open registration on the server; an administrator role and screens in the app.
- Marking a contribution as deposited without a transfer transaction.
- Several payout schedules; forecasting one-off income.
- A desktop client for Windows.
- Migrating data from the previous version.
- Reminders and system notifications, except the warning about notification silence.

## 10. Open questions

None.
