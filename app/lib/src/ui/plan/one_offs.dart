import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/confirmed_payout.dart';
import '../../local/deviation.dart';
import '../../local/item_mark.dart';
import '../../local/period.dart';
import '../../local/user_data.dart';
import '../day_text.dart';
import '../money_text.dart';
import 'plan_item_text.dart';

/// What was changed for one period only.
class OneOffs {
  const OneOffs(this._periods, this._payouts, this._all, this._marks);

  final List<Period> _periods;
  final List<ConfirmedPayout> _payouts;
  final List<Deviation> _all;
  final List<ItemMark> _marks;

  /// Of the open period. Null without one.
  String? get periodId => _period?.id;

  Period? get _period =>
      _periods.where((period) => period.end == null).firstOrNull;

  /// The first day whose events are of the open period, as on the server: the
  /// expected day of its payout, or the actual one when it came earlier.
  LocalDate? get firstDay {
    final payout = _payouts
        .where((payout) => payout.id == _period?.payoutId)
        .firstOrNull;

    return switch (payout) {
      null => _period?.start,
      ConfirmedPayout(:final expected, :final actual) =>
        actual.compareTo(expected) < 0 ? actual : expected,
    };
  }

  Iterable<Deviation> get _open =>
      _all.where((deviation) => deviation.periodId == periodId);

  /// The items that are changed in the open period.
  Set<ItemRef> get changed => {for (final Deviation(:item) in _open) item};

  /// How [item] is changed in the open period, besides the other day of an
  /// event.
  Deviation? changeOf(ItemRef item) => _open
      .where((change) => change.item == item && change.change is! MoveDate)
      .lastOrNull;

  /// How the event [item] was moved in the open period.
  Deviation? moveOf(ItemRef item) => _open
      .where((change) => change.item == item && change.change is MoveDate)
      .lastOrNull;

  /// The day of the event [item] now: an earlier period can have moved it here,
  /// the last one that did counts.
  LocalDate dayOf(ItemRef item) => [
    item.occurrence!,
    for (final Period(:id) in [
      ..._periods,
    ]..sort((a, b) => a.start.compareTo(b.start)))
      for (final Deviation(:periodId, item: other, :change) in _all)
        if (change case MoveDate(:final date)
            when periodId == id && other == item)
          date,
  ].last;

  /// What the open period has instead of [planned].
  Money amountOf(ItemRef item, Money planned) =>
      switch (changeOf(item)?.change) {
        Skip() => Money(0, planned.currency),
        SetAmount(:final amount) => amount,
        _ => planned,
      };

  /// An event that came from the period before it cannot be moved.
  bool isCarried(ItemRef item) =>
      _marks.any((mark) => mark.item == item && mark.carriedTo == periodId);

  /// The planned day of the event [itemId] that the open period has, or has had
  /// before it was skipped or moved. Null when there is none, or when it is
  /// marked.
  LocalDate? eventIn(FeedView feed, String itemId) {
    const settled = {
      ItemMarkKind.paid,
      ItemMarkKind.skipped,
      ItemMarkKind.outside,
    };

    return [
          for (final CanSpendTerm(:kind, :items) in feed.canSpend.terms)
            if (kind == CanSpendTermKind.events)
              for (final CanSpendItem(:id, :occurrence) in items)
                if (id == itemId) ?occurrence,
          for (final Deviation(:item) in _open)
            if (item.itemId == itemId) ?item.occurrence,
        ]
        .where(
          (day) => !_marks.any(
            (mark) =>
                mark.item == ItemRef(itemId, day) &&
                settled.contains(mark.kind),
          ),
        )
        .firstOrNull;
  }
}

/// Gives them to [builder], null until they are read.
class OneOffBuilder extends StatelessWidget {
  const OneOffBuilder({required this.data, required this.builder, super.key});

  final UserData data;
  final Widget Function(BuildContext context, OneOffs? oneOffs) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.periods,
    builder: (_, periods) => StreamBuilder(
      stream: data.payouts,
      builder: (_, payouts) => StreamBuilder(
        stream: data.itemMarks,
        builder: (_, marks) => StreamBuilder(
          stream: data.deviations,
          builder: (context, deviations) => builder(context, switch ((
            periods.data,
            payouts.data,
            deviations.data,
            marks.data,
          )) {
            (final periods?, final payouts?, final deviations?, final marks?) =>
              OneOffs(periods, payouts, deviations, marks),
            _ => null,
          }),
        ),
      ),
    ),
  );
}

/// `in this period 50.00, moved to Jan 5`. Null when [item] is as in the plan.
String? oneOffText(
  BuildContext context,
  OneOffs oneOffs,
  ItemRef item,
  Money planned, {
  required LocalDate today,
}) {
  final texts = AppLocalizations.of(context);
  final amount = oneOffs.amountOf(item, planned);
  final parts = [
    if (oneOffs.changeOf(item)?.change is Skip)
      texts.oneOffRowSkipped
    else if (amount != planned)
      texts.oneOffRowAmount(moneyText(context, amount)),
    if (item.occurrence case final planned?)
      if (oneOffs.dayOf(item) case final day when day != planned)
        texts.oneOffRowMoved(dayText(context, day, today: today)),
  ];

  return parts.isEmpty ? null : parts.join(', ');
}

/// The day that the event [item] has now. Only its month as long as the plan does
/// not know more and it was not moved.
String eventDayText(
  BuildContext context,
  OneOffs? oneOffs,
  ItemRef item,
  YearlyEvent? event, {
  required LocalDate today,
}) {
  final planned = item.occurrence!;
  final day = oneOffs?.dayOf(item) ?? planned;

  return occurrenceText(
    context,
    day == planned ? event : null,
    day,
    today: today,
  );
}
