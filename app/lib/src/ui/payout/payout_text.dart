import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../day_text.dart';
import '../money_text.dart';

/// `Apr 15`, more than a year ahead with the year: there is one payout a month.
String payoutDayText(
  BuildContext context,
  LocalDate day, {
  required LocalDate today,
}) => dayText(context, day, today: today.daysUntil(day) < 365 ? day : today);

String deductionText(AppLocalizations texts, PayoutDeductionKind kind) =>
    switch (kind) {
      PayoutDeductionKind.payments => texts.payoutPayments,
      PayoutDeductionKind.everyday => texts.payoutEveryday,
      PayoutDeductionKind.events => texts.payoutEvents,
      PayoutDeductionKind.line => texts.payoutLine,
      PayoutDeductionKind.contributions => texts.payoutContributions,
      PayoutDeductionKind.debts => texts.debts,
    };

/// How much is missing in a [freeBalance] below zero.
String missingText(BuildContext context, Money freeBalance) =>
    moneyText(context, Money(freeBalance.minor.abs(), freeBalance.currency));

/// `Expected 2,400.00 to 2,800.00`.
String expectedText(BuildContext context, Corridor income) {
  final texts = AppLocalizations.of(context);
  final Corridor(:usual, :cautious) = income;

  return usual == cautious
      ? texts.payoutExpected(moneyText(context, usual))
      : texts.payoutExpected(
          texts.payoutCorridor(
            moneyText(context, cautious),
            moneyText(context, usual),
          ),
        );
}
