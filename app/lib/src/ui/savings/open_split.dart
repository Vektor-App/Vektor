import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../feed/feed_builder.dart';
import 'savings_text.dart';
import 'split_screen.dart';

/// Opens what a transfer to the savings is for, to change it. [side] is one of
/// its transactions, [fromId] and [toId] are its accounts.
Future<void> openSplit(
  BuildContext context, {
  required UserData data,
  required String timeZone,
  required FeedData shown,
  required Transfer transfer,
  required ToSavings assignment,
  required AccountTransaction side,
  required String? fromId,
  required String toId,
  VoidCallback? onOpen,
}) {
  final texts = AppLocalizations.of(context);
  final (:debitId, :creditId, :otherAccountId, assignment: _, isByRule: _) =
      transfer;
  final isWhole = debitId != null && creditId != null;
  final other = debitId == null ? otherAccountId : otherAccountId ?? toId;

  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SplitScreen(
        data: data,
        timeZone: timeZone,
        amount: Money(
          side.minor.abs(),
          shown.feed!.canSpend.untilPayout.currency,
        ),
        fromName: fromId == null
            ? null
            : accountName(texts, shown.allAccounts, fromId),
        toId: toId,
        toName: accountName(texts, shown.accounts, toId),
        day: side.occurredOn,
        savings: shown.feed!.savings,
        splits: {
          for (final Split(:target, :amount) in assignment.splits)
            target: amount,
        },
        asksOrigin: isAlone(transfer),
        origin: originOf(transfer),
        isOfOpenPeriod: isOfOpenPeriod(shown.feed!, side.occurredOn),
        command: (id, assignment) => Assign(
          id,
          transactionId: side.id,
          assignment: assignment,
          otherAccountId: assignment is OwnTransfer && !isWhole ? other : null,
        ),
        canBePlain: isWhole || other != null,
        onOpen: onOpen,
      ),
    ),
  );
}

/// Whether what was set aside on [day] is of the open period, and that one has
/// contributions.
bool isOfOpenPeriod(FeedView feed, LocalDate day) => switch (feed.current) {
  CurrentPeriodView(kind: PeriodKind.regular, :final start?) =>
    day.compareTo(start) >= 0,
  _ => false,
};
