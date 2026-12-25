import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import 'savings_text.dart';

export '../plan/plan_items.dart' show rankingOf;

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
