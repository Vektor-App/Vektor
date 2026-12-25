# Vektor — UI

All 42 screens are drawn in every state listed below: light theme for all states, dark for the normal state of each screen.

## Direction

"Warm road", approved by the user on 2026-12-23, light and dark. The forecast chart sits right under the main number, a payout without marks takes one line, red marks only the first shortfall. Rules and palette: `docs/ui/prompt.md`; how it looks: `docs/ui/screens/`.

## Tokens

`docs/ui/tokens.json`: `color.light` and `color.dark` by role, type, radii, spacing, the opacity of hover and press. In Flutter: `ColorScheme` and `TextTheme`, plus a `ThemeExtension` for the roles Material does not have (`sun`, `rail`, `ok`, `warn` and their soft pairs).

## Screens

Frames: phone 390 × 844 (Android, iOS), desktop 1440 × 900 (macOS, Linux, web). Every screen exists on every platform unless the States column says otherwise. "Desktop" in the Frames column marks the screens whose layout changes on a wide window and which get their own desktop artboard; the rest are shown there as a dialog or a centred column of phone width.

States common to all screens, drawn once: offline mark "data as of &lt;time&gt;" and the refusal "server connection needed" (UC-26, AC-195). A state in the table is listed only when it adds something to them.

| # | Screen | UC / AC | Data (design.md) | States | Frames | PNG |
|---|---|---|---|---|---|---|
| 1 | Sign in | UC-1; AC-1, 70, 152, 166 | `LoginRequest`, `SessionPrefs` | empty; prefilled; signing in; wrong login or password; suspended until time; server unavailable; server busy; temporary password expired | phone | `UC-1_Sign_in_*` (9) |
| 2 | New password | UC-1; AC-149, 151, 155 | `changePassword` | forced after a temporary password ("Sign out" under the main button, no arrow); from settings (then "The password is changed" in the settings); rejected with the reason; wrong current password; suspended; server busy | phone | `UC-1_New_password_*` (9) |
| 3 | Setup | UC-2; AC-5, 71 | `Account`, modules, threshold | language (changes the screen at once, before it is saved), currency, time zone; modules; accounts (each can be deleted; without accounts "Add an account" is the main button and "Add later" the second one); threshold; income; notifications offer (Android); resumed at a step; threshold for the second currency; "back" from the second step on, "Sign out" on the first one, another main currency with its threshold, the main currency fixed once there is an account (no mock-ups) | phone | `UC-2_Setup_*` (9) |
| 4 | Feed | UC-7, UC-8, UC-13; AC-4, 8, 55, 57, 128 | `FeedView`, `CanSpendView`, `SyncStatus` | normal; loading (first sync); no accounts; no income; initial period; negative "can spend"; stale balance; payout awaiting confirmation; payout delayed; warnings; offline with unsent records; "N records sent"; "not sent: &lt;reason&gt;"; scenario layer on; second-currency block; suggested payment; the numbers cannot be counted: a sync without a feed; the app is too old to read the feed (no mock-ups); income 0 from a date; forecast without a reserve, set aside by rule, duplicate, posted balance; payout today | phone, desktop | `UC-7_Feed_*` (19) |
| 5 | Can spend breakdown | UC-8; AC-13, 15, 122, 131 | `CanSpendView.terms` | normal; negative; initial period; delayed payout; with debts | phone | `UC-8_Breakdown_*` (6) |
| 6 | Payout details | UC-7; AC-7, 8, 59 | `PayoutView` | future payout; short by N; delayed; closed period "forecast → fact"; list of closed periods; closed period with exchange; with debts | phone | `UC-7_Payout_*` (8) |
| 7 | Confirm payout: income | UC-9; AC-17, 92 | `suggestions`, `Payout` | from a transaction; manual; "no payout"; "is this the delayed payout?" | phone | `UC-9_Income_*` (5) |
| 8 | Confirm payout: close period | UC-9; AC-18, 19, 83 | `ItemMark` | open items; nothing open; carry-over unavailable for a "by a date" pot | phone | `UC-9_Close_*` (3) |
| 9 | Confirm payout: allocation | UC-9; AC-20, 58, 91, 93 | allocation, `Priorities`, `Deviation` | equal to plan; short by N with offered cuts; not allocated N; no payout; after a correction; period with an event | phone, desktop | `UC-9_Allocation_*` (8) |
| 10 | Review queue | UC-14, UC-18; AC-33, 40, 118, 177 | `UserData.reviewItems` | items of each kind (large, unknown discrepancy, own transfer, unrecognized with and without text, "not bound to an account", duplicate, hold → posting); "nothing to review" | phone, desktop | `UC-14_Review_*` (6) |
| 11 | Assign transaction | UC-14, UC-11, UC-20, UC-21, UC-23; AC-29, 86, 107, 134 | `Assignment` | expense; inflow; transfer to savings with a split; from a pot above the accumulated amount; cushion withdrawal with a reason; exchange with the second side missing; module options hidden; second steps: debt, shared expense, settlement, which payment, which event, own transfer with one side | phone | `UC-14_Assign_*` (15) |
| 12 | Quick entry: transaction | UC-15; AC-49, 97 | `RecordTransaction` | default; amount empty; future date; closed period warning; offline (assignments unavailable); transfer (phase 35); saving | phone | `UC-15_Entry_*` (7) |
| 13 | Quick entry: balance | UC-15; AC-80 | `RecordBalance` | default; difference offered for review; positive difference, small and large; the numbers cannot be calculated: without "The app counts" (no mock-up) | phone | `UC-15_Balance_*` (5) |
| 14 | Account history | UC-14, UC-25; AC-121 | transactions of one account, holds | normal; empty; hold "not posted for a long time"; "set aside more than is in the account"; archived | phone, desktop | `UC-14_History_*` (7) |
| 15 | Transaction | UC-14, UC-18, UC-25; AC-112, 183 | `transactionHistory` | normal; merged (unmerge); edit; delete confirmation; deletion forbidden; delete a merged one; "cancel assignment" of an assignment made by a rule (no mock-up) | phone | `UC-25_Transaction_*` (7) |
| 16 | Plan | UC-4, UC-5, UC-10; AC-12 | `PlanItemData`, `hints` | normal; empty; line not set; hint not enough data | phone, desktop | `UC-10_Plan_*` (6) |
| 17 | Plan item form | UC-3, UC-4, UC-5, UC-10; AC-6, 23, 90, 95 | `PlanItemData.validate()` | create; revise with a reason; one-off deviation; validation error; "closed periods are not rewritten"; yearly event; people line for the first time; frequency; payout day; income by rate × hours; delete with a reason; move an event once; reason for quick changes (priorities, hint, account) | phone | `UC-10_Plan_item_*` (15) |
| 18 | Priorities | UC-6 | `Priorities` | normal | phone | `UC-6_Priorities_*` (2) |
| 19 | Plan history | UC-10; AC-96 | `planVersions` | normal; undo available; undo unavailable | phone | `UC-10_Plan_history_*` (3) |
| 20 | Savings | UC-5, UC-6; AC-62, 114 | `SavingsView` | normal; no savings account; no pots; archived pots | phone, desktop | `UC-6_Savings_*` (6) |
| 21 | Savings pot | UC-6, UC-11; AC-27, 30, 85, 130 | `Goal`, `SavingsView` | on track; not on track; reached; deadline passed; "not earlier than in 12 payouts"; archive; delete; spent as intended | phone | `UC-6_Pot_*` (9) |
| 22 | Emergency cushion | UC-6, UC-11; AC-29, 88, 89 | `Cushion`, withdrawals | building; full; recovering; cancel a withdrawal; after money moved from a pot | phone | `UC-6_Cushion_*` (6) |
| 23 | Contingency reserve | UC-5; AC-61, 115 | `reserveEntries` | normal; empty | phone | `UC-5_Reserve_*` (3) |
| 24 | Savings pot or cushion form | UC-6, UC-10; AC-84 | `Goal`, `Cushion` | by a date; as early as possible; cushion with a hint; goal date in the past; edit | phone | `UC-6_Savings_form_*` (6) |
| 25 | Transfer rules | UC-6; AC-82 | `transferRules` | list; empty; form; edit | phone | `UC-6_Rules_*` (5) |
| 26 | Notification sources | UC-12, UC-13; AC-172 | `notificationSources`, `accessGranted` | normal; none connected; access disabled; silent source; one source; not Android | phone | `UC-13_Sources_*` (7) |
| 27 | Connect notifications | UC-12; AC-31 | `NotificationChannel` | explanation; restricted settings; access; battery; access not granted; access granted; choose apps | phone (Android only) | `UC-12_Connect_*` (8) |
| 28 | Import statement | UC-16; AC-36, 98, 99, 154 | `ImportPreview` | choose file; password; wrong password; reading; choose template; preview; unparsed lines; already imported; signature invalid; could not read; too large; done; every line read | phone, desktop | `UC-16_Import_*` (17) |
| 29 | Templates | UC-17; AC-100 | `Template` | list; empty; import from a file; "template not read"; delete; new: which kind | phone | `UC-17_Templates_*` (7) |
| 30 | Template editor | UC-17; AC-39, 101 | `NotificationTemplate`, `StatementTemplate`, `TemplateValidator` | notification form with preview; statement form with preview; JSON text; field error; re-run result; no saved notifications; choose a sample; statement form for PDF | phone, desktop | `UC-17_Editor_*` (10) |
| 31 | Scenarios (module) | UC-19; AC-45, 108 | `ScenarioLayer` | list; empty with an example; form; change "not applicable"; apply with a reason; kind of change; change forms (income, extra expense, contribution, plan item); apply refused "closed periods are not rewritten"; off after apply (no mock-ups) | phone | `UC-19_Scenarios_*` (11) |
| 32 | Debts (module) | UC-20; AC-105, 106, 173 | `counterparties`, `debtRecords` | list; empty; counterparty; overdue; closed; opposite direction warning; add a counterparty; record; archived | phone | `UC-20_Debts_*` (10) |
| 33 | Exchange (module) | UC-21; AC-136, 183 | `exchanges` | form; one amount missing; edit with both amounts | phone | `UC-21_Exchange_*` (4) |
| 34 | Joint payers (module) | UC-22; AC-104, 119, 173 | `pairs` | list; empty; received invitation; invite; rejected; declined; own login; already linked | phone | `UC-22_Pairs_*` (10) |
| 35 | Shared ledger (module) | UC-23; AC-41, 66 | `sharedExpenses`, `settlements`, `sharedHistory` | normal; empty; record form; shares do not add up; settlement; read-only after the link is broken; "deleted account"; one record with history; edit; default shares; break the link; one settlement; delete a record | phone | `UC-23_Ledger_*` (14) |
| 36 | More | UC-24, UC-25 | modules, unsent records count | all modules on; all modules off; unsent records | phone | `UC-24_More_*` (4) |
| 37 | Settings | UC-2, UC-24; AC-87 | `settings` | normal; a tap on a language changes and saves it, without a button; the theme: the one of the system, light or dark, a tap changes it on this device, without the server (no mock-up); main currency: can be changed with its threshold until the first account, then fixed with a line why (no mock-up) | phone | `UC-2_Settings_*` (2) |
| 38 | Accounts | UC-2, UC-25; AC-110, 161 | `accounts` | list; no accounts (no mock-up); form; cannot archive (list of what to change first); nonzero balance confirmation; archived; form with one currency; delete; leaving the form of an account that may have been added (no mock-up) | phone | `UC-25_Accounts_*` (8) |
| 39 | Devices | UC-1; AC-3 | sessions | normal; terminate confirmation | phone | `UC-1_Devices_*` (3) |
| 40 | Data and account | UC-1, UC-25; AC-67, 120, 144, 199 | `export()`, `deleteMe()` | export; exporting; sign out with unsent records; delete account; wrong password; delete: suspended, server busy | phone | `UC-25_Data_*` (8) |
| 41 | Payment in the current period | UC-4; AC-18, 79, 141 | `itemMarks`, `MarkPayment` | not paid, with a suggested transaction; skipped; paid in advance | phone | `UC-4_Payment_*` (4) |
| 42 | Correct a payout | UC-9; AC-93, 117 | `CorrectPayout`, `ReplacePayoutTransaction` | new amount; reason missing; replace the transaction | phone | `UC-9_Correct_*` (3) |

UC-27 has no screens: console only.

"Today" on the artboards is March 3. States that need time to pass (delayed payout, full cushion, withdrawal, reached or expired goal, overdue debt, open items at closing) and examples of other goals are drawn on their own later or earlier date and do not have to match the feed; module screens show the same person with the modules on.

## Components

Names are the same in the mock-ups and in the code. `design.md` §4.6 has no widget classes; the last column names the data each widget shows.

| Component | Where used | Maps to (design.md) | Notes |
|---|---|---|---|
| `SunBlock` | feed, amounts, balances, import preview | `CanSpendView`, main amount of the screen | At most one per screen: the main number; below zero it is `badSoft` with the number in `bad` |
| `AppCard` ("Card" in the prompt) | everywhere | — | Radius 28, no shadow; renamed so as not to clash with Material `Card` |
| `PayoutRoad` | feed, payout | `FeedView.payouts`, `PayoutView` | Vertical line with nodes; first shortfall = red sign, delayed = yellow sign, others = dots |
| `HistoryRoad` | plan history, transaction history, debts, shared ledger, reserve | `planVersions`, `transactionHistory`, `debtRecords`, `sharedHistory`, `reserveEntries` | The same line with small nodes |
| `ForecastChart` | feed | `FeedView`, `ScenarioLayer` | Usual and cautious lines of 12 payouts, zero line, first shortfall |
| `AccountRow` | feed, accounts, setup | `accounts`, `BalanceView` | Name, amount; in the feed the source and time, the holds, the posted balance and "updated N days ago" after 72 hours; in the setup the type and time. An amount is never broken: in a large font its letters get smaller, also in the breakdown |
| `ReviewCard` | review queue | `UserData.reviewItems` | One layout per kind, choices on the card |
| `WarningBlock` | everywhere | warnings, errors, refusals | Tones: info, warn, bad, ok; always an icon and words |
| `AmountField` | quick entry, assignment, forms | money in minor units | The large one stands in a `SunBlock`; its letters get smaller when the amount does not fit, so it is always seen whole |
| `WholeWords` | titles of screens, steps, groups and `WarningBlock`s, "can spend", lines of its terms, the name and the notes of an `AccountRow`, the chosen value of a field | — | With a large font of the system the letters get smaller until the longest word fits, but not smaller than with the usual font |
| `LabeledField` | all forms | — | Label, value, hint or error under the field; arrow = choice from a list |
| `Chip` | filters, choices of 2–4 options | — | Selected = accent fill; a label that does not fit goes on in the next line, its words stay whole |
| `Pill` | states in lists | — | One line, never wraps |
| `ModuleSwitch` | setup, settings, scenarios | modules, scenario on/off | Name and a line of explanation |
| `StepBar` | setup, connect notifications, confirm payout | — | With "Step N of M" in words |
| `EmptyState` | all empty states | — | Title, a line, one action |
| `TemplatePreview` | template editor | `NotificationParser`, `StatementParser` | The sample with recognized parts marked, and the result |
| `BottomBar` / `SideBar` | main sections | — | Phone / wide window; the section that is open has a fill: `accentSoft` / `surface` |
| `MainButton` | the main action, at the bottom | — | Height 56, radius 28; `accent`, or `bad` for a deletion; one per screen, with a `ButtonNote` above it while it cannot be pressed |
| `SecondaryButton` | an action inside a card, such as "End" of a device | — | `accentSoft`, sides 18 |
| Text button | second actions, actions of a `WarningBlock` | — | No fill, sides 12: the text is in line with the texts around it, the highlight goes 12 beyond it |
| Icon button | back, delete | — | 24 or 32 in a circle of at least 44 |
| `Entry` / `ChoiceOption` | "More", settings / long lists | — | Lines of a card / of a list; highlight of radius 20, sides 12 / 20 |

How they look, with all their states: [light](ui/components/light.png), [dark](ui/components/dark.png). The pictures are taken of the real widgets; after a change take them again, in `app/`: `VEKTOR_SHOWCASE=../docs/ui/components flutter test test/ui/states_test.dart`. The same test checks the colours, shapes and paddings below in CI.

## States

One place sets them, `controlStyle` in `app/lib/src/ui/theme.dart`; screens do not. See the pictures: [light](ui/components/light.png), [dark](ui/components/dark.png).

| State | Look |
|---|---|
| Hover | A layer of 8 % (`state.hover`) in the colour of the content: `accent`, on a filled button the colour of its text, in a `WarningBlock` its tone |
| Press | The same layer of 12 % (`state.press`) instead of the one of hover; no ripple |
| Keyboard focus | A ring of 2 in `accent`, without a fill: on the edge, around a filled button or chip outside with a gap of 2 |
| Disabled | Text `muted`; what has a fill gets `line`, the selected chip `muted` with the text in `surface`. Fields, chips and buttons of the content are disabled while a command runs or its answer is unknown, the fields of the sign-in and of a new password while it runs. So is "Keep" beside a deletion or the end of a session: it may have happened already |
| Selected | Chip `accent`, bottom bar `accentSoft`, side bar `surface`, line of a list a check mark |
| Error | A border of 2 in `bad` and a bold text under the field; with the focus the border is `accent`, the text stays. At the sign-in and in a new password the field with the error gets the focus after a refusal, so it can be corrected at once; a refusal that no field can correct, such as no connection, moves no focus. After every refusal its message is seen whole, also above the keyboard: the screen scrolls to it, a text under a field comes with its field. When the message and the field with the focus do not fit together, the message is shown, and the field as soon as something is typed (`SeenWhole`) |
| Field | Hover: the fill is `accentSoft`; press on one with a list: 12 % on top of it |

The highlight has the shape of its control: buttons 28, chips and sections 22, lines and fields 20, icons a circle. From its side edge to the text there are at least 12, and all of it can be pressed. In the bottom bar there are 3, five names have to fit in 320. Text has a contrast of at least 4.5 in every state, icons and rings 3.

## Copy

Texts quoted in the spec are used word for word and are not repeated here. The rest was written for the mock-ups; the PNG files show each text in place. Texts that explain a rule:

| Screen | Text |
|---|---|
| Sign in | "The road from payout to payout"; "There is no sign-up here: the account is created by the administrator of the server."; server busy: "This attempt was not counted." |
| New password | "At least 10 characters, not the login and not the temporary password."; no warning about other devices (UC-1) |
| Setup | "Start with the basics"; "Add what you need. You can change this later in settings."; "What is a large expense for you?"; "When and how much?"; "Let the balance update itself" |
| Connect notifications | "What the app will read"; "Allow restricted settings"; "Give access to notifications"; "Keep the app awake"; "Choose banking apps" |
| Import | "The file stays on this device. Only transactions, the balance and the file name go to the server."; "It is not saved: you enter it for each import." (password); "No template fits this file" |
| Templates | "A template tells the app where the amount, the date and the balance are."; delete: "Recorded transactions stay. New notifications of this app will go to review as unrecognized." |
| Template editor | "What is recognized"; "Save and run again on saved notifications"; "For those who know regular expressions. The form shows the same template." |
| Scenarios | "Scenarios do not change the plan"; empty: "What happens if you work less?"; "One change is ignored. It is not counted in the feed and will not get into the plan." |
| Debts | "It is in the forecast, not in “can spend”."; "The repayment is out of the forecast until you set a new date." |
| Exchange | "Both real amounts are needed."; "A separate line of the period, not everyday spending." |
| Joint payers | "Only the shared ledger is visible to the other."; "Sam will see only the shared ledger, nothing else." |
| Shared ledger | "Not part of “can spend”"; "The history stays for both of you, new records are not possible."; "The shares are 90.00, the expense is 100.00" |
| Settings | "A module that is off hides its data and does not delete it." |
| Accounts | "This account cannot be archived yet. Change these first:" |
| Data and account | "One JSON file with everything … Notification texts are not in it: they are only on the phone."; "Everything is deleted from the server, and all devices are signed out." |

Android system notification for a silent source (UC-13): title "No notifications from <app> for N days", text "Check access or enter the balance."

Russian texts are written with the code (string catalogue); labels run 20–30% longer, so they may wrap, buttons must not clip.

## Source

Design artifact [Vektor](https://claude.ai/artifact/Qwafx1rwUQhY2i36pxsYsX), last transfer 2026-12-23 (all four parts).

## Where the code differs from the PNG on purpose

- Every disabled main button has a line above it that says what is missing ("Choose the main currency.", "Enter an amount above zero.", "Enter what is on it, 0 is fine.", "Enter a name.", "Enter the server address.", "Enter the login.").
- `UC-1_New_password_forced` and the other forced states: no arrow, "Sign out" under the main button.
- `UC-2_Setup_accounts`: a button to delete each account.
- `UC-2_Settings_normal`: a row "Theme" under "Language".
- `UC-2_Settings_normal`: the value stands in the line of the name, above the note, and goes under the name when there is no room.
- The lists of currencies and time zones have no mock-up: a currency has its name under the code, the search of the time zones says that the names are English.
- The section that is open has a fill in the bottom bar, not only a colour.
- A field with an error has the border of the focus while it is being corrected.
- `UC-6_Savings_*`: until the priorities and the rules (phase 36) there are no "Transfer rules", and until archiving no "Archived". The whole card of a pot opens it and has an arrow. "Set aside more than is in the account" has "Enter balance". Without a connection the amounts stay, and a line says that the savings need it.
- `UC-6_Savings_no_account`: "Create a savings account" opens the form of an account with that type chosen. With an account and no pots, "Add a savings pot" is the main button and the cushion a row under it.
- `UC-6_Pot_*`, `UC-6_Cushion_*`: no "Archive", "Record the purchase" and "Take money out" until their phases. A pot without transfers and spends has "Delete the savings pot", which undoes its creation as in the plan history, and says that this is also how the opening amount is corrected; any other pot says that both come later. A full pot and "Set aside more than is in the account" say that spending from a pot cannot be recorded yet. "Move the date" asks the day first and opens the form with it, "Reduce the amount" opens the form at the amount. "Record a transfer" is the main button only while something is left to set aside, and a line above says that the money is moved in the bank first. The history has the transfers and the opening amount; "Change where it goes" opens the split again, also to make it a plain transfer. When the money is spent already, the refusal names the pots.
- After a lost answer the forms of a pot, of the cushion and of a transfer ask before they are left, like the form of an account. A transfer that was shared out closes its entry too, so it is not entered twice (no mock-up).
- `UC-6_Savings_form_*`: "Already set aside" (the opening amount) is only in the form of a new one. The block with the contribution and the date is counted on the device from the payouts of the feed; it says that there has to be enough money, because priorities are not looked at. The hint of the cushion has "Use it as the size".
- `UC-7_Feed_*`: a contribution that is not set aside is a yellow row under the accounts and opens the entry of its transfer. A pot that is not on track has a red block with "Open the savings pot". A payout has the marks "Laptop: reached" and "Cushion full".
- `UC-7_Feed_*`: the numbers cannot be calculated (no mock-up). Instead of every number a red block "The numbers cannot be calculated", "The total is too large: one of the accounts probably has extra digits. Enter the right balance of that account.", with "Enter a balance" and "Open the accounts". The breakdown shows the same.
- `UC-7_Feed_*`: the saved feed is of a newer version (no mock-up). Instead of every number a yellow block "Update the app", "The feed comes from a newer version, this one cannot read it.", also in the breakdown.
- `UC-7_Feed_no_income`: the title is "Set up payouts to see the forecast" with one button "Set up payouts", also in the Plan section ("Start with your income"). It opens the form of the setup.
- `UC-2_Setup_income`: the payout day, its account and both incomes on one screen, "Later" is the second button. Without an account it asks for one first. What is saved already is not asked again. The form and both buttons take the height of 844, so "You stopped here last time" is not above it.
- `UC-10_Plan_item_income`, `UC-10_Plan_item_payout_day`: the forms of a change always have a reason. "Save the change" stays above the keyboard, like "Save" of an entry; so does the button of the setup. "From" is the next payout at first and cannot be before the current period. Another payout day says which date stays and which one is the next.
- `UC-10_Plan_*`: each item shows the changes planned for later, also a deletion. The payments stand in the order of their names, the events in that of their next dates; an event that does not repeat goes when its period is closed. The order of priorities comes with phase 36. Two columns when the section is at least 828 wide: the total, the payouts, the everyday spending, the line and the history on the left, the payments and the events on the right.
- `UC-10_Plan_*`: "Each payout has to cover" is the sum for the next payout of the payments of every period, the everyday spending and the line. A payment counts as on the server: as it is on its own day in the period that begins with that payout. It is there when at least two of them are planned. It says "Without yearly events." and "Without payments that do not come every period." only when the plan has such.
- `UC-10_Plan_normal`: "Contingency reserve" with its amount stands in the card of the line and opens the reserve. A line that begins later says "It counts from the next payout on."
- `UC-10_Plan_line_not_set`: the warning stands in the card of the line. It is there only while there is a forecast.
- `UC-10_Plan_item_people_line`: the first amount and the account of the reserve are two commands. When an account is in the plan already, saved here before or by another device, it cannot be chosen again here: it changes on the screen of the reserve. The button is "Save".
- `UC-10_Plan_item_event`: an event of this period whose day has passed counts too. The list of months begins with the first one of this period and has 24. "From" of a change is today, or the day of the event of this period that has passed; under it "It counts from the event on Mar 9, 2027." A change after an event that does not repeat is an error, because it would not count. Under the day of an event with a date stands the payout that it is subtracted from, or that it is in this period; nothing when the forecast does not reach it.
- `UC-10_Plan_item_delete`: a screen of its own, opened with "Delete from the plan" under the form of a payment or an event. Until the day of the deletion the item can still be changed, and its form says from when it is deleted. The everyday spending, the line, the payouts and the account of the reserve have no such button: they are changed, not deleted.
- `UC-10_Plan_history_*`: "Undo" stands at the last change of every item that no period was closed after, not only at the newest one, and asks first: an undo cannot be undone. An undo is a line of its own, "Everyday spending, undone", with was → became. The note "Undo is available until the next period begins." is there when nothing can be undone. After an app update, until the next sync, there is neither. Undoing what was added says that it goes from the plan; without the payout day or the income there is no forecast, and a block warns of it; the reserve stays and goes to the account of the payouts. Of a change only the parts that differ are shown. The priorities are left out until their phase (36). A changed goal or cushion has its date before and after, when both are known and differ.
- `UC-5_Reserve_*`: the expenses of this period with what each was covered from: "Dec 19, from the line 300.00, from the reserve 100.00, not covered 50.00" (no mock-up). The history has the periods, "Not covered by the line" and "Correction of a closed period". Another account needs a reason, like every change of the plan (no mock-up).
- After a change of the plan the screen closes, and a line at the bottom says "The plan is saved", "It is deleted from the plan" or "The change is undone" (no mock-up). It goes when another screen opens, so it never covers its button. After a lost answer to a new payment or event the fields are locked and the button is "Try again": the same command is sent, so nothing is added twice.
- `UC-10_Plan_*`: a card "Payments of this period" ("Payments of the month ahead" without a payout schedule) with the state of each payment. It opens the payment, also one that is skipped or paid; the card "Mandatory payments" opens the plan of it. An unpaid payment also opens from "What it is made of".
- `UC-10_Plan_normal`: under the everyday spending a line "Spent since Nov 15" with the actual amount. Below zero it says that more came back than was spent, above the plan by how much. "Use it as the new amount" is there only for a hint above zero that is not the planned amount already; it opens the form with that amount, because a change needs a reason.
- `UC-10_Plan_item_create`: how often is chosen with chips on the same screen, not on one of its own. A line says when the first payment is. A new payment without its own first day begins today; when its day of this period has already passed, a block says so, and "Count it too" begins the payment on that day; not for a day on or after a late payout, which is of the next period. Certain dates begin with the first of them, so one in the past of this period counts too.
- `UC-10_Plan_item_revise`: "From" is the next payout at first, or the first day of the payment when it is later. A new date before the day of the change is an error, because it would not count. "Only for this period" comes with phase 42.
- `UC-10_Plan_item_revise`: "30.00 more with each payout" is there for the everyday spending, the line and a payment of every period without an end. What becomes of the first shortfall is there only when the change begins with the next payout or later: before that the current period changes too, and only the server can count it. A payment on another day has no such line either.
- `UC-4_Payment_*`, `UC-7_Feed_payment_suggested`: the transaction has its name and account or "Expense on Card", its time and amount, but not its source. "The plan has 24.00 on Mar 5." is there only when the amount or the day differs. While the transaction is not on this device, nothing is asked. "Choose another transaction" opens a list with a search, the last one first (no mock-up): every expense in the primary currency without an assignment, or with "everyday", that is not a side of a transfer. When nothing looks right it is "Choose a transaction". A paid payment shows its transaction in the same card (no mock-up).
- `UC-7_Feed_payment_suggested`: after "Yes, paid", or the same on the page of the payment, the offer turns into "The Internet payment is marked as paid" with "Undo", until the user leaves the app or does something else (no mock-up). The offers are in the order of the dates of the payments.
- `UC-4_Payment_*`: a paid payment has "Mark as not paid" (no mock-up). After a mark the screen closes, and the state is seen in the list. When the payment is not in the period any more, the screen says so and has no buttons.
- `ForecastChart`: the usual line is solid, the cautious one dashed, each has its name and last amount in words; the first shortfall is a dot, a red month and a red block under the chart. A screen reader gets one sentence with both corridors. A single payout has no lines.
- `PayoutRoad`: the title is "Free after the payout", not "Payouts": the amounts are what is free, not the size of the payout. Two columns, cautious and usual; when they do not fit, the amounts stand under the date with their names. The first payout is open, any other opens on a tap. Red marks only the first shortfall, a small dot is a payout without remarks, instead of green flags.
- `UC-7_Feed_*`: the chart says "Forecast without a contingency reserve, most likely overstated" only while the line is not set, with "Set the amount", which opens the form of the line. "Debts are not subtracted yet." is always there until the forecast subtracts them (phase 62).
- `UC-7_Payout_*`: the lines go from what is free before the payout to what is free after it and always add up. The first payout starts from "You can spend before it" less the everyday spending that is still ahead. While some records are not sent, "can spend" has them and the forecast does not: then the line is "Free before", and a block says so, also at the chart.
- `UC-7_Payout_delayed`: no button until the payout can be confirmed (phase 41).
- `UC-7_Feed_no_income`: with payments in the plan the line under the number is "In everyday accounts, less the payments of the month ahead", with events or the reserve too "In everyday accounts, less the plan and the reserve".
- `UC-8_Breakdown_*`: without income "Not counted here" names only the money that others owe.
- `UC-1_Devices_*`: another device has only the day it was last seen, because the server tells it once a day. This device says "now".
- `UC-7_Feed_*`: a period of more than 62 days has no dots of the days, they do not fit.
- `UC-7_Feed_negative`: "What it is made of" stays under the terms, because the lines of each term are only there.
- `UC-7_Feed_payout_today`, `UC-7_Feed_payout_delayed`: until the payout can be confirmed (phase 41) there are no buttons; on the day itself a line says "The payout is expected today".
- `UC-7_Feed_*`: the holds and the posted balance have a line each under the source and time. "What it is made of" is under "until payout", not beside it: together they do not fit on a phone in Russian or with a larger amount. A statement has only a day. The accounts are in the order everyday, savings, then by name.
- `UC-7_Feed_loading`: the yellow block with "Loading your data", without grey bars: the feed is read from the device in a moment. The first sync has its own screen.
- `UC-7_Feed_desktop`: two columns when the section is at least 828 wide: "can spend", notes and accounts on the left, the chart and the payouts on the right.
- `UC-7_Feed_offline`: under the period a line "Provisional: not everything is sent yet" while the numbers have records that the server does not have, with or without a connection; also in the breakdown. The records themselves come with the list of unsent ones (phase 57).
- `UC-7_Feed_reconnected`: a refused record has the amount, the time and the account while it is in the list, but no name: an entry by hand has none. A refused balance starts with "Balance". It is shown also when there are no numbers or accounts, until "Discard", and it lies above "can spend", not under it: on a small phone in a large font it would be below the edge. The reason is that the account was deleted or archived, that the time has not come yet, or that the server has not accepted it; under the record it says what to do: enter it again, for the time also check the clock of the device. "Discard" asks first, because this device has the only copy. Two and more are one block "Not sent: 3 records" with "Show the records", so that the main number stays in sight. In a large font (more than 1.3 times) that block is one line that opens when it is pressed, without a button.
- `UC-7_Feed_reconnected`: a record of the review queue that another device was faster with has a neutral block "Already reviewed on another device" under "can spend", after "40 records sent". It need not be entered again, so "Discard" does not ask. It is not counted in "Not sent".
- `UC-7_Feed_reconnected`: "40 records sent" stays until the app is left or a new record is made, there is no button to close it. It is shown also when there are no numbers or accounts.
- The numbers cannot be counted (no mock-up): while a record is not sent, a block above says that it is saved on this device, because no number changes.
- `UC-15_Entry_*`, `UC-15_Balance_*`, `UC-25_Transaction_edit`: an account that was shown is never replaced by itself. When it is deleted or archived meanwhile, the field says so and another one has to be chosen; when no account is left, the screen says that instead. An edited transaction shows its account as it is now, also when another device has moved it, until another one is chosen. Only the account of an edited transaction can stay, also in the archive.
- `UC-15_Entry_*`: "What it is" has only "Everyday" and "Review later", until the other assignments (phase 43). A transfer has "From", "To" and "When"; to an account with pots it goes on to "Where does it go?" (`UC-14_Assign_*` with a split), or is saved with "Just a transfer, not for savings". What is not set aside yet is filled in. The parts must add up, else "Save" says how much is missing. A repeated send has the same moment, so the transfer is recorded once.
- `UC-15_Entry_*`, `UC-15_Balance_*`: the amount has the focus at once, so an entry is "+", the amount and "Save", or Enter. "Save" stays above the keyboard of a phone and the rest scrolls, also the button under it. When less than 140 (times the size of the font) is left above the keyboard, such as on a phone on its side in a large font, "Save" scrolls too, so the amount is not covered. Why it cannot be pressed stays with it from 180 on.
- `UC-15_Balance_*`: opened from an entry, it lies over it: "back" returns to the typed amount. "Save" closes both, so the same expense is not counted twice.
- `UC-15_Entry_offline`: "Saved on this device, sent later", also at a balance; an entry says that a transfer needs the connection. A transfer cannot be saved then and says why.
- `UC-15_Entry_*`: "When" opens the calendar and then the clock of Material (24 hours), whose text grows at most 1.3 times: larger days would not fit. Under 360 wide it does not grow, and the time is typed instead of chosen on the clock face, where the hours would cover each other; the button at the fields brings the clock face back. Without a choice it is the moment of saving. A time that has not come yet, also a later one of today, is an error at the field and cannot be saved.
- `UC-15_Entry_closed_period`: only a regular period has closed ones before it.
- `UC-14_Review_*`: until the other assignments (phases 34, 43) a card has "Mark as everyday" and "Keep as large", for an inflow "Other income", and "Edit" when it was entered by hand; that screen then has "Delete" too. The name of an unknown difference is "Not accounted for", as in the history.
- `UC-14_Review_*`: a transfer shows "Card → Savings" instead of its name and one account, and next to "Keep as a transfer" has "They are different transactions", which opens the deletion of the transfer. Only when both sides were entered by hand: the others cannot be deleted.
- `UC-14_Review_*`: a card says why it is there (the threshold, or the balance), that it is in the everyday spending now, and which choice changes that; an inflow lowers the everyday spending, like a refund. One below the threshold says that it still waits: its amount or the threshold was changed, or the user has left it for later. On a savings account it says that the everyday spending does not change. For an account in the archive it says nothing about the everyday spending: the server counts only active ones. A difference also says that a forgotten record helps only with the time it was paid: after the balance before, and not "now", which is after this one.
- `UC-14_Review_*`: after a decision a green line "-240.00: kept as large" with "Undo" stands in the place of the card, until the user leaves the section. While a decision is sent, the buttons of all cards are disabled; a mistake after that is undone. After the last decision "Nothing to review" stands above the lines, and the title has no "Say what they were". When it had been decided before, here or on another device, the line is blue and says what the transaction is now. After "Undo" the card says "It waits for review again."
- `UC-14_Review_offline`: the items stay cards, without buttons, and "Undo" is disabled; the block says that both need the connection. After an update of the app, until the first connection, the section says that the transactions are not loaded yet, and the feed has no button to it. What was entered without a connection is not in the queue yet: a block says that it appears here when it is sent.
- `UC-14_Review_desktop`: one column, until there are the kinds of the second one (phases 49, 50).
- Navigation: the number of what waits is at the icon of "Review", more than 99 is "99+". A screen reader hears it with the name of the section.
- `UC-15_Balance_large_difference`, `UC-15_Balance_positive_large`: "Save and review" opens the queue over the feed. Without a connection there is one button "Save": the difference gets into the queue only when it is sent. The text says "at or above your threshold", because an equal amount is large too.
- `UC-15_Balance_*`: a small difference on a savings account has no block, it is not everyday spending.
- `UC-14_History_*`: opened from a row of the accounts, in the feed and in "More". No "Archive" and "Delete the account": they are in the list of accounts. An unsent record is not in the list, while offline a block says so. After an app update it says that the transactions are not loaded yet, until the first connection. From 828 wide the days are on the right.
- `UC-25_Transaction_*`: what cannot be corrected has no buttons, a block says why: a discrepancy, not posted yet, not entered by hand, a side of a transfer, joined with others, a payout, a paid payment (with what to do in "Plan"), or another kind. "Recorded" in the history has the source, but no time: the replica does not have it. The last change is first.
- `UC-15_Entry_*` (no mock-up): when an entry of this device becomes a transfer with another transaction by itself, a blue block says "Joined into a transfer: 30.00" and between which accounts, with "Open" and "Hide". It is in the feed and on the screen of every account, and it comes when the server has the entry, so without a connection only later. It stays until one of the two is pressed. Of what another device has entered nothing is said.
- `UC-25_Transaction_*`: a side of a transfer is "Transfer to Cash" or "Transfer from Card" instead of "Expense" or "Income", a side alone is "Transfer"; the name of a shop stays. The transaction has the line "Other side: Card → Cash, Dec 23", with the day of the other side. The arrow is an icon, a screen reader says "from Card to Cash". The block says why the two were joined and what to do when they are different transactions, or when the amount or an account is wrong.
- `UC-25_Transaction_delete`: of a transfer with both sides. When another device has joined or changed it meanwhile, a block says so and the new side is shown; the button works again at once. When the savings cannot be changed any more, the text depends on the reason: of money that is spent it says to delete that transaction first, of a goal that is not in the plan any more that the transfer stays.
- `UC-25_Transaction_*`: "Back to review" undoes a decision of the review also after its section is left. Only what was decided there has it; without a connection it is disabled and says why. Then, and for everything that waits, a block says "Waits for review". When another device has decided differently meanwhile, nothing is undone and a block says what the transaction is now.
- `UC-25_Transaction_edit`: the amount has no sign, and an expense does not become an income: for that it is deleted and entered again, a line under the amount says so. Only the changed fields are sent, so an edit of another field on another device stays. The kind stays with any amount. "Done" and Enter in the amount only close the keyboard, unlike in the other forms: "What will change" is under it. When another device deletes the transaction, its screen and this one say so at once, without buttons.
- `UC-25_Transaction_edit`, `UC-25_Transaction_delete`: "What will change" shows the balances "was → becomes" before it is saved. When a balance is later than the transaction, it stays, and the text says from when it is. Both need the server; after a lost answer the fields are locked and the same command is sent again.
- `UC-8_Breakdown_*`: an event has its name, its day (the name of the month when only that is known) and "spent 120.00 of 150.00", the line "300.00 for the period, spent 120.00", the reserve its account, which opens the reserve.
- `UC-8_Breakdown_*`: each payment has its name, its day and an arrow. While the payout is delayed, the note under the terms says that the payments from its date on are not subtracted.

## Known gaps

- Navigation is not part of the spec, it is set here: bottom bar Feed · Review · Plan · Savings · More on the phone, the same items as a side bar on desktop, and a separate add button on the feed (AC-49, at most 3 taps).
- `UC-12_Connect_choose_apps`: the line under each app ("2 notifications today", "last on Mar 2", "no notifications yet") is not built, because notifications of unchosen apps are not read (UC-12). The list shows names only.
