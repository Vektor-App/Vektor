import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../money_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'transaction_screen.dart';
import 'transaction_text.dart';

/// What was entered here and became a transfer with another transaction. Null
/// when there is nothing to say.
Widget? joinedNotes({
  required UserData data,
  required Currency currency,
  required String timeZone,
  required List<Account> accounts,
  required List<AccountTransaction> all,
}) {
  final joined = [
    for (final transaction in all)
      if (data.joined.value.contains(transaction.id))
        if (transaction.otherSideIn(all) case final otherSide?)
          (transaction, otherSide),
  ];
  if (joined.isEmpty) return null;

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpace.betweenCards,
    children: [
      for (final (transaction, otherSide) in joined)
        _JoinedNote(
          key: ValueKey(transaction.id),
          data: data,
          currency: currency,
          timeZone: timeZone,
          accounts: accounts,
          transaction: transaction,
          otherSide: otherSide,
        ),
    ],
  );
}

class _JoinedNote extends StatelessWidget {
  const _JoinedNote({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.accounts,
    required this.transaction,
    required this.otherSide,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final List<Account> accounts;
  final AccountTransaction transaction;
  final AccountTransaction otherSide;

  void _handleOpen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          id: transaction.id,
        ),
      ),
    );
    data.hideJoined(transaction.id);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (context, settings) => _build(
      context,
      settings.data?.currencyOf(
            accounts
                .where((account) => account.id == transaction.accountId)
                .firstOrNull,
          ) ??
          currency,
    ),
  );

  Widget _build(BuildContext context, Currency own) {
    final texts = AppLocalizations.of(context);
    final (:from, :to) = routeOf(texts, accounts, transaction, otherSide);

    return Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.info,
        title: texts.transferJoined(
          moneyText(context, Money(transaction.minor.abs(), own)),
        ),
        text: texts.transferJoinedText(from, to),
        actions: [
          TextButton(
            onPressed: () => _handleOpen(context),
            child: Text(texts.transferOpen),
          ),
          TextButton(
            onPressed: () => data.hideJoined(transaction.id),
            child: Text(texts.transferHide),
          ),
        ],
      ),
    );
  }
}
