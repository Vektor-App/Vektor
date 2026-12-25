import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../choice_screen.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../plan/plan_item_name.dart';

/// The transactions that the payout [expected] on that day can have come with,
/// as the server asks: on its account, from the day [start] of the open period
/// on, and without another purpose.
List<AccountTransaction> inflowsOf(
  List<AccountTransaction> transactions,
  List<Account> accounts,
  List<PlanItem> items, {
  required LocalDate expected,
  required LocalDate? start,
}) {
  final accountId = switch (planItemOf<IncomeSchedule>(
    items,
    expected,
  )?.at(expected)) {
    IncomeSchedule(:final accountId) => accountId,
    _ => null,
  };
  final primary = {
    for (final Account(:id, :isPrimary) in accounts)
      if (isPrimary) id,
  };

  return [
    for (final transaction in transactions)
      if (transaction.minor > 0 &&
          !transaction.isTransfer &&
          primary.contains(transaction.accountId) &&
          (accountId == null || transaction.accountId == accountId) &&
          (start == null || transaction.occurredOn.compareTo(start) >= 0) &&
          switch (transaction.assignment) {
            null || OtherIncome() => true,
            _ => false,
          })
        transaction,
  ];
}

/// A list with a search. Null when nothing was chosen.
Future<AccountTransaction?> chooseInflow(
  BuildContext context, {
  required List<AccountTransaction> inflows,
  required List<Account> accounts,
  required Currency currency,
  required DateTime now,
  required String timeZone,
  String? selected,
}) async {
  final byId = {
    for (final inflow in inflows)
      inflow.id: (
        inflow: inflow,
        text: expenseText(
          context,
          inflow,
          accounts,
          now: now,
          timeZone: timeZone,
        ),
        amount: moneyText(context, Money(inflow.minor, currency)),
      ),
  };
  String note(String id) => '${byId[id]!.amount} · ${byId[id]!.text.note}';

  final chosen = await Navigator.of(context).push(
    MaterialPageRoute<String>(
      builder: (_) => ChoiceScreen(
        title: AppLocalizations.of(context).payoutInflow,
        values: [...byId.keys],
        selected: selected,
        labelOf: (id) => byId[id]!.text.name,
        noteOf: (_, id) => note(id),
        searchOf: (id) => '${byId[id]!.text.name} ${note(id)}',
      ),
    ),
  );

  return byId[chosen]?.inflow;
}
