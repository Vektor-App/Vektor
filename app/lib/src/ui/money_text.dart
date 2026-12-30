import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

/// [money] as it is written in the language of the app, without the currency:
/// `1,684.20`. Counted in whole numbers, so every amount is exact.
String moneyText(BuildContext context, Money money) =>
    _text(context, money, NumberFormat.decimalPattern);

/// [money] with the code of its currency: `400.00 EUR`, for one that stands among
/// amounts in the other currency.
String moneyCodeText(BuildContext context, Money money) =>
    '${moneyText(context, money)}\u00A0${money.currency.code}';

/// What amounts are of, with the code of their currency: `Amount, CZK`. Only
/// where there are two currencies (UC-21), see `Settings.showsCode`.
String currencyLabel(String label, Currency currency) =>
    '$label, ${currency.code}';

/// The same without separators of thousands, for a field to type in.
String moneyInputText(BuildContext context, Money money) =>
    _text(context, money, (locale) => NumberFormat('0', locale));

String _text(
  BuildContext context,
  Money money,
  NumberFormat Function(String locale) formatOf,
) {
  final format = formatOf(Localizations.localeOf(context).toLanguageTag());
  final digits = money.currency.minorDigits;
  final all = '${money.minor.abs()}'.padLeft(digits + 1, '0');
  final whole = format.format(int.parse(all.substring(0, all.length - digits)));
  final sign = money.isNegative ? format.symbols.MINUS_SIGN : '';
  final fraction = digits == 0
      ? ''
      : '${format.symbols.DECIMAL_SEP}${all.substring(all.length - digits)}';

  return '$sign$whole$fraction';
}
