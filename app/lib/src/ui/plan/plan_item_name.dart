import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../day_text.dart';

/// Null for the kinds that have no account.
String? planItemName(AppLocalizations texts, PlanItem item) =>
    switch (item.versions.map((version) => version.data).nonNulls.lastOrNull) {
      MandatoryPayment(:final name) ||
      YearlyEvent(:final name) ||
      Goal(:final name) => name,
      IncomeSchedule() => texts.planSchedule,
      ReserveAccount() => texts.planReserve,
      Cushion() => texts.planCushion,
      _ => null,
    };

/// The mandatory payment [id] as the plan has it on [date]. Null when this
/// device does not have it.
MandatoryPayment? paymentOn(List<PlanItem> items, String id, LocalDate date) {
  final item = items.where((item) => item.id == id).firstOrNull;
  final data = item?.at(date) ?? item?.versions.firstOrNull?.data;

  return data is MandatoryPayment ? data : null;
}

/// The same for the yearly event [id].
YearlyEvent? eventOn(List<PlanItem> items, String id, LocalDate date) {
  final item = items.where((item) => item.id == id).firstOrNull;
  final data = item?.at(date) ?? item?.versions.firstOrNull?.data;

  return data is YearlyEvent ? data : null;
}

/// The one item of a kind that is not a list, in force on [today] or planned
/// for later.
PlanItem? planItemOf<T extends PlanItemData>(
  List<PlanItem> items,
  LocalDate today,
) => items
    .where((item) => item.contentFrom(today).any((data) => data is T))
    .firstOrNull;

/// What is in force on [today], and a line for each change planned for later, also
/// for the deletion,
/// in the words of [laterOf], by default those of [textOf].
String planItemLines<T extends PlanItemData>(
  BuildContext context,
  PlanItem item,
  LocalDate today,
  String Function(T data) textOf, {
  String Function(T data)? laterOf,
}) {
  final texts = AppLocalizations.of(context);

  return [
    if (item.at(today) case final T data) textOf(data),
    for (final PlanVersion(:effectiveFrom, :data) in item.versions)
      if (data is T && effectiveFrom.compareTo(today) > 0)
        texts.planLater(
          dayText(context, effectiveFrom, today: today),
          (laterOf ?? textOf)(data),
        ),
    if (item.deletedFrom case final day? when day.compareTo(today) > 0)
      texts.planDeletedLater(dayText(context, day, today: today)),
  ].join('\n');
}

/// The day from which a change of [item] is offered first: the [next] payout,
/// for a late one today, but not before the item begins.
LocalDate changeFrom(PlanItem item, LocalDate? next, LocalDate today) {
  final from = next == null || next.compareTo(today) < 0 ? today : next;
  final start = item.versions.first.effectiveFrom;

  return start.compareTo(from) > 0 ? start : from;
}
