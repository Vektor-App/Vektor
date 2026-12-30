import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../tone.dart';
import '../warning_block.dart';

/// The payouts that a contribution comes from: those of the [feed] from [from]
/// on. [isNow]: this period has one too, as [from] is before the next payout.
typedef PotPayouts = ({List<LocalDate> dates, bool isNow});

PotPayouts payoutsFrom(FeedView feed, LocalDate from) {
  final dates = [
    for (final PayoutView(:expectedDate) in feed.payouts)
      if (expectedDate.compareTo(from) >= 0) expectedDate,
  ];

  return (
    dates: dates,
    isNow:
        feed.current.kind == PeriodKind.regular &&
        dates.length == feed.payouts.length &&
        dates.firstOrNull != from,
  );
}

/// What each payout gives to a goal that needs [missing] by [date]. Null when
/// no payout comes before it, or when the forecast ends earlier.
Money? contributionByDate(Money missing, LocalDate date, PotPayouts payouts) {
  final (:dates, :isNow) = payouts;
  if (dates.isEmpty || dates.last.compareTo(date) < 0) return null;

  final count =
      dates.where((payout) => payout.compareTo(date) <= 0).length +
      (isNow ? 1 : 0);

  return count == 0 || missing.minor <= 0 ? null : missing.divCeil(count);
}

/// What a goal or the cushion does to the payouts, before it is saved.
class SavingsEffect extends StatelessWidget {
  const SavingsEffect({
    required this.missing,
    required this.contribution,
    required this.date,
    required this.payouts,
    required this.today,
    this.was,
    this.isSame = false,
    this.isCushion = false,
    super.key,
  });

  /// What is still to be set aside.
  final Money missing;

  /// Of each payout. Null: it is counted from the [date].
  final Money? contribution;
  final LocalDate? date;
  final PotPayouts payouts;
  final LocalDate today;

  /// The contribution without the change.
  final Money? was;

  /// The change leaves the contributions as they are, only the name or the
  /// account is another one: nothing begins.
  final bool isSame;
  final bool isCushion;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (:dates, :isNow) = payouts;
    final first = isSame
        ? null
        : isNow
        ? texts.potEffectNow
        : texts.potEffectLater;
    final contribution = this.contribution;
    final date = this.date;
    if (missing.minor <= 0) {
      return WarningBlock(
        tone: Tone.ok,
        icon: Icons.flag_outlined,
        title: isCushion ? texts.cushionFull : texts.potReached,
        text: isCushion ? texts.cushionFullText : texts.potReachedNew,
      );
    }
    if (dates.isEmpty) return const SizedBox.shrink();

    if (contribution == null) {
      final each = contributionByDate(missing, date!, payouts);
      final was = this.was;

      return each == null
          ? const SizedBox.shrink()
          : _block(
              title: was == null || was == each
                  ? texts.potEffect(moneyText(context, each))
                  : texts.potEffectWas(
                      moneyText(context, each),
                      moneyText(context, was),
                    ),
              text: first,
            );
    }

    final count =
        (missing.minor + contribution.minor - 1) ~/ contribution.minor;
    final index = isNow ? count - 2 : count - 1;
    final day = index < 0
        ? dayText(context, today, today: today)
        : index < dates.length
        ? dayText(context, dates[index], today: today)
        : texts.savingsFar;

    return _block(
      title: isCushion
          ? texts.cushionEffectFull(day)
          : texts.potEffectReached(day),
      text: [texts.potEffectIf, ?first].join(' '),
    );
  }

  Widget _block({required String title, required String? text}) => WarningBlock(
    tone: Tone.info,
    icon: Icons.flag_outlined,
    title: title,
    text: text,
  );
}
