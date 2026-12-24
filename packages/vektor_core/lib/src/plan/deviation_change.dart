import '../json_reader.dart';
import '../money/money.dart';
import '../time/local_date.dart';

/// A change of one plan item in the current period only (UC-10.5).
sealed class DeviationChange {
  const DeviationChange();

  factory DeviationChange.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('change'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'skip' => const Skip(),
      'setAmount' => SetAmount(fields.required('amount', readAmount)),
      'moveDate' => MoveDate(fields.required('date', readDate)),
      'extraContribution' => ExtraContribution(
        fields.required('amount', readPositiveAmount),
      ),
      _ => throw fields.invalid('type'),
    },
  );

  Map<String, Object?> toJson() => switch (this) {
    Skip() => {'type': 'skip'},
    SetAmount(:final amount) => {
      'type': 'setAmount',
      'amount': amount.toJson(),
    },
    MoveDate(:final date) => {'type': 'moveDate', 'date': '$date'},
    ExtraContribution(:final amount) => {
      'type': 'extraContribution',
      'amount': amount.toJson(),
    },
  };
}

class Skip extends DeviationChange {
  const Skip();
}

class SetAmount extends DeviationChange {
  const SetAmount(this.amount);

  final Money amount;
}

/// Only for events. The occurrence keeps the original date.
class MoveDate extends DeviationChange {
  const MoveDate(this.date);

  final LocalDate date;
}

/// Only for goals and the cushion.
class ExtraContribution extends DeviationChange {
  const ExtraContribution(this.amount);

  final Money amount;
}
