import 'package:vektor_core/vektor_core.dart';

/// The one item of a kind that is not a list, in force on [today] or planned
/// for later.
PlanItem? planItemOf<T extends PlanItemData>(
  List<PlanItem> items,
  LocalDate today,
) => items
    .where((item) => item.contentFrom(today).any((data) => data is T))
    .firstOrNull;

/// Whether the goal [item] is closed. This device knows it only from the feed,
/// which has the goals of the plan.
bool isClosedGoal(PlanItem item, FeedView? feed) =>
    feed != null &&
    item.made.firstOrNull?.data is Goal &&
    item.deletedFrom == null &&
    feed.savings.every((view) => view.itemId != item.id);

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
