import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../history/history_screen.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'archive_text.dart';
import 'restore_button.dart';

/// The accounts that are in no calculation: their history and the way back
/// (UC-25).
class ArchivedAccountsScreen extends StatelessWidget {
  const ArchivedAccountsScreen({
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
    stream: data.allAccounts,
    builder: (_, accounts) => FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        final texts = AppLocalizations.of(context);
        final archived = accounts.data?.where((account) => account.isArchived);
        final isOffline = shown?.offlineSince != null;

        return ScreenLayout(
          header: BackHeader(title: texts.accountsArchived),
          notice: shown == null || archived == null || archived.isEmpty
              ? null
              : CardGroup(
                  children: [
                    if (isOffline) ...[
                      OfflineMark(shown: shown),
                      WarningBlock(
                        tone: Tone.warn,
                        title: texts.connectionNeeded,
                      ),
                    ],
                    Text(texts.accountsArchivedText),
                  ],
                ),
          children: [
            if (shown == null || archived == null)
              AppCard(child: Text(texts.devicesLoading))
            else if (archived.isEmpty)
              AppCard(child: Text(texts.archiveEmpty))
            else
              for (final account in archived)
                _ArchivedAccount(
                  key: ValueKey(account.id),
                  data: data,
                  currency: currency,
                  timeZone: timeZone,
                  account: account,
                  shown: shown,
                ),
          ],
        );
      },
    ),
  );
}

class _ArchivedAccount extends StatelessWidget {
  const _ArchivedAccount({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.account,
    required this.shown,
    super.key,
  });

  final UserData data;
  final Currency currency;
  final String timeZone;
  final Account account;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final balance = lastBalanceOf(account, shown.feed);

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Entry(
            title: account.name,
            value: balance == null
                ? null
                : moneyText(context, balance.available),
            text: archivedOn(context, account.archivedAt, shown.now, timeZone),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HistoryScreen(
                  data: data,
                  currency: currency,
                  timeZone: timeZone,
                  account: account,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                for (final line in restoreEffect(context, account, balance))
                  Text(line),
                RestoreButton(
                  data: data,
                  kind: ArchivedKind.account,
                  id: account.id,
                  name: account.name,
                  label: texts.archiveRestore,
                  done: texts.accountRestored,
                  isOffline: shown.offlineSince != null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
