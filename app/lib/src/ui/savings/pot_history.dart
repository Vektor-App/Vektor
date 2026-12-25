import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../day_text.dart';
import '../feed/feed_builder.dart';
import '../history/history_road.dart';
import '../history/transaction_screen.dart';
import '../money_text.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'savings_text.dart';
import 'split_screen.dart';

/// What came to a goal or to the cushion, the last one first.
class PotHistory extends StatelessWidget {
  const PotHistory({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.target,
    required this.shown,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final SavingsTarget target;
  final FeedData shown;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.savingsEvents,
    builder: (_, events) => StreamBuilder(
      stream: data.transfers,
      builder: (_, transfers) => StreamBuilder(
        stream: data.transactions,
        builder: (context, transactions) {
          if (!events.hasData || !transfers.hasData || !transactions.hasData) {
            return const SizedBox.shrink();
          }

          final texts = AppLocalizations.of(context);
          final byId = {for (final side in transactions.data!) side.id: side};
          final road = [
            for (final event in events.data!)
              if (event.target == target)
                (day: _dayOf(event.at), event: _ofEvent(context, event)),
            for (final transfer in transfers.data!)
              ?_ofTransfer(context, transfer, byId),
          ]..sort((a, b) => b.day.compareTo(a.day));

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 10, top: AppSpace.inline),
                child: Semantics(
                  header: true,
                  child: WholeWords(
                    texts.transactionHistory,
                    style: Theme.of(context).textTheme.titleLarge!,
                  ),
                ),
              ),
              if (road.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(texts.potHistoryEmpty),
                )
              else
                HistoryRoad(
                  events: [for (final (day: _, :event) in road) event],
                ),
            ],
          );
        },
      ),
    ),
  );

  LocalDate _dayOf(DateTime at) => dayOf(inTimeZone(at, timeZone));

  String _signed(BuildContext context, int minor) =>
      '${minor > 0 ? '+' : ''}${moneyText(context, Money(minor, currency))}';

  RoadEvent _ofEvent(BuildContext context, SavingsEvent event) {
    final texts = AppLocalizations.of(context);

    return RoadEvent(
      title: event.isOpening ? texts.potOpeningAmount : texts.potOtherChange,
      time: dayText(context, _dayOf(event.at), today: dayOf(shown.now)),
      value: _signed(context, event.amount),
    );
  }

  /// Null when nothing of it is for the [target], and while this device does
  /// not have its transactions.
  ({LocalDate day, RoadEvent event})? _ofTransfer(
    BuildContext context,
    Transfer transfer,
    Map<String, AccountTransaction> byId,
  ) {
    final (:debitId, :creditId, :otherAccountId, :assignment, isByRule: _) =
        transfer;
    if (assignment is! ToSavings) return null;

    final part = assignment.splits
        .where((split) => split.target == target)
        .firstOrNull;
    final debit = byId[debitId];
    final side = debit ?? byId[creditId];
    if (part == null || side == null) return null;

    final texts = AppLocalizations.of(context);
    final savings = shown.feed!.savings;
    final from = debit?.accountId ?? otherAccountId;
    // The pot may have moved to another account since.
    final to =
        byId[creditId]?.accountId ??
        otherAccountId ??
        savings.firstWhere((view) => view.target == target).accountId;
    final isWhole = debitId != null && creditId != null;
    final other = debit == null ? otherAccountId : otherAccountId ?? to;
    final day = dayText(context, side.occurredOn, today: dayOf(shown.now));

    return (
      day: side.occurredOn,
      event: RoadEvent(
        title: from == null
            ? texts.potTransfer
            : texts.potTransferFrom(accountName(texts, shown.accounts, from)),
        time: day,
        value: _signed(context, part.amount.minor),
        action: TextButton(
          onPressed: shown.offlineSince != null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SplitScreen(
                      data: data,
                      timeZone: timeZone,
                      amount: Money(side.minor.abs(), currency),
                      fromName: from == null
                          ? null
                          : accountName(texts, shown.accounts, from),
                      toId: to,
                      toName: accountName(texts, shown.accounts, to),
                      day: side.occurredOn,
                      savings: savings,
                      splits: {
                        for (final Split(:target, :amount) in assignment.splits)
                          target: amount,
                      },
                      command: (id, assignment) => Assign(
                        id,
                        transactionId: side.id,
                        assignment: assignment,
                        otherAccountId: assignment is OwnTransfer && !isWhole
                            ? other
                            : null,
                      ),
                      canBePlain: isWhole || other != null,
                      onOpen: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TransactionScreen(
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            id: side.id,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          child: Text(
            texts.potChangeSplit,
            semanticsLabel: texts.potChangeSplitOf(day),
          ),
        ),
      ),
    );
  }
}
