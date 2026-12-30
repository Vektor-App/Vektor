import 'dart:math' show max, min;

import '../json_reader.dart';
import '../money/money.dart';
import '../plan/item_ref.dart';
import '../plan/priority_ref.dart';
import '../time/local_date.dart';
import 'can_spend_view.dart';
import 'payout_view.dart';

/// A payout against the plan of its period (UC-9).
class AllocationView {
  const AllocationView({
    required this.payout,
    required this.deductions,
    this.extra,
    required this.free,
    this.cuts = const [],
  });

  /// [order] is the whole order of priorities, the most important first. [used]
  /// is what an item has taken already: that cannot be cut. [extra] is what was
  /// set aside above the contributions, [moved] the other days of the events.
  ///
  /// The cuts go from the end of [order], of the events the latest one first.
  /// A mandatory payment is never offered: when the other items are not enough,
  /// the cuts are less than what is short.
  factory AllocationView.of(
    Money payout,
    List<PayoutDeduction> deductions, {
    required List<PriorityRef> order,
    String? cushionId,
    Map<ItemRef, Money> used = const {},
    Money? extra,
    Map<ItemRef, LocalDate> moved = const {},
  }) {
    final items = [
      for (final PayoutDeduction(:kind, :items) in deductions)
        for (final item in items) (kind, item),
    ];
    // What was paid with the money before the payout does not need it.
    final free = items.fold(
      extra == null ? payout : payout - extra,
      (sum, entry) => sum + entry.$2.amount + (entry.$2.spent ?? _zero(sum)),
    );
    final cuts = <AllocationCut>[];
    var missing = -min(free.minor, 0);
    LocalDate? dayOf(CanSpendItem item) =>
        moved[ItemRef(item.id, item.occurrence)] ?? item.occurrence;

    for (final ref in order.reversed) {
      final ranked =
          [
            for (final (kind, item) in items)
              if (_isOf(ref, kind, item.id, cushionId)) item,
          ]..sort((a, b) {
            final byDate = switch ((dayOf(a), dayOf(b))) {
              (final a?, final b?) => b.compareTo(a),
              _ => 0,
            };

            return byDate != 0 ? byDate : b.id.compareTo(a.id);
          });

      for (final item in ranked) {
        final ref = ItemRef(item.id, item.occurrence);
        final from = -item.amount.minor;
        final taken = max<int>(0, used[ref]?.minor ?? 0);
        final cut = min(missing, from - taken);
        if (cut <= 0) continue;

        missing -= cut;
        cuts.add(
          AllocationCut(
            ref,
            from: Money(from, payout.currency),
            to: Money(from - cut, payout.currency),
          ),
        );
      }
    }

    return AllocationView(
      payout: payout,
      deductions: deductions,
      extra: extra,
      free: free,
      cuts: cuts,
    );
  }

  factory AllocationView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('allocation'),
  ]) => readObject(
    json,
    at,
    (fields) => AllocationView(
      payout: fields.required('payout', readTotal),
      deductions:
          fields.optional('deductions', readKnown(PayoutDeduction.fromJson)) ??
          const [],
      extra: fields.optional('extra', readTotal),
      free: fields.required('free', readTotal),
      cuts:
          fields.optional('cuts', readKnown(AllocationCut.fromJson)) ??
          const [],
    ),
  );

  final Money payout;

  /// The plan of the period with its one-off changes, negative as in the
  /// forecast.
  final List<PayoutDeduction> deductions;

  /// What was set aside above the contributions, which is contributed too. Null
  /// without it.
  final Money? extra;

  /// What is not allocated. Negative: the payout is short by it.
  final Money free;

  /// What can be reduced when the payout is short. Nothing is until the user
  /// accepts it.
  final List<AllocationCut> cuts;

  Map<String, Object?> toJson() => {
    'payout': payout.toJson(),
    'deductions': [for (final deduction in deductions) deduction.toJson()],
    'extra': ?extra?.toJson(),
    'free': free.toJson(),
    'cuts': [for (final cut in cuts) cut.toJson()],
  };

  static Money _zero(Money money) => Money(0, money.currency);

  static bool _isOf(
    PriorityRef ref,
    PayoutDeductionKind kind,
    String itemId,
    String? cushionId,
  ) => switch (kind) {
    PayoutDeductionKind.payments || PayoutDeductionKind.debts => false,
    PayoutDeductionKind.everyday => ref.kind == PriorityKind.everyday,
    PayoutDeductionKind.events => ref.kind == PriorityKind.events,
    PayoutDeductionKind.line => ref.kind == PriorityKind.line,
    PayoutDeductionKind.contributions =>
      ref.kind == PriorityKind.cushion && itemId == cushionId ||
          ref.itemId == itemId,
  };
}

/// An offer to reduce one item: accepted, it is a `SetAmount` of [to].
class AllocationCut {
  const AllocationCut(this.item, {required this.from, required this.to});

  factory AllocationCut.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('cut'),
  ]) => readObject(
    json,
    at,
    (fields) => AllocationCut(
      fields.required('item', ItemRef.fromJson),
      from: fields.required('from', readTotal),
      to: fields.required('to', readTotal),
    ),
  );

  final ItemRef item;
  final Money from;
  final Money to;

  Map<String, Object?> toJson() => {
    'item': item.toJson(),
    'from': from.toJson(),
    'to': to.toJson(),
  };
}
