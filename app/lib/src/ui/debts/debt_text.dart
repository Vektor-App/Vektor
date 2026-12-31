import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../history/became_text.dart';
import '../money_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'debts_builder.dart';

String debtKindText(AppLocalizations texts, DebtKind kind) => switch (kind) {
  DebtKind.lent => texts.debtLent,
  DebtKind.borrowed => texts.debtBorrowed,
  DebtKind.returnedToMe => texts.debtReturnedToMe,
  DebtKind.returnedByMe => texts.debtReturnedByMe,
};

/// `You lent: Robin`.
String linkedDebtText(AppLocalizations texts, LinkedDebt debt) =>
    texts.debtLinked(debtKindText(texts, debt.record.kind), debt.person.name);

/// `expected by Mar 20`, `to give back by Apr 5` or `overdue since Mar 1`.
String dueText(
  BuildContext context,
  LocalDate? date, {
  required bool isMine,
  required LocalDate today,
}) {
  final texts = AppLocalizations.of(context);
  if (date == null) return texts.debtNoDate;

  final day = dayText(context, date, today: today);

  return date.compareTo(today) < 0
      ? texts.debtOverdueSince(day)
      : isMine
      ? texts.debtGiveBackBy(day)
      : texts.debtExpectedBy(day);
}

/// Without the sign: words say who owes.
String debtMoneyText(BuildContext context, Money amount) =>
    moneyText(context, Money(amount.minor.abs(), amount.currency));

/// `Robin owes you 200.00`.
String debtNamedText(BuildContext context, String name, Money balance) {
  final texts = AppLocalizations.of(context);

  return texts.debtNamedAmount(
    balance.isNegative ? texts.debtNamedByMe(name) : texts.debtNamedToMe(name),
    debtMoneyText(context, balance),
  );
}

/// What a record makes of the debt with [name]. A debt that turns around is
/// said in words (AC-105).
class DebtChange extends StatelessWidget {
  const DebtChange({
    required this.name,
    required this.was,
    required this.becomes,
    super.key,
  });

  final String name;
  final Money was;
  final Money becomes;

  static bool turns(Money was, Money becomes) =>
      was.minor != 0 &&
      becomes.minor != 0 &&
      was.isNegative != becomes.isNegative;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final amount = debtMoneyText(context, becomes);

    if (turns(was, becomes)) {
      return Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.warn,
          title: texts.debtOpposite(amount),
          text: becomes.isNegative
              ? texts.debtOppositeByMe(name, amount)
              : texts.debtOppositeToMe(name, amount),
        ),
      );
    }

    final style = Theme.of(context).textTheme.bodyLarge!;
    final isMine = becomes.minor == 0 ? was.isNegative : becomes.isNegative;

    return EndLine(
      label: isMine ? texts.debtNamedByMe(name) : texts.debtNamedToMe(name),
      style: style,
      end: BecameText(
        was: debtMoneyText(context, was),
        became: amount,
        style: style.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Whose [debt] a transaction is for, and what becomes of it when the
/// transaction gets the [amount]. Zero: the record is deleted.
class LinkedDebtChange extends StatelessWidget {
  const LinkedDebtChange({required this.debt, required this.amount, super.key});

  final LinkedDebt debt;

  /// Without the sign.
  final Money amount;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (:person, :record, :balance) = debt;
    final isDeleted = amount.minor == 0;
    final was = Money(record.minor, amount.currency);
    final change = amount.minor - was.minor;
    final style = Theme.of(context).textTheme.bodyLarge!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        // Without the numbers of the server only the record is known.
        if (balance == null && !isDeleted)
          EndLine(
            label: linkedDebtText(texts, debt),
            style: style,
            end: BecameText(
              was: moneyText(context, was),
              became: moneyText(context, amount),
              style: style.copyWith(fontWeight: FontWeight.w700),
            ),
          )
        else
          Text(
            texts.debtLinkedAmount(
              linkedDebtText(texts, debt),
              moneyText(context, was),
            ),
          ),
        if (isDeleted) Text(texts.effectDebtGone),
        if (balance != null)
          DebtChange(
            name: person.name,
            was: balance,
            becomes: Money(
              balance.minor + (record.kind.isGiven ? change : -change),
              amount.currency,
            ),
          ),
      ],
    );
  }
}
