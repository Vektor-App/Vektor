import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'restore_button.dart';

/// Why what an expense of the archived [account] has paid stays paid, and the
/// way to change that.
class RestoreFirst extends StatelessWidget {
  const RestoreFirst({
    required this.data,
    required this.account,
    required this.isOffline,
    super.key,
  });

  final UserData data;
  final Account account;
  final bool isOffline;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        WarningBlock(
          tone: Tone.info,
          title: texts.paidArchived,
          text: texts.paidArchivedText,
        ),
        RestoreButton(
          data: data,
          kind: ArchivedKind.account,
          id: account.id,
          name: account.name,
          label: texts.accountRestore,
          done: texts.accountRestored,
          isOffline: isOffline,
        ),
        if (isOffline) ButtonNote(texts.connectionNeeded),
      ],
    );
  }
}

/// The archived account of the [transaction] that a payment of [feed] is paid
/// with. Null: this can be undone, as also for a hold, which pays nothing there.
Account? archivedPayer(
  AccountTransaction? transaction,
  FeedView? feed,
  List<Account> accounts,
) =>
    transaction == null ||
        !(feed?.current.payments ?? const []).any(
          (payment) => payment.transactionId == transaction.id,
        )
    ? null
    : accounts
          .where(
            (account) =>
                account.id == transaction.accountId && account.isArchived,
          )
          .firstOrNull;
