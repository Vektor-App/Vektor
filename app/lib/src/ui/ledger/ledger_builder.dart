import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/pair.dart';
import '../../local/shared_record.dart';
import '../../local/user_data.dart';
import '../feed/feed_builder.dart';
import '../pairs/pairs_off_block.dart';
import '../screen_layout.dart';

/// The record of a shared ledger that a transaction is for.
typedef LinkedRecord = ({
  Pair pair,
  SharedRecord record,

  /// It was made of this transaction, so it follows it. Else the other one has
  /// made it, and it stays as it is.
  bool follows,

  /// With the other one, see [LedgerData.balanceOf]. Null: there are no numbers.
  Money? balance,
});

/// What the screens of the shared ledgers are drawn from.
class LedgerData {
  const LedgerData({
    required this.pairs,
    required this.records,
    required this.changes,
    required this.transactions,
    required this.shown,
    required this.isOn,
  });

  final List<Pair> pairs;

  /// Of every ledger, with the deleted ones, the last one first.
  final List<SharedRecord> records;

  /// Of every record, the last one first.
  final List<SharedChange> changes;

  /// Only of this user: nobody knows those of the other one.
  final List<AccountTransaction> transactions;
  final FeedData shown;

  /// The module. While it is off nobody is named (UC-24).
  final bool isOn;

  /// Those in whose ledger something can be recorded.
  List<Pair> get active => [
    for (final pair in pairs)
      if (pair.status == PairStatus.active) pair,
  ];

  Pair? pair(String id) => pairs.where((pair) => pair.id == id).firstOrNull;

  SharedRecord? record(String? id) =>
      records.where((record) => record.id == id).firstOrNull;

  List<SharedRecord> recordsOf(String pairId) => [
    for (final record in records)
      if (record.pairId == pairId) record,
  ];

  List<SharedChange> changesOf(String recordId) => [
    for (final change in changes)
      if (change.recordId == recordId) change,
  ];

  /// Above zero the other one owes the user.
  Money balanceOf(String pairId, Currency currency) =>
      shown.feed?.shared
          .where((view) => view.pairId == pairId)
          .firstOrNull
          ?.balance ??
      Money(0, currency);

  /// Whether this user has made the record, not the other one.
  bool isOwn(String recordId) =>
      changesOf(recordId).any((change) => change.was == null && change.isOwn);

  /// Of this user.
  AccountTransaction? transactionOf(String recordId) => transactions
      .where((one) => one.assignment?.sharedRecordId == recordId)
      .firstOrNull;

  /// Null: it is for nothing of the kind, or it is not shown.
  LinkedRecord? linkedTo(Assignment? purpose) =>
      isOn ? recordFor(purpose) : null;

  /// Also while the module is off: it still follows the transaction.
  LinkedRecord? recordFor(Assignment? purpose) {
    final record = this.record(purpose?.sharedRecordId);
    final pair = record == null ? null : this.pair(record.pairId);
    if (pair == null) return null;

    return (
      pair: pair,
      record: record!,
      follows: pair.status == PairStatus.active && isOwn(record.id),
      balance: shown.feed == null
          ? null
          : balanceOf(pair.id, shown.feed!.canSpend.untilPayout.currency),
    );
  }

  /// The records of the others that [transaction] can be the money of: they have
  /// made them, and no transaction of the user is there yet. The nearest amount
  /// goes first.
  List<SharedRecord> candidatesFor(
    AccountTransaction transaction, {
    required bool isSettlement,
  }) {
    int apart(SharedRecord record) =>
        (record.minor - transaction.minor.abs()).abs();
    final activeIds = {for (final pair in active) pair.id};

    return [
      for (final record in records)
        if (!record.isDeleted &&
            record.isSettlement == isSettlement &&
            activeIds.contains(record.pairId) &&
            (record.payer == Payer.me) == (transaction.minor < 0) &&
            !isOwn(record.id) &&
            switch (transactionOf(record.id)) {
              null => true,
              final other => other.id == transaction.id,
            })
          record,
    ]..sort((a, b) => apart(a).compareTo(apart(b)));
  }
}

/// What a record makes of the balance: above zero the other one owes the user
/// more. Nothing when it is deleted. Null: the shares are not the whole.
Money? claimOf(
  Money amount,
  Payer payer,
  ShareSpec? shares, {
  bool isDeleted = false,
}) {
  if (isDeleted) return Money(0, amount.currency);

  final Money owed;
  try {
    owed = shares == null ? amount : Shares.split(amount, shares, payer).other;
  } on DomainError {
    return null;
  }

  return payer == Payer.me ? owed : Money(0 - owed.minor, owed.currency);
}

/// The same of a [record] that is there.
Money claimOfRecord(SharedRecord record, Currency currency) => claimOf(
  Money(record.minor, currency),
  record.payer,
  record.shares,
  isDeleted: record.isDeleted,
)!;

/// Of the [records] of one ledger.
Money balanceAfter(List<SharedRecord> records, Currency currency) =>
    records.fold(
      Money(0, currency),
      (sum, record) => sum + claimOfRecord(record, currency),
    );

/// Gives them to [builder], null until they are read.
class LedgerDataBuilder extends StatelessWidget {
  const LedgerDataBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, LedgerData? ledger) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: data.pairs,
      builder: (_, pairs) => StreamBuilder(
        stream: data.sharedRecords,
        builder: (_, records) => StreamBuilder(
          stream: data.sharedChanges,
          builder: (_, changes) => StreamBuilder(
            stream: data.transactions,
            builder: (_, transactions) => FeedDataBuilder(
              data: data,
              timeZone: timeZone,
              builder: (context, shown) => builder(context, switch ((
                settings.data,
                pairs.data,
                records.data,
                changes.data,
                transactions.data,
                shown,
              )) {
                (
                  final settings?,
                  final pairs?,
                  final records?,
                  final changes?,
                  final transactions?,
                  final shown?,
                ) =>
                  LedgerData(
                    pairs: pairs,
                    records: records,
                    changes: changes,
                    transactions: transactions,
                    shown: shown,
                    isOn: settings.hasSharedExpenses,
                  ),
                _ => null,
              }),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The same for a screen of the module that only shows something. Another device
/// can turn it off while the screen is open: then that is said in its place
/// (UC-24). A form stays, see `CommandForm.moduleOff`.
class LedgerBuilder extends StatelessWidget {
  const LedgerBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, LedgerData? ledger) builder;

  @override
  Widget build(BuildContext context) => LedgerDataBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, ledger) => ledger?.isOn ?? true
        ? builder(context, ledger)
        : ScreenLayout(
            header: BackHeader(
              title: AppLocalizations.of(context).sharedExpenses,
            ),
            children: [PairsOffBlock(data: data)],
          ),
  );
}
