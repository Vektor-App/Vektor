import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/exchange.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../feed/can_spend.dart';
import '../history/became_text.dart';
import '../module_off_block.dart';
import '../money_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'exchange_builder.dart';

const _digits = 4;

/// How much of the smaller currency one unit of the larger one is: never below
/// 1. The rate is the pair of the amounts, only this text is rounded.
({String rate, String unit}) rateText(
  BuildContext context,
  ExchangeAmounts amounts,
) {
  final ExchangeAmounts(:from, :to) = amounts;
  BigInt power(int digits) => BigInt.from(10).pow(digits);

  final received = BigInt.from(to.minor) * power(from.currency.minorDigits);
  final given = BigInt.from(from.minor) * power(to.currency.minorDigits);
  final (many, one, much, little) = received >= given
      ? (to.currency, from.currency, received, given)
      : (from.currency, to.currency, given, received);
  final rounded =
      (much * power(_digits) * BigInt.two + little) ~/ (little * BigInt.two);

  final all = '$rounded';
  final whole = int.parse(all.substring(0, all.length - _digits));
  final rest = all
      .substring(all.length - _digits)
      .replaceFirst(RegExp(r'0+$'), '');
  final format = NumberFormat.decimalPattern(
    Localizations.localeOf(context).toLanguageTag(),
  );

  return (
    rate: rest.isEmpty
        ? format.format(whole)
        : '${format.format(whole)}${format.symbols.DECIMAL_SEP}$rest',
    unit: AppLocalizations.of(context).rateUnit(many.code, one.code),
  );
}

/// How a correction changes the rate. The [unit] is null when it is not the same
/// for both: then each has its own.
({String was, String became, String? unit}) rateChange(
  BuildContext context,
  ExchangeAmounts was,
  ExchangeAmounts became,
) {
  final before = rateText(context, was);
  final after = rateText(context, became);

  return before.unit == after.unit
      ? (was: before.rate, became: after.rate, unit: after.unit)
      : (
          was: '${before.rate} ${before.unit}',
          became: '${after.rate} ${after.unit}',
          unit: null,
        );
}

/// The rate, or how a correction changes it.
class RateLine extends StatelessWidget {
  const RateLine({required this.amounts, this.was, super.key});

  final ExchangeAmounts amounts;

  /// Before the correction. Null: a new exchange.
  final ExchangeAmounts? was;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge!;
    final bold = style.copyWith(fontWeight: FontWeight.w700);
    final (was: before, became: rate, :unit) = rateChange(
      context,
      was ?? amounts,
      amounts,
    );

    return EndLine(
      label: [AppLocalizations.of(context).exchangeRate, ?unit].join(', '),
      style: style,
      end: before == rate
          ? Text(rate, style: bold)
          : BecameText(was: before, became: rate, style: bold),
    );
  }
}

/// How a period shows the exchange, before it is saved.
class ExchangeNote extends StatelessWidget {
  const ExchangeNote({required this.amounts, required this.isInto, super.key});

  final ExchangeAmounts amounts;

  /// Into the second currency.
  final bool isInto;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return WarningBlock(
      tone: Tone.info,
      icon: Icons.swap_horiz_rounded,
      title: isInto
          ? texts.exchangeLineInto(moneyCodeText(context, amounts.from))
          : texts.exchangeLineFrom(moneyCodeText(context, amounts.to)),
      text: isInto ? texts.exchangeLineIntoText : texts.exchangeLineFromText,
    );
  }
}

/// Why an exchange cannot be changed while its other side is not shown: the module
/// is off, or that side waits as a possible duplicate.
class ExchangeSideHidden extends StatelessWidget {
  const ExchangeSideHidden({required this.data, super.key});

  final UserData data;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (context, settings) {
      final texts = AppLocalizations.of(context);

      return switch (settings.data?.hasSecondCurrency) {
        null => const SizedBox.shrink(),
        false => ModuleOffBlock(data: data, title: texts.exchangeModuleOff),
        true => WarningBlock(
          tone: Tone.warn,
          title: texts.exchangeSideWaits,
          text: texts.exchangeSideWaitsText,
        ),
      };
    },
  );
}

/// Why an exchange was not taken. Null: another try can help.
Widget? exchangeRefusal(AppLocalizations texts, DomainError error) =>
    switch (error.code) {
      DomainErrorCode.invalidPayload
          when '${error.params['field']}'.toLowerCase().endsWith('amount') =>
        null,
      DomainErrorCode.notFound || DomainErrorCode.invalidPayload => Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: texts.exchangeRefused,
          text: texts.exchangeRefusedText,
        ),
      ),
      _ => null,
    };

/// Another device has said what the other side was for (UC-21).
class ExchangeSideTaken extends StatelessWidget {
  const ExchangeSideTaken({required this.hasOthers, super.key});

  /// Another transaction can be the other side.
  final bool hasOthers;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: texts.exchangeSideTaken,
        text: hasOthers
            ? texts.exchangeSideTakenText
            : texts.exchangeSideTakenAlone,
      ),
    );
  }
}

/// What was exchanged on the days of a period: lines of their own, neither
/// spending nor income (UC-21).
List<Widget> exchangeLines(
  BuildContext context,
  ExchangesData exchanges,
  bool Function(LocalDate day) isIn,
) {
  final texts = AppLocalizations.of(context);
  final style = Theme.of(context).textTheme.bodyLarge!;
  final bold = style.copyWith(fontWeight: FontWeight.w700);
  var into = 0;
  var back = 0;

  for (final record in exchanges.records) {
    if (!isIn(record.date)) continue;

    if (exchanges.isInto(record)) {
      into += record.fromMinor;
    } else {
      back += record.toMinor;
    }
  }

  final currency = exchanges.settings.primaryCurrency!;

  Widget line(String label, String amount, TextStyle amountStyle) => EndLine(
    label: label,
    style: style,
    end: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(amount, style: amountStyle),
    ),
  );

  return [
    if (into > 0)
      line(
        texts.exchangeInto,
        moneyCodeText(context, Money(into, currency)),
        bold,
      ),
    if (back > 0)
      line(
        texts.exchangeFrom,
        '+${moneyCodeText(context, Money(back, currency))}',
        bold.copyWith(color: AppColors.of(context).ok),
      ),
  ];
}

/// Of a period, without the accounts. Only when it [ExchangesData.hasAny].
class ExchangesCard extends StatelessWidget {
  const ExchangesCard({required this.exchanges, required this.isIn, super.key});

  final ExchangesData exchanges;
  final bool Function(LocalDate day) isIn;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Semantics(
            header: true,
            child: Text(texts.secondCurrency, style: textTheme.titleLarge),
          ),
          ...exchangeLines(context, exchanges, isIn),
          Text(
            texts.exchangeNeither,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
