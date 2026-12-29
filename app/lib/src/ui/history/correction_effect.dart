import 'dart:math';

import 'package:flutter/widgets.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../assign/assign_subject.dart';
import '../day_text.dart';
import '../entry/closed_period.dart';
import '../money_text.dart';
import '../payout/payout_data_builder.dart';
import '../plan/plan_item_name.dart';
import '../savings/savings_text.dart';

/// What a correction or a deletion changes besides the balances.
typedef CorrectionEffect = ({
  List<({String label, Money was, Money became})> lines,
  List<String> notes,

  /// The goals and the cushion that do not have the money any more: the server
  /// refuses.
  List<String> used,
});

const CorrectionEffect noEffect = (lines: [], notes: [], used: []);

/// As the server counts it. The [transaction] is for [purpose] and becomes
/// [amount], of any sign, on [day]. Null: it is deleted.
CorrectionEffect correctionEffect(
  BuildContext context,
  PayoutData data, {
  required String timeZone,
  required AccountTransaction transaction,
  required AccountTransaction? otherSide,
  required Assignment? purpose,
  required Money? amount,
  required LocalDate day,
}) {
  final texts = AppLocalizations.of(context);
  final PayoutData(:shown, :items) = data;
  final feed = shown.feed;
  final currency = feed?.canSpend.untilPayout.currency;
  if (feed == null || currency == null) return noEffect;

  Money of(int minor) => Money(minor, currency);
  final next = amount?.minor.abs() ?? 0;
  SavingsView? viewOf(SavingsTarget target) =>
      feed.savings.where((view) => view.target == target).firstOrNull;

  switch (purpose) {
    case ToSavings(:final splits):
      final parts = [
        for (final Split(:target, amount: part) in splits)
          if (viewOf(target) case final view?)
            (
              view: view,
              // Only one part can follow another amount.
              became:
                  view.accumulated.minor -
                  part.minor +
                  (amount == null
                      ? 0
                      : splits.length > 1
                      ? part.minor
                      : next),
            ),
      ];

      return (
        lines: [
          for (final (:view, :became) in parts)
            if (became >= 0)
              (
                label: targetName(texts, items, view.target),
                was: view.accumulated,
                became: of(became),
              ),
        ],
        notes: const [],
        used: [
          for (final (:view, :became) in parts)
            if (became < 0) view.itemId,
        ],
      );

    case FromGoal() || FromCushion():
      final target = switch (purpose) {
        FromGoal(:final goalId) => SavingsTarget.goal(goalId),
        _ => SavingsTarget.cushion,
      };
      final view = viewOf(target);
      if (view == null) return noEffect;

      final own = takenOf(data.savingsEvents, data.transfers)
          .where(
            (event) =>
                event.target == target &&
                {transaction.id, otherSide?.id}.contains(event.transactionId),
          )
          .firstOrNull;
      final accumulated = view.accumulated.minor;
      final available = amount == null
          ? 0
          : availableFor(
              day,
              target,
              now: accumulated,
              own: own,
              events: data.savingsEvents,
              transfers: data.transfers,
              transactions: {for (final one in data.transactions) one.id: one},
              timeZone: timeZone,
            );
      final taken = min(next, available);
      final became = accumulated - (own?.amount ?? 0) - taken;
      final rest = moneyText(context, of(next - taken));

      return (
        lines: [
          (
            label: targetName(texts, items, target),
            was: view.accumulated,
            became: of(became),
          ),
        ],
        notes: [
          if (next > taken)
            became > 0
                ? texts.spendLate(
                    dayText(context, day, today: dayOf(shown.now)),
                    moneyText(context, of(taken)),
                    rest,
                  )
                : purpose is FromCushion
                ? texts.spendAboveCushion(rest)
                : texts.spendAbove(rest),
        ],
        used: const [],
      );

    case PaymentPaid(:final itemId, :final occurrence) when amount == null:
      final mark = data.marks
          .where((mark) => mark.item == ItemRef(itemId, occurrence))
          .firstOrNull;
      final isClosed = data.periods.any(
        (period) => period.id == mark?.periodId && period.end != null,
      );
      final name = potName(texts, items, itemId);

      return (
        lines: const [],
        notes: [
          isClosed ? texts.effectStaysPaid(name) : texts.effectUnpaid(name),
        ],
        used: const [],
      );

    case EventSpend(:final itemId):
      final event = eventOn(items, itemId, transaction.occurredOn);
      if (event == null) return noEffect;

      final date = nearestEvent(event, transaction.occurredOn);
      final spent = [
        for (final one in data.transactions)
          if (one.assignment case EventSpend(itemId: final id)
              when id == itemId && nearestEvent(event, one.occurredOn) == date)
            -one.minor,
      ].fold<int>(0, (sum, minor) => sum + minor);

      return (
        lines: [
          (
            label: texts.effectSpent(event.name),
            was: of(spent),
            became: of(
              spent +
                  transaction.minor +
                  (nearestEvent(event, day) == date ? next : 0),
            ),
          ),
        ],
        notes: const [],
        used: const [],
      );

    case PeopleUnexpected():
      if (isInClosedPeriod(feed, transaction.occurredOn) ||
          isInClosedPeriod(feed, day)) {
        return (
          lines: const [],
          notes: [texts.effectReserveClosed],
          used: const [],
        );
      }

      final reserve = feed.current.reserve;

      return reserve == null
          ? noEffect
          : (
              lines: _coveredLines(texts, data, reserve, transaction, of(next)),
              notes: const [],
              used: const [],
            );

    case Payout(:final payoutId) when amount != null:
      final payout = data.payouts
          .where((payout) => payout.id == payoutId)
          .firstOrNull;

      return payout == null
          ? noEffect
          : (
              lines: [
                (
                  label: texts.effectPayout,
                  was: of(payout.amount),
                  became: of(next),
                ),
              ],
              notes: const [],
              used: const [],
            );

    default:
      return noEffect;
  }
}

/// The line for people covers the expenses of the period first, then the
/// [reserve] does. The [transaction] is one of them and becomes [next].
List<({String label, Money was, Money became})> _coveredLines(
  AppLocalizations texts,
  PayoutData data,
  ReserveView reserve,
  AccountTransaction transaction,
  Money next,
) {
  final currency = reserve.amount.currency;
  final amounts = {
    for (final one in data.transactions) one.id: one.minor.abs(),
  };
  var before = reserve.amount.minor;
  var total = next.minor;

  for (final expense in reserve.expenses) {
    before += expense.byReserve.minor;
    if (expense.transactionId == transaction.id) continue;

    total +=
        amounts[expense.transactionId] ??
        expense.byLine.minor + expense.byReserve.minor;
  }

  final line = reserve.line?.minor ?? 0;
  final byLine = min(line, total);

  return [
    (
      label: texts.breakdownReserve,
      was: reserve.amount,
      became: Money(before - min(before, total - byLine), currency),
    ),
    if (reserve.line != null)
      (
        label: texts.effectLineLeft,
        was: reserve.lineLeft,
        became: Money(line - byLine, currency),
      ),
  ];
}
