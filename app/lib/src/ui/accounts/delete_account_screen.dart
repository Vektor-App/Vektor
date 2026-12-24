import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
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

    return CommandForm(
      data: data,
      command: (id) => DeleteAccount(id, accountId: account.id),
      header: (_) =>
          BackHeader(title: texts.deleteAccountTitle, subtitle: account.name),
      label: texts.deleteAction,
      runningLabel: texts.deleteRunning,
      finalRefusal: (code) => code == DomainErrorCode.accountHasTransactions
          ? Semantics(
              liveRegion: true,
              child: WarningBlock(
                tone: Tone.bad,
                title: texts.accountHasTransactions,
                text: texts.accountHasTransactionsText,
              ),
            )
          : null,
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
    );
  }
}
