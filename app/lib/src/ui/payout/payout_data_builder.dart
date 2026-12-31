import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../local/account_transaction.dart';
import '../../local/confirmed_payout.dart';
import '../../local/item_mark.dart';
import '../../local/period.dart';
import '../../local/savings_event.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../debts/debts_builder.dart';
import '../feed/feed_builder.dart';
import '../ledger/ledger_builder.dart';

/// What the screens of a payout are drawn from.
typedef PayoutData = ({
  FeedData shown,

  /// The plan.
  List<PlanItem> items,
  List<AccountTransaction> transactions,
  List<Transfer> transfers,
  List<SavingsEvent> savingsEvents,
  List<ItemMark> marks,
  List<ConfirmedPayout> payouts,
  List<Period> periods,
  DebtsData debts,
  LedgerData ledger,
});

/// Gives them to [builder], null until all of them are read.
class PayoutDataBuilder extends StatelessWidget {
  const PayoutDataBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, PayoutData? shown) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (_, items) => StreamBuilder(
      stream: data.transactions,
      builder: (_, transactions) => StreamBuilder(
        stream: data.transfers,
        builder: (_, transfers) => StreamBuilder(
          stream: data.savingsEvents,
          builder: (_, savingsEvents) => StreamBuilder(
            stream: data.itemMarks,
            builder: (_, marks) => StreamBuilder(
              stream: data.payouts,
              builder: (_, payouts) => StreamBuilder(
                stream: data.periods,
                builder: (_, periods) => DebtsDataBuilder(
                  data: data,
                  timeZone: timeZone,
                  builder: (_, debts) => LedgerDataBuilder(
                    data: data,
                    timeZone: timeZone,
                    builder: (context, ledger) => builder(context, switch ((
                      debts,
                      ledger,
                      items.data,
                      transactions.data,
                      transfers.data,
                      savingsEvents.data,
                      marks.data,
                      payouts.data,
                      periods.data,
                    )) {
                      (
                        final debts?,
                        final ledger?,
                        final items?,
                        final transactions?,
                        final transfers?,
                        final savingsEvents?,
                        final marks?,
                        final payouts?,
                        final periods?,
                      ) =>
                        (
                          shown: debts.shown,
                          items: items,
                          transactions: transactions,
                          transfers: transfers,
                          savingsEvents: savingsEvents,
                          marks: marks,
                          payouts: payouts,
                          periods: periods,
                          debts: debts,
                          ledger: ledger,
                        ),
                      _ => null,
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
