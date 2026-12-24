import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';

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

/// The one item of a kind that is not a list, in force on [today] or planned
/// for later.
PlanItem? planItemOf<T extends PlanItemData>(
  List<PlanItem> items,
  LocalDate today,
) => items
    .where((item) => item.contentFrom(today).any((data) => data is T))
    .firstOrNull;
