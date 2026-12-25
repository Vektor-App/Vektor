import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import 'savings_text.dart';

String priorityName(
  AppLocalizations texts,
  List<PlanItem> items,
  PriorityRef ref,
) => switch (ref.kind) {
  PriorityKind.payments => texts.payoutPayments,
  PriorityKind.everyday => texts.payoutEveryday,
  PriorityKind.events => texts.payoutEvents,
  PriorityKind.line => texts.payoutLine,
  PriorityKind.cushion => texts.savingsCushion,
  PriorityKind.goal => potName(texts, items, ref.itemId!),
};

/// The names in the order of [data].
String orderText(
  AppLocalizations texts,
  List<PlanItem> items,
  Priorities data,
) => data.order.map((ref) => priorityName(texts, items, ref)).join(', ');

/// The [order] with what the plan has on [today] or later, as the server ranks
/// it: what is not in the order comes after it.
List<PriorityRef> rankingOf(
  List<PlanItem> items,
  List<PriorityRef> order,
  LocalDate today,
  FeedView? feed,
) {
  final goals = [
    for (final item in items)
      if (item.contentFrom(today).any((data) => data is Goal) &&
          !isClosedGoal(item, feed))
        item.id,
  ]..sort();
  final all = [
    PriorityRef.payments,
    PriorityRef.everyday,
    PriorityRef.events,
    PriorityRef.line,
    PriorityRef.cushion,
    for (final id in goals) PriorityRef.goal(id),
  ];

  return [
    ...order.where(all.contains),
    ...all.where((ref) => !order.contains(ref)),
  ];
}
