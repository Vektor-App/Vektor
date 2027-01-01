import 'dart:math';

import 'package:flutter/widgets.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/period.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../assign/assign_subject.dart';
import '../day_text.dart';
import '../debts/debts_builder.dart';
import '../entry/closed_period.dart';
import '../ledger/ledger_builder.dart';
import '../ledger/ledger_text.dart';
import '../money_text.dart';
import '../payout/payout_data_builder.dart';
import '../plan/plan_item_name.dart';
import '../savings/savings_text.dart';

/// What a correction or a deletion changes besides the balances.
class CorrectionEffect {
  const CorrectionEffect({
    this.lines = const [],
    this.notes = const [],
    this.used = const [],
    this.correctsReserve = false,
    this.debt,
    this.shared,
  });

  final List<({String label, Money was, Money became})> lines;
  final List<String> notes;

  /// The goals and the cushion that do not have the money any more: the server
  /// refuses.
  final List<String> used;

  /// The closed period stays, what it has covered changes in the reserve now.
  final bool correctsReserve;

  /// The one that changes, and the next amount of its record without the sign.
  /// Zero: it is deleted.
  final ({LinkedDebt linked, Money amount})? debt;

  /// The same with a record of a shared ledger. Null: it keeps its amount, or its
  /// day.
  final ({
    LinkedRecord linked,
    Currency currency,
    Money? amount,
    LocalDate? day,
  })?
  shared;

  /// The part of the other one does not fit any more: the server refuses.
  bool get isBelowShare => switch (shared) {
    null => false,
    (:final linked, currency: _, :final amount, day: _) =>
      LinkedRecordChange.above(linked, amount) != null,
  };
}

/// The fields that the command has. Null: this one stays as it is.
typedef Correction = ({Money? amount, LocalDate? day});

/// As the server counts it. The [transaction] is for [purpose] and gets the
/// values of [to], in the [currency] of its account. Null: it is not for [purpose] any more, also when it is
/// deleted.
CorrectionEffect correctionEffect(
  BuildContext context,
  PayoutData data, {
  required Currency currency,
  required String timeZone,
  required AccountTransaction transaction,
  required AccountTransaction? otherSide,
  required Assignment? purpose,
  required Correction? to,
}) {
  final texts = AppLocalizations.of(context);
  final PayoutData(:shown, :items) = data;
  final next = to == null ? 0 : (to.amount?.minor ?? transaction.minor).abs();

  // Also of one that waits as a possible duplicate: it has no purpose yet. It is
  // known without the numbers of the server.
  if (data.debts.linkedTo(transaction.id) case final linked?) {
    return next == linked.record.minor
        ? const CorrectionEffect()
        : CorrectionEffect(
            debt: (linked: linked, amount: Money(next, currency)),
          );
  }

  // Its module is off, but the record still follows the transaction (UC-24).
  if (data.debts.recordOf(transaction.id) case final record?) {
    return CorrectionEffect(
      notes: [
        if (next == 0)
          texts.debtOffDeleted
        else if (next != record.minor)
          texts.debtOffFollows,
      ],
    );
  }

  if (data.ledger.recordFor(purpose) case final linked?) {
    final isOtherAmount = next != transaction.minor.abs();
    final day = to?.day == transaction.occurredOn ? null : to?.day;
    if (!isOtherAmount && day == null) return const CorrectionEffect();

    if (data.ledger.isOn) {
      return CorrectionEffect(
        shared: (
          linked: linked,
          currency: currency,
          amount: isOtherAmount ? Money(next, currency) : null,
          day: day,
        ),
      );
    }

    return CorrectionEffect(
      notes: [
        ...switch (linked.follows) {
          true => [next == 0 ? texts.ledgerOffDeleted : texts.ledgerOffFollows],
          false => const [],
          null => [texts.ledgerMayFollow],
        },
      ],
    );
  }

  final feed = shown.feed;
  if (feed == null) return const CorrectionEffect();

  Money of(int minor) => Money(minor, feed.canSpend.untilPayout.currency);
  final day = to?.day ?? transaction.occurredOn;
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
                  (to == null
                      ? 0
                      : splits.length > 1
                      ? part.minor
                      : next),
            ),
      ];

      return CorrectionEffect(
        lines: [
          for (final (:view, :became) in parts)
            if (became >= 0)
              (
                label: targetName(texts, items, view.target),
                was: view.accumulated,
                became: of(became),
              ),
        ],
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
      if (view == null) return const CorrectionEffect();

      final own = takenOf(data.savingsEvents, data.transfers)
          .where(
            (event) =>
                event.target == target &&
                {transaction.id, otherSide?.id}.contains(event.transactionId),
          )
          .firstOrNull;
      final sides = [transaction, ?otherSide];
      final spent =
          sides.where((side) => side.id == own?.transactionId).firstOrNull ??
          sides.firstWhere((side) => side.minor < 0, orElse: () => transaction);
      final day = to?.day ?? spent.occurredOn;
      final accumulated = view.accumulated.minor;
      final available = to == null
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

      return CorrectionEffect(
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
      );

    case PaymentPaid(:final itemId) when to == null:
      final isClosed = hasPaidClosed(data, purpose);
      final name = potName(texts, items, itemId);

      return CorrectionEffect(
        notes: [
          isClosed ? texts.effectStaysPaid(name) : texts.effectUnpaid(name),
        ],
      );

    case EventSpend(:final itemId):
      final event = eventOn(items, itemId, transaction.occurredOn);
      if (event == null) return const CorrectionEffect();

      final date = nearestEvent(event, transaction.occurredOn);
      final spent = [
        for (final one in data.transactions)
          if (one.assignment case EventSpend(itemId: final id)
              when id == itemId && nearestEvent(event, one.occurredOn) == date)
            -one.minor,
      ].fold<int>(0, (sum, minor) => sum + minor);

      return CorrectionEffect(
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
      );

    case PeopleUnexpected():
      // The initial one has covered nothing.
      String? closedOn(LocalDate day) => data.periods
          .where(
            (period) =>
                period.payoutId != null &&
                period.end != null &&
                _isIn(period, day),
          )
          .firstOrNull
          ?.id;
      final was = closedOn(transaction.occurredOn);

      if (was != closedOn(day) ||
          was != null && next != transaction.minor.abs()) {
        return const CorrectionEffect(correctsReserve: true);
      }

      final reserve = feed.current.reserve;
      // The open period covers only its own.
      final covered = isInClosedPeriod(feed, day) ? 0 : next;

      return reserve == null
          ? const CorrectionEffect()
          : CorrectionEffect(
              lines: _coveredLines(
                texts,
                data,
                reserve,
                transaction,
                of(covered),
              ),
            );

    case Payout(:final payoutId) when to?.amount != null:
      final payout = data.payouts
          .where((payout) => payout.id == payoutId)
          .firstOrNull;

      return payout == null
          ? const CorrectionEffect()
          : CorrectionEffect(
              lines: [
                (
                  label: texts.effectPayout,
                  was: of(payout.amount),
                  became: of(next),
                ),
              ],
            );

    default:
      return const CorrectionEffect();
  }
}

/// Whether the [purpose] of [transaction] is not counted until its account is out
/// of the archive: it was said while the account was there, or this is a hold.
/// Else the account keeps what was said before.
bool countsLater(
  AccountTransaction transaction,
  Assignment? purpose, {
  required List<Account> accounts,
  required List<TransactionChange> changes,
}) {
  if (purpose is! EventSpend && purpose is! PeopleUnexpected) return false;

  final archivedAt = accounts
      .where((account) => account.id == transaction.accountId)
      .firstOrNull
      ?.archivedAt;

  return archivedAt != null &&
      (transaction.isHold ||
          changes.any(
            (change) =>
                change is AssignmentChange &&
                change.transactionId == transaction.id &&
                change.at.isAfter(archivedAt),
          ));
}

bool _isIn(Period period, LocalDate day) =>
    period.start.compareTo(day) <= 0 &&
    (period.end == null || day.compareTo(period.end!) < 0);

/// Whether the payment of [purpose] is one of a closed period: it stays paid.
bool hasPaidClosed(PayoutData data, Assignment? purpose) {
  if (purpose is! PaymentPaid) return false;

  final mark = data.marks
      .where((mark) => mark.item == ItemRef(purpose.itemId, purpose.occurrence))
      .firstOrNull;

  return data.periods.any(
    (period) => period.id == mark?.periodId && period.end != null,
  );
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
