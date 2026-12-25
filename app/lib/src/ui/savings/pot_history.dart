import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../assign/cancel_withdrawal_screen.dart';
import '../day_text.dart';
import '../feed/feed_builder.dart';
import '../history/history_road.dart';
import '../history/transaction_screen.dart';
import '../money_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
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
          final taken = takenOf(events.data!, transfers.data!);
          final road = [
            for (final event in events.data!)
              if (event.target == target &&
                  (event.transactionId == null ||
                      event.isCancel ||
                      event.amount != 0 ||
                      taken.contains(event)))
                (
                  at: event.at,
                  event: _ofEvent(
                    context,
                    event,
                    byId[event.transactionId],
                    counts: taken.contains(event),
                  ),
                  spent: target.itemId != null && taken.contains(event)
                      ? -event.amount
                      : 0,
                ),
            for (final transfer in transfers.data!)
              ?_ofTransfer(context, transfer, byId),
          ]..sort((a, b) => b.at.compareTo(a.at));
          final spent = road.firstOrNull?.spent ?? 0;
          final isEmpty =
              shown.feed?.savings.any(
                (view) => view.target == target && view.accumulated.minor == 0,
              ) ??
              false;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              // Until money comes to it again.
              if (spent > 0)
                WarningBlock(
                  tone: Tone.ok,
                  title: texts.potSpent(
                    moneyText(context, Money(spent, currency)),
                  ),
                  text: isEmpty ? texts.potSpentEmptyText : texts.potSpentText,
                ),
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
                  events: [for (final (at: _, :event, spent: _) in road) event],
                ),
            ],
          );
        },
      ),
    ),
  );

  LocalDate _dayOf(DateTime at) => dayOf(inTimeZone(at, timeZone));

  static String? _lines(List<String> lines) =>
      lines.isEmpty ? null : lines.join('\n');

  String _signed(BuildContext context, int minor) =>
      '${minor > 0 ? '+' : ''}${moneyText(context, Money(minor, currency))}';

  /// [transaction] is what the money was spent on. A spend that does not [counts]
  /// was cancelled.
  RoadEvent _ofEvent(
    BuildContext context,
    SavingsEvent event,
    AccountTransaction? transaction, {
    required bool counts,
  }) {
    final texts = AppLocalizations.of(context);
    final today = dayOf(shown.now);
    final day = dayText(context, _dayOf(event.at), today: today);

    if (event.transactionId == null || event.isCancel) {
      return RoadEvent(
        title: event.isOpening
            ? texts.potOpeningAmount
            : !event.isCancel
            ? texts.potOtherChange
            : target.itemId == null
            ? texts.withdrawalCancelled
            : texts.potBack,
        time: day,
        value: _signed(context, event.amount),
      );
    }

    final isCushion = target.itemId == null;
    final rest = counts && transaction != null
        ? event.amount - transaction.minor
        : 0;
    String money(int minor) => moneyText(context, Money(minor, currency));
    final cancel = isCushion ? texts.withdrawalCancel : texts.spendUndo;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    return RoadEvent(
      title:
          transaction?.merchant ??
          (isCushion ? texts.potWithdrawal : texts.potSpentEvent),
      time: day,
      change: isCushion
          ? (was: money(event.was), became: money(event.became))
          : null,
      value: _signed(context, event.amount),
      text: _lines([
        if (event.reason case final reason?) texts.planReasonSaid(reason),
        if (event.recoveryDate case final date?)
          texts.potRecovery(dayText(context, date, today: today)),
        if (rest > 0) texts.potRest(money(rest)),
      ]),
      isMuted: !counts,
      action: !counts || transaction == null
          ? null
          : Wrap(
              children: [
                TextButton(
                  onPressed: () => open(
                    TransactionScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                      id: transaction.id,
                    ),
                  ),
                  child: Text(
                    texts.transferOpen,
                    semanticsLabel: '${texts.transferOpen}, $day',
                  ),
                ),
                TextButton(
                  onPressed: shown.offlineSince != null
                      ? null
                      : () => open(
                          CancelWithdrawalScreen(
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            taken: event,
                          ),
                        ),
                  child: Text(cancel, semanticsLabel: '$cancel, $day'),
                ),
              ],
            ),
    );
  }

  /// Null when nothing of it is for the [target], and while this device does
  /// not have its transactions.
  ({DateTime at, RoadEvent event, int spent})? _ofTransfer(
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
      // A line of a statement has only a day.
      at:
          side.occurredAt ??
          atClock(side.occurredOn, timeZone, hour: 0, minute: 0),
      spent: 0,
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
