import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../money_text.dart';
import '../payout/payout_text.dart';
import '../tone.dart';
import '../warning_block.dart';

/// What another amount of each period does to the forecast.
class PlanEffect extends StatelessWidget {
  const PlanEffect({
    required this.feed,
    required this.item,
    required this.from,
    required this.was,
    required this.amount,
    required this.today,
    super.key,
  });

  /// Null: only the difference is shown.
  final FeedView? feed;

  /// As it is before the change.
  final PlanItem item;

  /// The first day of the new [amount].
  final LocalDate from;
  final Money was;
  final Money amount;

  /// Of the user.
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final more = was - amount;
    final size = moneyText(
      context,
      more.isNegative ? Money(0, more.currency) - more : more,
    );

    return Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: more.isNegative ? Tone.warn : Tone.info,
        title: more.isNegative
            ? texts.planEffectLess(size)
            : texts.planEffectMore(size),
        text: _shortfall(context, more),
      ),
    );
  }

  /// How the first shortfall with cautious income changes.
  String? _shortfall(BuildContext context, Money more) {
    final payouts = feed?.payouts ?? const <PayoutView>[];
    final next = payouts.firstOrNull?.expectedDate;
    // From an earlier day on this period changes too, which only the server can
    // count.
    if (next == null ||
        next.compareTo(today) <= 0 ||
        from.compareTo(next) < 0) {
      return null;
    }

    final texts = AppLocalizations.of(context);
    var added = Money(0, more.currency);
    (LocalDate, Money)? before;
    (LocalDate, Money)? after;

    for (final payout in payouts) {
      final PayoutView(:expectedDate, :freeBalance) = payout;

      for (final date in _datesIn(payout)) {
        if (_changesOn(date)) added += more;
      }

      final left = freeBalance.cautious;
      final then = left + added;
      if (left.isNegative) before ??= (expectedDate, left);
      if (then.isNegative) after ??= (expectedDate, then);
    }

    String day((LocalDate, Money) short) =>
        payoutDayText(context, short.$1, today: today);
    String missing((LocalDate, Money) short) => missingText(context, short.$2);

    return switch ((before, after)) {
      (null, null) => null,
      (_, null) => texts.planEffectNone,
      (null, final after?) => texts.planEffectNew(missing(after), day(after)),
      (final before?, final after?) when before.$1 == after.$1 =>
        before.$2 == after.$2
            ? null
            : texts.planEffectShort(
                day(after),
                missing(after),
                missing(before),
              ),
      (final before?, final after?) => texts.planEffectMoves(
        day(before),
        day(after),
      ),
    };
  }

  /// The days whose plan the server takes for the [item]: a payment counts as it
  /// is on its own day.
  Iterable<LocalDate> _datesIn(PayoutView payout) =>
      item.at(from) is MandatoryPayment
      ? [
          for (final PayoutDeduction(:items) in payout.deductions)
            for (final CanSpendItem(:id, :occurrence) in items)
              if (id == item.id) ?occurrence,
        ]
      : [payout.expectedDate];

  /// Not when another change is planned between [from] and [date].
  bool _changesOn(LocalDate date) =>
      date.compareTo(from) >= 0 &&
      item.versions.every(
        (version) =>
            version.effectiveFrom.compareTo(from) <= 0 ||
            version.effectiveFrom.compareTo(date) > 0,
      );
}
