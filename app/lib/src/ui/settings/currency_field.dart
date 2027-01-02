import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/currency_names.dart';
import '../../local/name_key.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../choice_screen.dart';
import '../in_language.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../theme.dart';

/// What a [CurrencyField] holds. Its owner disposes it.
class CurrencyChoice {
  CurrencyChoice(this._saved, {this.isSecond = false, this.asksForAll = false})
    : _currency = isSecond ? _saved.secondCurrency : _saved.primaryCurrency;

  final Settings _saved;

  /// Else the main one.
  final bool isSecond;

  /// Also for the first threshold: no step of the setup asks for it.
  final bool asksForAll;

  Currency? get currency => _currency;
  Currency? _currency;
  Currency? get _savedCurrency =>
      isSecond ? _saved.secondCurrency : _saved.primaryCurrency;
  Money? get _savedThreshold =>
      isSecond ? _saved.secondThreshold : _saved.threshold;

  /// The saved threshold means something else in another currency.
  bool get needsThreshold =>
      _currency != null &&
      (_savedThreshold == null ? asksForAll : _currency != _savedCurrency);

  /// The new one, null when none is needed or it is not filled in.
  Thresholds? get thresholds {
    if (!needsThreshold) return null;

    final amount = AmountField.parse(_threshold.text, _currency!);

    return amount == null || amount.minor == 0
        ? null
        : isSecond
        ? Thresholds(primary: _saved.threshold!, second: amount)
        : Thresholds(primary: amount);
  }

  /// What to fill in, null when nothing.
  String? missing(AppLocalizations texts) => _currency == null
      ? isSecond
            ? texts.secondCurrencyMissing
            : texts.mainCurrencyMissing
      : needsThreshold && thresholds == null
      ? texts.thresholdMissing
      : null;

  final _threshold = TextEditingController();

  void dispose() => _threshold.dispose();
}

/// One of the two currencies, and the threshold when another one needs it.
class CurrencyField extends StatelessWidget {
  const CurrencyField({
    required this.data,
    required this.choice,
    required this.onChanged,
    required this.errorOf,
    required this.onSubmitted,
    super.key,
  });

  /// By the field of `UpdateSettings`.
  static Map<String, String> errors(AppLocalizations texts) => {
    'primaryCurrency': texts.mainCurrencyRefused,
    'secondCurrency': texts.secondCurrencyRefused,
    'thresholds': texts.amountRefused,
  };

  final UserData data;
  final CurrencyChoice choice;

  /// [choice] has changed.
  final VoidCallback onChanged;
  final String? Function(String field) errorOf;
  final VoidCallback onSubmitted;

  Future<void> _handleTap(BuildContext context) async {
    final other = choice.isSecond
        ? choice._saved.primaryCurrency
        : choice._saved.secondCurrency;
    final code = await openInLanguage<String>(
      context,
      ChoiceScreen(
        title: _label(AppLocalizations.of(context)),
        // The two differ.
        values: [
          for (final code in _currencyCodes(context))
            if (code != other?.code) code,
        ],
        selected: choice.currency?.code,
        labelOf: currencyName,
        noteOf: _titleOf,
        searchOf: (code) {
          final (:en, :ru, :uk) = currencyNames[code]!;

          return [
            currencyName(code),
            en,
            ru,
            // Of CLDR and of the keyboards.
            for (final apostrophe in const ['ʼ', "'", '’'])
              uk.replaceAll('ʼ', apostrophe),
          ].join(' ');
        },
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

  String _label(AppLocalizations texts) =>
      choice.isSecond ? texts.secondCurrency : texts.mainCurrency;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final CurrencyChoice(:currency, :isSecond) = choice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenFields,
      children: [
        StreamBuilder(
          stream: data.secondCurrencyUse,
          builder: (_, secondUse) => StreamBuilder(
            stream: data.hasAccounts,
            builder: (context, hasAccounts) {
              final reason = isSecond
                  ? switch (secondUse.data) {
                      (hasAccount: true, pair: _) => texts.secondCurrencyLocked,
                      (hasAccount: _, :final pair?) =>
                        texts.secondCurrencyLedger(pair.partner!),
                      _ => null,
                    }
                  : hasAccounts.data == true
                  ? texts.mainCurrencyLocked
                  : null;
              // Another one, chosen before the account came, can be changed back.
              final isLocked =
                  reason != null && currency == choice._savedCurrency;

              return LabeledField.choice(
                label: _label(texts),
                value: currency == null
                    ? texts.choose
                    : currencyName(currency.code),
                hint: isLocked
                    ? reason
                    : isSecond
                    ? texts.secondCurrencyHint
                    : texts.mainCurrencyHint,
                error: isLocked
                    ? null
                    : errorOf(isSecond ? 'secondCurrency' : 'primaryCurrency'),
                onTap: isLocked ? null : () => _handleTap(context),
              );
            },
          ),
        ),
        if (choice.needsThreshold)
          AmountField(
            label: isSecond
                ? currencyLabel(texts.secondThreshold, currency!)
                : texts.threshold,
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

/// The one of the region of the device, the euro and the dollar, then by name.
List<String> _currencyCodes(BuildContext context) {
  final region = View.of(context)
      .platformDispatcher
      .locales
      .firstOrNull
      ?.countryCode;
  // By ISO 4217 a code starts with the one of its country.
  final ofRegion = region == null
      ? null
      : currencies.keys.where((code) => code.startsWith(region)).lastOrNull;
  String nameOf(String code) => nameKey(_titleOf(context, code));

  return {
    ?ofRegion,
    'EUR',
    'USD',
    ...currencies.keys.toList()..sort((a, b) => nameOf(a).compareTo(nameOf(b))),
  }.toList();
}

String _titleOf(BuildContext context, String code) {
  final (:en, :ru, :uk) = currencyNames[code]!;

  return switch (Localizations.localeOf(context).languageCode) {
    'ru' => ru,
    'uk' => uk,
    _ => en,
  };
}

/// `EUR €`, or only the code of a currency without a sign.
String currencyName(String code) {
  final sign = NumberFormat.simpleCurrency(name: code).currencySymbol;

  return sign == code ? code : '$code $sign';
}
