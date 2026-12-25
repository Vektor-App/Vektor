import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';

export 'plan_items.dart' show planItemOf;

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

/// From when a change of the plan counts, see [changeFrom].
String planScopeText(AppLocalizations texts, FeedView? feed) =>
    feed?.canSpend.nextExpectedPayout == null ? texts.inPlan : texts.scopeNext;

/// The day whose plan the open period has [today]. As on the server: until a
/// late payout is confirmed, the one before it.
LocalDate planDay(FeedView? feed, LocalDate today) {
  final payout = feed?.canSpend.nextExpectedPayout;
  final start = feed?.current.start;
  final day = payout == null || today.compareTo(payout) < 0
      ? today
      : dayOf(DateTime(payout.year, payout.month, payout.day - 1));

  return start != null && day.compareTo(start) < 0 ? start : day;
}
