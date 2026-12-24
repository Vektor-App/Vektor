import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../amount_field.dart';
import '../choice_screen.dart';
import '../in_language.dart';
import '../labeled_field.dart';
import '../theme.dart';

/// What a [MainCurrencyField] holds. Its owner disposes it.
class MainCurrencyChoice {
  MainCurrencyChoice(this._saved) : _currency = _saved.primaryCurrency;

  final Settings _saved;

  Currency? get currency => _currency;
  Currency? _currency;

  /// The saved threshold means something else in another currency.
  bool get needsThreshold =>
      _saved.threshold != null &&
      _currency != null &&
      _currency != _saved.primaryCurrency;

  /// The new one, null when none is needed or it is not filled in.
  Thresholds? get thresholds {
    if (!needsThreshold) return null;

    final amount = AmountField.parse(_threshold.text, _currency!);

    return amount == null || amount.minor == 0
        ? null
        : Thresholds(primary: amount);
  }

  bool get isReady =>
      _currency != null && (!needsThreshold || thresholds != null);

  final _threshold = TextEditingController();

  void dispose() => _threshold.dispose();
}

/// The main currency, and the threshold when another one needs it.
class MainCurrencyField extends StatelessWidget {
  const MainCurrencyField({
    required this.choice,
    required this.onChanged,
    required this.errorOf,
    required this.onSubmitted,
    super.key,
  });

  /// By the field of `UpdateSettings`.
  static Map<String, String> errors(AppLocalizations texts) => {
    'primaryCurrency': texts.mainCurrencyRefused,
    'thresholds': texts.amountRefused,
  };

  final MainCurrencyChoice choice;

  /// [choice] has changed.
  final VoidCallback onChanged;
  final String? Function(String field) errorOf;
  final VoidCallback onSubmitted;

  Future<void> _handleTap(BuildContext context) async {
    final code = await openInLanguage<String>(
      context,
      ChoiceScreen(
        title: AppLocalizations.of(context).mainCurrency,
        values: [...currencies.keys],
        selected: choice.currency?.code,
        labelOf: currencyName,
      ),
    );

    if (code == null || code == choice.currency?.code || !context.mounted) {
      return;
    }

    choice
      .._threshold.clear()
      .._currency = currencies[code];
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final currency = choice.currency;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        LabeledField.choice(
          label: texts.mainCurrency,
          value: currency == null ? texts.choose : currencyName(currency.code),
          hint: texts.mainCurrencyHint,
          error: errorOf('primaryCurrency'),
          onTap: () => _handleTap(context),
        ),
        if (choice.needsThreshold)
          AmountField(
            label: texts.threshold,
            controller: choice._threshold,
            currency: currency!,
            error: errorOf('thresholds'),
            textInputAction: TextInputAction.done,
            onChanged: (_) => onChanged(),
            onSubmitted: onSubmitted,
          ),
      ],
    );
  }
}

/// `EUR €`, or only the code of a currency without a sign.
String currencyName(String code) {
  final sign = NumberFormat.simpleCurrency(name: code).currencySymbol;

  return sign == code ? code : '$code $sign';
}
