import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../app_card.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../read_whole.dart';
import '../reserve/reserve_screen.dart';
import '../screen_layout.dart';
import '../section.dart';
import '../sun_block.dart';
import '../theme.dart';
import 'above_balance.dart';
import 'archived_pots_screen.dart';
import 'cushion_form_screen.dart';
import 'goal_form_screen.dart';
import 'pot_card.dart';
import 'pot_screen.dart';
import 'rule_text.dart';
import 'rules_screen.dart';
import 'savings_text.dart';

/// Two columns: each is at least as wide as a phone.
const _twoColumnsFrom =
    2 * Section.width + AppSpace.cardPadding + 2 * AppSpace.screenEdge;

/// The emergency cushion, the savings pots and the contingency reserve (UC-6).
class SavingsSection extends StatelessWidget {
  const SavingsSection({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (_, planItems) => StreamBuilder(
      stream: data.transferRules,
      builder: (_, rules) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final items = planItems.data;
          if (shown == null || items == null) {
            return Section(title: AppLocalizations.of(context).savings);
          }

          return _build(context, shown, items, rules.data ?? const []);
        },
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    FeedData shown,
    List<PlanItem> items,
    List<TransferRule> rules,
  ) {
    final texts = AppLocalizations.of(context);
    final FeedData(:feed, :accounts) = shown;
    final today = dayOf(shown.now);
    final isOffline = shown.offlineSince != null;
    final hasAccount = accounts.any(
      (account) => account.type == AccountType.savings,
    );
    final views = feed?.savings ?? const <SavingsView>[];
    final reserve = feed?.current.reserve;
    final idleRules = rules
        .where((rule) => ruleIdleText(texts, rule, shown) != null)
        .length;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    void handleAdd() => open(
      GoalFormScreen(data: data, currency: currency, timeZone: timeZone),
    );

    final start = [
      if (isOffline) OfflineMark(shown: shown),
      if (feed == null)
        NoFeedBlock(
          isUnreadable: shown.isUnreadable,
          data: data,
          currency: currency,
          timeZone: timeZone,
        ),
      if (views.isNotEmpty)
        _Total(
          views: views,
          reserve: reserve,
          accounts: accounts,
          currency: currency,
        ),
      for (final warning in feed?.warnings ?? const <Warning>[])
        if (warning is SetAsideMoreThanBalance)
          AboveBalanceBlock(
            data: data,
            currency: currency,
            timeZone: timeZone,
            warning: warning,
            accounts: accounts,
          ),
      if (!hasAccount)
        EmptyState(
          title: texts.savingsNoAccount,
          text: texts.savingsNoAccountText,
          action: (
            label: texts.savingsCreateAccount,
            onPressed: () => open(
              AccountFormScreen(
                data: data,
                currency: currency,
                type: AccountType.savings,
              ),
            ),
          ),
        )
      else if (views.isEmpty && feed != null)
        EmptyState(
          title: texts.savingsNoPots,
          text: texts.savingsNoPotsText,
          action: (label: texts.savingsAdd, onPressed: handleAdd),
        ),
    ];
    final pots = [
      for (final view in views)
        PotCard(
          view: view,
          name: targetName(texts, items, view.target),
          accountName: accountName(texts, accounts, view.accountId),
          today: today,
          onTap: () => open(
            PotScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
              itemId: view.itemId,
            ),
          ),
        ),
    ];
    final hasCushion = planItemOf<Cushion>(items, today) != null;
    final archived = items.where((item) => item.isArchived).length;
    final rows = [
      if (hasAccount && feed != null && !hasCushion)
        Entry(
          title: texts.savingsCushionSetUp,
          text: texts.cushionWhat,
          onTap: () => open(
            CushionFormScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
            ),
          ),
        ),
      if (reserve != null)
        Entry(
          title: texts.breakdownReserve,
          text: texts.breakdownOn(
            accountName(texts, accounts, reserve.accountId),
          ),
          value: moneyText(context, reserve.amount),
          onTap: () => open(
            ReserveScreen(data: data, currency: currency, timeZone: timeZone),
          ),
        ),
      if (views.isNotEmpty || rules.isNotEmpty)
        Entry(
          title: texts.rules,
          text: [
            texts.rulesCount(rules.length),
            if (idleRules > 0) texts.rulesIdle(idleRules),
          ].join(', '),
          onTap: () => open(
            RulesScreen(data: data, currency: currency, timeZone: timeZone),
          ),
        ),
      if (archived > 0)
        Entry(
          title: texts.archive,
          text: texts.potsCount(archived),
          onTap: () => open(
            ArchivedPotsScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
            ),
          ),
        ),
    ];
    final end = [
      if (rows.isNotEmpty)
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: rows,
          ),
        ),
      if (views.isNotEmpty) ...[
        SecondaryButton(
          label: texts.savingsAdd,
          onPressed: isOffline ? null : handleAdd,
        ),
        if (isOffline) ButtonNote(texts.savingsOffline),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth < _twoColumnsFrom || pots.isEmpty
          ? Section(
              title: texts.savings,
              child: _Blocks([...start, ...pots, ...end]),
            )
          : Section(
              title: texts.savings,
              maxWidth: _twoColumnsFrom,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpace.cardPadding,
                children: [
                  Expanded(
                    child: ReadWhole(child: _Blocks([...start, ...end])),
                  ),
                  Expanded(child: ReadWhole(child: _Blocks(pots))),
                ],
              ),
            ),
    );
  }
}

/// All that is set aside, also the reserve, and on which accounts it is.
class _Total extends StatelessWidget {
  const _Total({
    required this.views,
    required this.reserve,
    required this.accounts,
    required this.currency,
  });

  final List<SavingsView> views;
  final ReserveView? reserve;
  final List<Account> accounts;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final byAccount = <String, Money>{};
    void add(String accountId, Money amount) => byAccount[accountId] =
        (byAccount[accountId] ?? Money(0, currency)) + amount;

    for (final SavingsView(:accountId, :accumulated) in views) {
      add(accountId, accumulated);
    }

    if (reserve case ReserveView(:final accountId, :final amount)
        when amount.minor > 0) {
      add(accountId, amount);
    }

    return SunBlock(
      child: Builder(
        builder: (context) {
          final texts = AppLocalizations.of(context);
          final textTheme = Theme.of(context).textTheme;

          return MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(texts.savingsTotal, style: textTheme.titleMedium),
                MainNumber(
                  amount: byAccount.values.reduce((a, b) => a + b),
                  style: textTheme.displayMedium,
                ),
                Text(
                  [
                    for (final MapEntry(key: id, value: amount)
                        in byAccount.entries)
                      texts.savingsTotalOn(
                        moneyText(context, amount),
                        accountName(texts, accounts, id),
                      ),
                  ].join(', '),
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Blocks extends StatelessWidget {
  const _Blocks(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpace.betweenCards,
    children: children,
  );
}
