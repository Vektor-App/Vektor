import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../money_text.dart';

/// What is typed into the fields of the income. Whoever makes it disposes of
/// it.
class IncomeInput {
  IncomeInput();

  /// With the values of [income].
  factory IncomeInput.of(BuildContext context, ExpectedIncome income) {
    final input = IncomeInput();
    final ExpectedIncome(:usual, :cautious) = income;

    if (usual is IncomeRate && cautious is IncomeRate) {
      input
        ..isRate = true
        ..usual._setRate(context, usual)
        ..cautious._setRate(context, cautious);
    } else {
      input.usual.amount.text = moneyInputText(context, usual.amount());
      input.cautious.amount.text = moneyInputText(context, cautious.amount());
    }

    return input;
  }

  final usual = IncomeValueInput();
  final cautious = IncomeValueInput();
  var isRate = false;

  /// Both are 0, whatever is typed.
  var isNone = false;

  /// Null while a field is empty.
  ExpectedIncome? read(Currency currency) {
    if (isNone) {
      final none = IncomeAmount(Money(0, currency));

      return ExpectedIncome(usual: none, cautious: none);
    }

    final usualValue = usual._read(currency, isRate: isRate);
    final cautiousValue = cautious._read(currency, isRate: isRate);

    return usualValue == null || cautiousValue == null
        ? null
        : ExpectedIncome(usual: usualValue, cautious: cautiousValue);
  }

  /// What to do before [read] can be saved. Null when it can.
  String? missing(AppLocalizations texts, Currency currency) {
    final income = read(currency);
    if (income == null) {
      return isRate ? texts.incomeRateMissing : texts.incomeMissing;
    }

    final error = income.validate().firstOrNull;
    if (error == null) return null;

    return error.code == DomainErrorCode.cautiousAboveUsual
        ? texts.incomeCautiousAboveMissing
        : texts.incomeTooLargeMissing;
  }

  void dispose() {
    usual._dispose();
    cautious._dispose();
  }
}

/// One of the two values, as an amount and as a rate for some hours.
class IncomeValueInput {
  final amount = TextEditingController();
  final rate = TextEditingController();
  final hours = TextEditingController();

  void _setRate(BuildContext context, IncomeRate value) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final point = NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP;
    rate.text = '${value.rate}'.replaceFirst('.', point);
    hours.text = '${value.hours}'.replaceFirst('.', point);
  }

  IncomeValue? _read(Currency currency, {required bool isRate}) {
    if (!isRate) {
      final value = AmountField.parse(amount.text, currency);

      return value == null ? null : IncomeAmount(value);
    }

    final rateValue = _decimal(rate.text);
    final hoursValue = _decimal(hours.text);

    return rateValue == null || hoursValue == null
        ? null
        : IncomeRate(rate: rateValue, hours: hoursValue, currency: currency);
  }

  void _dispose() {
    amount.dispose();
    rate.dispose();
    hours.dispose();
  }
}

/// Null while there is no number. The field lets only the form of [Decimal]
/// through, with a point or a comma.
Decimal? _decimal(String text) {
  final number = text.replaceFirst(',', '.').replaceFirst(RegExp(r'\.$'), '');

  return number.isEmpty ? null : Decimal.parse(number);
}
