import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'rule_text.dart';

/// Asks before a transfer rule is deleted. Closes with true when it is.
class DeleteRuleScreen extends StatelessWidget {
  const DeleteRuleScreen({
    required this.data,
    required this.currency,
    required this.rule,
    required this.name,
    required this.route,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;
  final TransferRule rule;

  /// Of the goal or of the cushion.
  final String name;

  /// Between which accounts it is.
  final String route;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return CommandForm(
      data: data,
      command: (id) => DeleteTransferRule(id, ruleId: rule.id),
      header: (_) => BackHeader(title: texts.ruleDeleteTitle),
      label: texts.deleteAction,
      runningLabel: texts.deleteRunning,
      isDestructive: true,
      onDone: () => closeWith(context, texts.ruleDeleted, true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              RuleText(
                amount: moneyText(context, Money(rule.minor, currency)),
                name: name,
                style: textTheme.titleMedium!,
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
        WarningBlock(tone: Tone.info, title: texts.ruleDeleteText),
      ],
    );
  }
}
