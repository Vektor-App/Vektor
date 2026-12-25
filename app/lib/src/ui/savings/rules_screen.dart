import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../control.dart';
import '../empty_state.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'delete_rule_screen.dart';
import 'rule_form_screen.dart';
import 'rule_text.dart';
import 'savings_text.dart';

/// The transfers that are set aside without questions (UC-6.5).
class RulesScreen extends StatelessWidget {
  const RulesScreen({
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
          final texts = AppLocalizations.of(context);
          final items = planItems.data;
          final list = rules.data;

          if (shown == null ||
              items == null ||
              list == null ||
              !data.isLoaded && list.isEmpty) {
            return ScreenLayout(
              header: BackHeader(title: texts.rules),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          return _build(context, shown, items, list);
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
    final isOffline = shown.offlineSince != null;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    void openForm(TransferRule? rule) => open(
      RuleFormScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        rule: rule,
        toId: shown.feed?.savings.firstOrNull?.accountId,
      ),
    );
    String amountOf(TransferRule rule) =>
        moneyText(context, Money(rule.minor, currency));
    final idle = [
      for (final rule in rules)
        if (ruleIdleText(texts, rule, shown) case final reason?) (rule, reason),
    ];
    final working = [
      for (final rule in rules)
        if (idle.every((other) => other.$1.id != rule.id)) rule,
    ];

    return ScreenLayout(
      header: BackHeader(title: texts.rules, subtitle: texts.rulesNote),
      actions: [
        if (rules.isNotEmpty)
          MainButton(
            label: texts.ruleAdd,
            onPressed: isOffline ? null : () => openForm(null),
          ),
        if (isOffline) ButtonNote(texts.savingsOffline),
      ],
      children: [
        if (isOffline) OfflineMark(shown: shown),
        for (final (rule, reason) in idle)
          WarningBlock(
            key: ValueKey(rule.id),
            tone: Tone.warn,
            title: texts.ruleIdle,
            text: [
              texts.ruleSpoken(
                amountOf(rule),
                targetName(texts, items, rule.target),
              ),
              reason,
            ].join('. '),
            actions: [
              TextButton(
                onPressed: isOffline ? null : () => openForm(rule),
                child: Text(texts.ruleChange),
              ),
              TextButton(
                onPressed: isOffline
                    ? null
                    : () => open(
                        DeleteRuleScreen(
                          data: data,
                          currency: currency,
                          rule: rule,
                          name: targetName(texts, items, rule.target),
                          route: ruleRouteText(texts, shown.accounts, rule),
                        ),
                      ),
                child: Text(texts.ruleDelete),
              ),
            ],
          ),
        if (rules.isEmpty)
          EmptyState(
            title: texts.rulesCount(0),
            text: texts.rulesEmptyText,
            action: isOffline
                ? null
                : (label: texts.ruleAdd, onPressed: () => openForm(null)),
          ),
        if (working.isNotEmpty)
          AppCard(
            hasRows: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                for (final rule in working)
                  _RuleRow(
                    amount: amountOf(rule),
                    name: targetName(texts, items, rule.target),
                    route: ruleRouteText(texts, shown.accounts, rule),
                    onTap: isOffline ? null : () => openForm(rule),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.amount,
    required this.name,
    required this.route,
    required this.onTap,
  });

  final String amount;
  final String name;
  final String route;

  /// Null: disabled.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Control(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppCard.rowPadding,
        vertical: 4,
      ),
      child: Row(
        spacing: AppSpace.inline,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RuleText(
                  amount: amount,
                  name: name,
                  style: textTheme.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  route,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 24),
        ],
      ),
    );
  }
}
