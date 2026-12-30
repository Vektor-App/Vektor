import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../savings/rules_screen.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'archive_account_screen.dart';

/// Asks before an account is deleted.
class DeleteAccountScreen extends StatelessWidget {
  const DeleteAccountScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.account,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final Account account;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => StreamBuilder(
        stream: data.transferRules,
        builder: (context, rules) => CommandForm(
          data: data,
          command: (id) => DeleteAccount(id, accountId: account.id),
          header: (_) => BackHeader(
            title: texts.deleteAccountTitle,
            subtitle: account.name,
          ),
          label: texts.deleteAction,
          runningLabel: texts.deleteRunning,
          finalRefusal: (error) => _refusal(
            context,
            error,
            planItems.data ?? const [],
            rules.data ?? const [],
          ),
          isDestructive: true,
          secondary: ({required mayBeApplied}) => TextButton(
            onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
            child: Text(texts.endDeviceKeep),
          ),
          builder: (_, _) => [
            AppCard(
              child: Text(
                texts.deleteAccountText,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _refusal(
    BuildContext context,
    DomainError error,
    List<PlanItem> planItems,
    List<TransferRule> rules,
  ) {
    final texts = AppLocalizations.of(context);
    final ids = error.params['list'];
    final (title, text) = switch (error.code) {
      DomainErrorCode.accountHasTransactions => (
        texts.accountHasTransactions,
        texts.accountHasTransactionsText,
      ),
      DomainErrorCode.accountInUse || DomainErrorCode.accountHasSavings => (
        texts.accountInUse,
        _inUseText(context, ids, planItems, rules),
      ),
      _ => (null, null),
    };
    if (title == null) return null;

    return Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: title,
        text: text,
        actions: [
          if (error.code == DomainErrorCode.accountHasTransactions)
            TextButton(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => ArchiveAccountScreen(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                    account: account,
                  ),
                ),
              ),
              child: Text(texts.accountArchiveInstead),
            ),
          if (ids is List && rules.any((rule) => ids.contains(rule.id)))
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RulesScreen(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                  ),
                ),
              ),
              child: Text(texts.transferDeleteRuleOpen),
            ),
        ],
      ),
    );
  }

  /// Null while this device does not have the items yet.
  String? _inUseText(
    BuildContext context,
    Object? ids,
    List<PlanItem> planItems,
    List<TransferRule> rules,
  ) {
    if (ids is! List) return null;

    final texts = AppLocalizations.of(context);
    final names = [
      for (final item in planItems)
        if (ids.contains(item.id)) ?planItemName(texts, item),
    ];
    final ruleNames = [
      for (final TransferRule(:id, :minor, :target) in rules)
        if (ids.contains(id))
          texts.accountInUseRule(
            moneyText(context, Money(minor, currency)),
            targetName(texts, planItems, target),
          ),
    ];

    return names.isEmpty && ruleNames.isEmpty
        ? null
        : [
            if (names.isNotEmpty) texts.accountInUseText(names.join(', ')),
            if (ruleNames.isNotEmpty)
              texts.accountInUseRules(ruleNames.join(', ')),
          ].join(' ');
  }
}
