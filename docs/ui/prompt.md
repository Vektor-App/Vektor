# Vektor — design prompt

## Goal

Vektor is a personal finance planner for a person with irregular income. It shows the future by payouts: what stays free after each of the next 12, when savings goals are reached, where money falls short. On the main screen the person should feel "I know how much I can spend today, and I can see the road ahead", not "I am being audited".

## Audience

One person with floating payouts, on the phone, several times a week for under a minute; once a month on payday for up to 10 minutes. They do not record every expense. Desktop and web are used for statements, templates and plan changes.

## Platforms and frames

- Phone 390 × 844. A longer screen is drawn at its full scroll height.
- Desktop 1440 × 900 for the screens marked "desktop" in `docs/ui.md`: side bar instead of the bottom bar, content in two columns, no stretched phone cards.
- Light and dark themes. Every screen is drawn in light; dark is drawn for the normal state of each screen.

## Visual direction

"Warm road", refined: `docs/ui/screens/UC-7_Feed_normal.png` and `UC-7_Feed_normal_dark.png` are the reference. Match them.

| Role | Light | Dark |
|---|---|---|
| bg | #FBECE6 | #1C111E |
| surface | #FFFFFF | #2B1C2E |
| line | #EED6CD | #47324A |
| rail (payout road) | #E3BFB3 | #644767 |
| text | #3A1A35 | #FBEFF3 |
| muted | #74546C | #C3A9BF |
| accent / onAccent | #6D2460 / #FFFFFF | #F2B5E1 / #2C1029 |
| accentSoft | #F6DDEA | #4A2B47 |
| sun / onSun | #FFC95C / #3A1A35 | #F5BC4B / #3A1A35 |
| sunSoft / sunDeep | #FFF0CF / #E79A17 | #48351C / #E79A17 |
| ok / okSoft | #1F6A45 / #DDF0E2 | #86D9A9 / #1F3F2F |
| warn | #8A4300 | #FFCB7D |
| bad / badSoft | #B02318 / #FFE0DA | #FFA195 / #4E2529 |

- Type: Nunito 400–700 (it has Cyrillic), tabular figures. Sizes: 60 main number, 44 block number, 28 screen title, 22 section, 18 card title, 16 and 15 body, 14 secondary, 13 chart labels.
- Density: low on the feed, medium on lists. List rows at least 44 high.
- Radii: 32 sun block, 28 cards, 20 inner blocks, half the height for buttons, chips and amount fields. No shadows.
- One sun block per screen at most: it carries the screen's main number. Screens without a main number have none.
- Red is for the first shortfall, errors and destructive actions only. Later negative numbers stay muted. State is never shown by colour alone: icon or words go with it.

## Signature: the payout road

The list of payouts is a vertical line with nodes, like a commit history. A payout without marks is a small dot and one line: date, cautious, usual. A reached goal is a green node with a flag, the first shortfall a red node with a warning sign. The first payout is expanded; any other expands on tap. Plan history, transaction history and shared ledger history use the same line with nodes.

## Screens

All rows of the Screens table in `docs/ui.md`, one artboard per "screen — state", named `UC-n <Screen> — <state>`. Order of importance on the key ones:

1. **Feed:** "per day" large, days left, "until payout" with a link to the breakdown → review count → chart of 12 payouts with the first shortfall under it → accounts with source and time, holds, contributions not set aside → payout road. While a payout is delayed there is no "per day": "payout delayed, until payout: X" takes its place.
2. **Can spend breakdown:** the result, then each term with its amount and items.
3. **Confirm payout:** three steps, income → close the period → allocation. Received amount, items in the order of priorities with editable amounts, shortfall or surplus, one main action.
4. **Review queue:** cards by kind; the choices are visible on the card, no extra screen for simple cases.
5. **Quick entry:** amount first, account and time prefilled, at most 3 taps from the feed.
6. **Savings:** each pot with account, accumulated of target, this period's contribution (deposited or not), date.
7. **Import preview and template editor:** dense lists; the sample and its result are visible while a field is edited.

## Content

- Invented data only, the same person throughout: payouts on the 15th, usual 2,800 and cautious 2,400; today March 3; accounts Everyday card, Cash, Savings account; goals Summer trip (1,200 by Jul 1) and Laptop (900, as early as possible); cushion 3,000. No currency sign; with the second currency on, its code stands in the labels ("Amount, CZK"), see `docs/ui.md`. No real banks or shops.
- Numbers follow the formulas of `docs/spec.md` (UC-7, UC-8) and agree between screens.
- Error and empty-state texts are taken word for word from `docs/spec.md`.
- Interface language of the mock-ups: English. Leave room for Russian, which runs about 20–30% longer: labels may wrap to two lines, buttons must not clip.

## Constraints

- Contrast WCAG AA; touch targets at least 44 × 44.
- Colours, type, spacing, radii only as CSS custom properties, named by role as in the table above: tokens are taken from them.
- One name per component everywhere: SunBlock, Card, PayoutRoad, ForecastChart, AmountField, Chip, Pill, AccountRow, ReviewCard, WarningBlock, BottomBar, SideBar.
- Buildable in Flutter widgets: no backdrop blur, no blend modes, no CSS-only effects.
- No screens for UC-27, no sign-up, no administrator screens.
