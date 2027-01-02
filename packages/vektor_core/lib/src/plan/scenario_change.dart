import '../assignment/assignment.dart';
import '../json_reader.dart';
import '../money/money.dart';
import '../time/local_date.dart';
import 'income_value.dart';

/// What is different in a what-if scenario from a date on (UC-19).
sealed class ScenarioChange {
  const ScenarioChange(this.from);

  /// Checks only the form, like `PlanItemData.fromJson`.
  factory ScenarioChange.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('change'),
  ]) => readObject(json, at, (fields) {
    final from = fields.required('from', readDate);

    return switch (fields.required('type', readString)) {
      'incomeChange' => IncomeChange(
        from,
        usual: fields.required('usual', IncomeValue.fromJson),
        cautious: fields.required('cautious', IncomeValue.fromJson),
      ),
      'extraExpense' => ExtraExpense(
        from,
        name: fields.required('name', readName),
        amount: fields.required('amount', readAmount),
        repeat: fields.required('repeat', readEnum(ExpenseRepeat.values)),
      ),
      'contributionChange' => ContributionChange(
        from,
        target: fields.required('target', SavingsTarget.fromJson),
        amount: fields.required('amount', readAmount),
      ),
      'planAmountChange' => PlanAmountChange(
        from,
        itemId: fields.required('itemId', readUuid),
        amount: fields.required('amount', readAmount),
      ),
      _ => throw fields.invalid('type'),
    };
  });

  final LocalDate from;

  Map<String, Object?> toJson() => {
    'from': '$from',
    ...switch (this) {
      IncomeChange(:final usual, :final cautious) => {
        'type': 'incomeChange',
        'usual': usual.toJson(),
        'cautious': cautious.toJson(),
      },
      ExtraExpense(:final name, :final amount, :final repeat) => {
        'type': 'extraExpense',
        'name': name,
        'amount': amount.toJson(),
        'repeat': repeat.name,
      },
      ContributionChange(:final target, :final amount) => {
        'type': 'contributionChange',
        'target': target.toJson(),
        'amount': amount.toJson(),
      },
      PlanAmountChange(:final itemId, :final amount) => {
        'type': 'planAmountChange',
        'itemId': itemId,
        'amount': amount.toJson(),
      },
    },
  };
}

/// "No income" is 0.
class IncomeChange extends ScenarioChange {
  const IncomeChange(super.from, {required this.usual, required this.cautious});

  final IncomeValue usual;
  final IncomeValue cautious;
}

enum ExpenseRepeat { everyPeriod, once }

/// Every period it is on the day of [from], once on [from] itself.
class ExtraExpense extends ScenarioChange {
  const ExtraExpense(
    super.from, {
    required this.name,
    required this.amount,
    required this.repeat,
  });

  final String name;
  final Money amount;
  final ExpenseRepeat repeat;
}

/// Of the cushion or of a goal "as soon as possible".
class ContributionChange extends ScenarioChange {
  const ContributionChange(
    super.from, {
    required this.target,
    required this.amount,
  });

  final SavingsTarget target;
  final Money amount;
}

/// Of a payment, an event or the everyday spending. 0: without it.
class PlanAmountChange extends ScenarioChange {
  const PlanAmountChange(
    super.from, {
    required this.itemId,
    required this.amount,
  });

  final String itemId;
  final Money amount;
}
