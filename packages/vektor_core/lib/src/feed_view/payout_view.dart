import '../json_reader.dart';
import '../money/money.dart';
import '../time/local_date.dart';
import 'can_spend_view.dart';

/// One future payout and the period that it opens (UC-7).
class PayoutView {
  const PayoutView({
    required this.expectedDate,
    required this.income,
    this.deductions = const [],
    required this.freeBalance,
    this.marks = const [],
  });

  factory PayoutView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('payout'),
  ]) => readObject(
    json,
    at,
    (fields) => PayoutView(
      expectedDate: fields.required('expectedDate', readDate),
      income: fields.required('income', Corridor.fromJson),
      deductions:
          fields.optional('deductions', readKnown(PayoutDeduction.fromJson)) ??
          const [],
      freeBalance: fields.required('freeBalance', Corridor.fromJson),
      marks:
          fields.optional('marks', readKnown(PayoutMark.fromJson)) ?? const [],
    ),
  );

  final LocalDate expectedDate;
  final Corridor income;
  final List<PayoutDeduction> deductions;

  /// What is left after this payout and its [deductions], with the surplus or
  /// the shortfall of the payouts before it.
  final Corridor freeBalance;
  final List<PayoutMark> marks;

  Map<String, Object?> toJson() => {
    'expectedDate': '$expectedDate',
    'income': income.toJson(),
    'deductions': [for (final deduction in deductions) deduction.toJson()],
    'freeBalance': freeBalance.toJson(),
    'marks': [for (final mark in marks) mark.toJson()],
  };
}

/// One number of the forecast with the usual and with the cautious income.
class Corridor {
  const Corridor({required this.usual, required this.cautious});

  factory Corridor.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('corridor'),
  ]) => readObject(
    json,
    at,
    (fields) => Corridor(
      usual: fields.required('usual', readTotal),
      cautious: fields.required('cautious', readTotal),
    ),
  );

  final Money usual;
  final Money cautious;

  Map<String, Object?> toJson() => {
    'usual': usual.toJson(),
    'cautious': cautious.toJson(),
  };
}

enum PayoutDeductionKind { payments, everyday, events, line }

/// One group of the deductions.
class PayoutDeduction {
  const PayoutDeduction({
    required this.kind,
    required this.amount,
    required this.items,
  });

  factory PayoutDeduction.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('deduction'),
  ]) => readObject(
    json,
    at,
    (fields) => PayoutDeduction(
      kind: fields.required('kind', readEnum(PayoutDeductionKind.values)),
      amount: fields.required('amount', readTotal),
      items: fields.required('items', readList(CanSpendItem.fromJson)),
    ),
  );

  final PayoutDeductionKind kind;

  /// The sum of [items]: negative, as in "can spend".
  final Money amount;
  final List<CanSpendItem> items;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'amount': amount.toJson(),
    'items': [for (final item in items) item.toJson()],
  };
}

sealed class PayoutMark {
  const PayoutMark();

  factory PayoutMark.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('mark'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'delayed' => const Delayed(),
      'shortBy' => ShortBy(fields.required('amount', readTotal)),
      _ => throw fields.invalid('type'),
    },
  );

  Map<String, Object?> toJson() => switch (this) {
    Delayed() => {'type': 'delayed'},
    ShortBy(:final amount) => {'type': 'shortBy', 'amount': amount.toJson()},
  };
}

/// The expected date has passed and the payout is not confirmed.
class Delayed extends PayoutMark {
  const Delayed();
}

/// The first payout after which the free balance is negative.
class ShortBy extends PayoutMark {
  const ShortBy(this.amount);

  /// Of the cautious variant, which is never above the usual one.
  final Money amount;
}
