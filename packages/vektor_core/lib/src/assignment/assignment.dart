import '../json_reader.dart';
import '../limits.dart';
import '../money/money.dart';
import '../time/local_date.dart';

/// What a transaction was for (UC-14).
sealed class Assignment {
  const Assignment();

  factory Assignment.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('assignment'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'everyday' => const Everyday(),
      'peopleUnexpected' => const PeopleUnexpected(),
      'largeOther' => const LargeOther(),
      'eventSpend' => EventSpend(fields.required('itemId', readUuid)),
      'paymentPaid' => PaymentPaid(
        fields.required('itemId', readUuid),
        fields.required('occurrence', readDate),
      ),
      'ownTransfer' => const OwnTransfer(),
      'toSavings' => ToSavings(
        fields.required('splits', _readSplits),
        from: fields.optional('from', readEnum(MoneyOrigin.values)),
      ),
      'fromGoal' => FromGoal(fields.required('goalId', readUuid)),
      'fromCushion' => FromCushion(fields.required('reason', readReason)),
      'debt' => Debt(fields.required('recordId', readUuid)),
      'shared' => Shared(fields.required('expenseId', readUuid)),
      'exchange' => Exchange(fields.required('exchangeId', readUuid)),
      'payout' => Payout(fields.required('payoutId', readUuid)),
      'otherIncome' => const OtherIncome(),
      'settlement' => Settlement(fields.required('settlementId', readUuid)),
      _ => throw fields.invalid('type'),
    },
  );

  /// Of the record in the ledger with a joint payer (UC-23). Null for the rest.
  String? get sharedRecordId => switch (this) {
    Shared(:final expenseId) => expenseId,
    Settlement(:final settlementId) => settlementId,
    _ => null,
  };

  Map<String, Object?> toJson() => switch (this) {
    Everyday() => {'type': 'everyday'},
    PeopleUnexpected() => {'type': 'peopleUnexpected'},
    LargeOther() => {'type': 'largeOther'},
    EventSpend(:final itemId) => {'type': 'eventSpend', 'itemId': itemId},
    PaymentPaid(:final itemId, :final occurrence) => {
      'type': 'paymentPaid',
      'itemId': itemId,
      'occurrence': '$occurrence',
    },
    OwnTransfer() => {'type': 'ownTransfer'},
    ToSavings(:final splits, :final from) => {
      'type': 'toSavings',
      'splits': [for (final split in splits) split.toJson()],
      'from': ?from?.name,
    },
    FromGoal(:final goalId) => {'type': 'fromGoal', 'goalId': goalId},
    FromCushion(:final reason) => {'type': 'fromCushion', 'reason': reason},
    Debt(:final recordId) => {'type': 'debt', 'recordId': recordId},
    Shared(:final expenseId) => {'type': 'shared', 'expenseId': expenseId},
    Exchange(:final exchangeId) => {
      'type': 'exchange',
      'exchangeId': exchangeId,
    },
    Payout(:final payoutId) => {'type': 'payout', 'payoutId': payoutId},
    OtherIncome() => {'type': 'otherIncome'},
    Settlement(:final settlementId) => {
      'type': 'settlement',
      'settlementId': settlementId,
    },
  };
}

class Everyday extends Assignment {
  const Everyday();
}

class PeopleUnexpected extends Assignment {
  const PeopleUnexpected();
}

class LargeOther extends Assignment {
  const LargeOther();
}

class EventSpend extends Assignment {
  const EventSpend(this.itemId);

  final String itemId;
}

class PaymentPaid extends Assignment {
  const PaymentPaid(this.itemId, this.occurrence);

  final String itemId;
  final LocalDate occurrence;
}

class OwnTransfer extends Assignment {
  const OwnTransfer();
}

class ToSavings extends Assignment {
  const ToSavings(this.splits, {this.from});

  final List<Split> splits;

  /// Null: the user has not said it. Then it counts as [MoneyOrigin.own].
  final MoneyOrigin? from;

  bool get isFromOutside => from == MoneyOrigin.outside;
}

/// Where a credit to a savings account is from. Money from [outside], such as a
/// gift, is not a contribution.
enum MoneyOrigin { own, outside }

class FromGoal extends Assignment {
  const FromGoal(this.goalId);

  final String goalId;
}

class FromCushion extends Assignment {
  const FromCushion(this.reason);

  final String reason;
}

class Debt extends Assignment {
  const Debt(this.recordId);

  final String recordId;
}

class Shared extends Assignment {
  const Shared(this.expenseId);

  final String expenseId;
}

class Exchange extends Assignment {
  const Exchange(this.exchangeId);

  final String exchangeId;
}

class Payout extends Assignment {
  const Payout(this.payoutId);

  final String payoutId;
}

class OtherIncome extends Assignment {
  const OtherIncome();
}

class Settlement extends Assignment {
  const Settlement(this.settlementId);

  final String settlementId;
}

List<Split> _readSplits(Object? json, JsonPlace at) {
  final splits = readList(Split.fromJson, min: 1, max: maxSplits)(json, at);
  final targets = {for (final split in splits) split.target};
  if (targets.length != splits.length) throw at.invalid();

  return splits;
}

/// A part of a transfer that goes to one goal or to the cushion.
class Split {
  const Split(this.target, this.amount);

  factory Split.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('split'),
  ]) => readObject(
    json,
    at,
    (fields) => Split(
      fields.required('target', SavingsTarget.fromJson),
      fields.required('amount', readPositiveAmount),
    ),
  );

  final SavingsTarget target;
  final Money amount;

  Map<String, Object?> toJson() => {
    'target': target.toJson(),
    'amount': amount.toJson(),
  };
}

class SavingsTarget {
  const SavingsTarget.goal(String this.itemId);

  const SavingsTarget._cushion() : itemId = null;

  factory SavingsTarget.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('target'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'goal' => SavingsTarget.goal(fields.required('itemId', readUuid)),
      'cushion' => cushion,
      _ => throw fields.invalid('type'),
    },
  );

  static const cushion = SavingsTarget._cushion();

  /// The goal, or null for the cushion.
  final String? itemId;

  Map<String, Object?> toJson() => {
    'type': itemId == null ? 'cushion' : 'goal',
    'itemId': ?itemId,
  };

  @override
  bool operator ==(Object other) =>
      other is SavingsTarget && other.itemId == itemId;

  @override
  int get hashCode => itemId.hashCode;
}
