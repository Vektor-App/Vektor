import 'dart:math';

import 'package:vektor_core/vektor_core.dart';

import 'account_transaction.dart';
import 'time_zone.dart';
import 'transfer.dart';

/// A row of `savings_events` in the replica: what has changed a goal or the
/// cushion besides the transfers to it.
typedef SavingsEvent = ({
  /// Two can have the same content, when something was said again.
  String id,
  SavingsTarget target,

  /// It was there when the goal or the cushion was added.
  bool isOpening,

  /// What was taken out is back.
  bool isCancel,

  /// With its sign, in minor units of the primary currency.
  int amount,
  int was,
  int became,

  /// Why the money of the cushion was taken.
  String? reason,

  /// When the cushion is full again, as it was expected then.
  LocalDate? recoveryDate,

  /// Of a spend, a withdrawal and its cancellation.
  String? transactionId,
  DateTime at,
});

/// Throws an [Exception] if the row cannot be read.
SavingsEvent readSavingsEvent(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'target': final target,
    'kind': final String kind,
    'amount': final int amount,
    'was': final int was,
    'became': final int became,
    'reason': final String? reason,
    'recovery_date': final String? recoveryDate,
    'transaction_id': final String? transactionId,
    'at': final String at,
  } =>
    (
      id: id,
      target: SavingsTarget.fromJson(target),
      isOpening: kind == 'opening',
      isCancel: kind == 'cancel',
      amount: amount,
      was: was,
      became: became,
      reason: reason,
      recoveryDate: recoveryDate == null ? null : LocalDate.parse(recoveryDate),
      transactionId: transactionId,
      at: DateTime.parse(at),
    ),
  _ => throw const FormatException('Not a savings event'),
};

/// The other side of a transfer of all that was in a goal. Null when it was
/// released: then it is not set aside any more.
SavingsEvent? otherSideOf(SavingsEvent move, List<SavingsEvent> events) =>
    events
        .where(
          (event) =>
              event.transactionId == null &&
              !event.isOpening &&
              event.at == move.at &&
              event.amount == -move.amount &&
              event.target != move.target,
        )
        .firstOrNull;

/// The spends and withdrawals of [events] that still count: each cancellation
/// takes one of the same amount away.
List<SavingsEvent> takenOf(
  List<SavingsEvent> events,
  List<Transfer> transfers,
) {
  final taken = [
    for (final event in events)
      if (event.transactionId != null && !event.isCancel) event,
  ];

  // The rows have no order: of two with another reason the one that is said now
  // is left.
  bool isSaidNow(SavingsEvent event) => transfers.any(
    (transfer) => switch (transfer.assignment) {
      FromCushion(:final reason) =>
        transfer.debitId == event.transactionId && reason == event.reason,
      _ => false,
    },
  );

  for (final cancel in events.where((event) => event.isCancel)) {
    final same = taken.where(
      (event) =>
          event.transactionId == cancel.transactionId &&
          event.target == cancel.target &&
          event.amount == -cancel.amount,
    );
    taken.remove(
      same.where((event) => !isSaidNow(event)).firstOrNull ?? same.firstOrNull,
    );
  }

  // One that has taken nothing is undone without a cancellation, also when
  // another reason was said: of those one is left.
  SavingsEvent lastOf(SavingsEvent event) {
    final same = taken.where(
      (other) =>
          other.transactionId == event.transactionId &&
          other.target == event.target,
    );

    return same.where((other) => other.amount != 0).firstOrNull ??
        same.where(isSaidNow).firstOrNull ??
        same.first;
  }

  return [
    for (final event in taken)
      if (event.amount != 0 ||
          event == lastOf(event) &&
              transfers.any(
                (transfer) =>
                    {
                      transfer.debitId,
                      transfer.creditId,
                    }.contains(event.transactionId) &&
                    switch (transfer.assignment) {
                      FromGoal(:final goalId) => goalId == event.target.itemId,
                      FromCushion() => event.target.itemId == null,
                      _ => false,
                    },
              ))
        event,
  ];
}

/// How much a purchase of [day] can take out of [target]: not more than was
/// there at the end of that day and is there [now]. As the server counts, with
/// the money of [own] back in its place.
int availableFor(
  LocalDate day,
  SavingsTarget target, {
  required int now,
  required SavingsEvent? own,
  required List<SavingsEvent> events,
  required List<Transfer> transfers,
  required Map<String, AccountTransaction> transactions,
  required String timeZone,
}) {
  final taken = takenOf(events, transfers);
  bool isBefore(LocalDate other) => other.compareTo(day) <= 0;
  var then = 0;

  for (final event in events) {
    final isKept =
        event.isOpening ||
        event != own &&
            (event.transactionId == null || taken.contains(event)) &&
            isBefore(dayOf(inTimeZone(event.at, timeZone)));
    if (event.target == target && isKept) then += event.amount;
  }

  for (final Transfer(:debitId, :creditId, :assignment) in transfers) {
    if (assignment is! ToSavings) continue;

    final side = transactions[debitId] ?? transactions[creditId];
    if (side == null || !isBefore(side.occurredOn)) continue;

    for (final split in assignment.splits) {
      if (split.target == target) then += split.amount.minor;
    }
  }

  final back = own?.target == target ? -own!.amount : 0;

  return max(0, min(then, now + back));
}
