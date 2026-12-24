import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../plan/plan_item_name.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before an account is deleted.
class DeleteAccountScreen extends StatelessWidget {
  const DeleteAccountScreen({
    required this.data,
    required this.account,
    super.key,
  });

  final UserData data;
  final Account account;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (context, planItems) => CommandForm(
        data: data,
        command: (id) => DeleteAccount(id, accountId: account.id),
        header: (_) =>
            BackHeader(title: texts.deleteAccountTitle, subtitle: account.name),
        label: texts.deleteAction,
        runningLabel: texts.deleteRunning,
        finalRefusal: (error) =>
            _refusal(texts, error, planItems.data ?? const []),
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
    );
  }

  Widget? _refusal(
    AppLocalizations texts,
    DomainError error,
    List<PlanItem> planItems,
  ) {
    final (title, text) = switch (error.code) {
      DomainErrorCode.accountHasTransactions => (
        texts.accountHasTransactions,
        texts.accountHasTransactionsText,
      ),
      DomainErrorCode.accountInUse || DomainErrorCode.accountHasSavings => (
        texts.accountInUse,
        _inUseText(texts, error.params['list'], planItems),
      ),
      _ => (null, null),
    };
    if (title == null) return null;

    return Semantics(
      liveRegion: true,
      child: WarningBlock(tone: Tone.bad, title: title, text: text),
    );
  }

  /// Null while this device does not have the items yet.
  String? _inUseText(
    AppLocalizations texts,
    Object? ids,
    List<PlanItem> planItems,
  ) {
    final names = [
      if (ids is List)
        for (final item in planItems)
          if (ids.contains(item.id)) ?planItemName(texts, item),
    ];

    return names.isEmpty ? null : texts.accountInUseText(names.join(', '));
  }
}
