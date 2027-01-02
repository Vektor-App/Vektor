import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/pair.dart';
import '../../local/settings.dart';
import '../../local/shared_record.dart';
import '../../local/user_data.dart';
import '../feed/feed_builder.dart';
import '../pairs/pair_text.dart';
import '../pairs/pairs_off_block.dart';
import '../screen_layout.dart';

/// The record of a shared ledger that a transaction is for.
typedef LinkedRecord = ({
  Pair pair,
  SharedRecord record,

  /// It was made of an own transaction, so it follows it. False: the transaction
  /// was linked to it later, and it stays as it is. Null: it is not known, so
  /// nothing is promised.
  bool? follows,

  /// With the other one, see [LedgerData.balanceOf]. Null: there are no numbers.
  Money? balance,
});

/// What the screens of the shared ledgers are drawn from.
class LedgerData {
  LedgerData({
    required this.pairs,
    required this.records,
    required this.changes,
    required this.transactions,
    required this.transactionChanges,
    required this.duplicates,
    required this.shown,
    required this.settings,
  });

  final List<Pair> pairs;

  /// Of every ledger, with the deleted ones, the last one first.
  final List<SharedRecord> records;

  /// Of every record, the last one first.
  final List<SharedChange> changes;

  /// Only of this user: nobody knows those of the other one.
  final List<AccountTransaction> transactions;

  /// Of every one of them, in no order.
  final List<TransactionChange> transactionChanges;

  /// Also those that are decided.
  final List<DuplicateItem> duplicates;
  final FeedData shown;

  final Settings settings;

  /// The module. While it is off nobody is named (UC-24).
  bool get isOn => settings.hasSharedExpenses;

  /// The module that hides a ledger in [currency] while it is off. Null: the
  /// ledger is shown.
  Module? offFor(Currency currency) => !isOn
      ? Module.sharedExpenses
      : settings.hides(currency)
      ? Module.secondCurrency
      : null;

  /// See [showsLedgerCode].
  bool showsCode(Currency currency) => showsLedgerCode(settings, currency);

  /// Those in whose ledger something in [currency] can be recorded.
  List<Pair> activeIn(Currency currency) => [
    for (final pair in pairs)
      if (pair.status == PairStatus.active && pair.currency == currency) pair,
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
  Money balanceOf(Pair pair) =>
      shown.feed?.shared
          .where((view) => view.pairId == pair.id)
          .firstOrNull
          ?.balance ??
      Money(0, pair.currency);

  /// Whether this user has made the record, not the other one.
  bool isOwn(String recordId) =>
      changesOf(recordId).any((change) => change.was == null && change.isOwn);

  /// Its transaction is there, and may be the same as another one.
  bool _isAwaited(String recordId) => duplicates.any(
    (item) => item.isWaiting && item.purpose?.sharedRecordId == recordId,
  );

  /// Whether a transaction of this user is the money of it, or may be.
  bool hasTransaction(String recordId) =>
      transactionOf(recordId) != null || _isAwaited(recordId);

  /// Whether a transaction of this user can be linked to it.
  bool isFree(SharedRecord record) =>
      !record.isDeleted &&
      !record.isOtherCurrency &&
      pair(record.pairId)?.status == PairStatus.active &&
      (record.isSettlement || record.payer == Payer.me) &&
      !hasTransaction(record.id);

  /// What the other one has done to the record of [transaction], so that nobody
  /// has said what that was any more. Null: it is not so, or this user has said
  /// it while the record was that of the transaction.
  ({Pair pair, SharedChange change})? undoneBy(AccountTransaction transaction) {
    if (!isOn || transaction.assignment != null) return null;

    final said =
        transactionChanges
            .whereType<AssignmentChange>()
            .where((change) => change.transactionId == transaction.id)
            .toList()
          ..sort((a, b) => a.at.compareTo(b.at));
    final record = said.isEmpty || said.last.became != null
        ? null
        : this.record(said.last.was?.sharedRecordId);
    if (record == null) return null;

    final linked = said.lastWhere(
      (change) => change.became?.sharedRecordId == record.id,
      orElse: () => said.last,
    );
    final change = changesOf(record.id)
        .where(
          (change) =>
              change.was != null &&
              !change.at.isAfter(said.last.at) &&
              (change.became.isDeleted ?? false || change.became.payer != null),
        )
        .firstOrNull;
    final pair = this.pair(record.pairId);
    // The other one can have put the payer back before it reached the user.
    final isUndone =
        change != null &&
        (change.became.isDeleted ??
            (change.became.payer == Payer.me) != (transaction.minor < 0));

    // Else the user has taken it off the record before, or has done this too.
    return pair == null ||
            change == null ||
            !isUndone ||
            change.isOwn ||
            change.at.isBefore(linked.at)
        ? null
        : (pair: pair, change: change);
  }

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
      follows: pair.status == PairStatus.active
          ? transactionOf(record.id)?.isRecordAuthor
          : false,
      balance: shown.feed == null ? null : balanceOf(pair),
    );
  }

  /// The records that [transaction] can be the money of: no other one of the user
  /// is there. They are in the [currency] of its account. The nearest amount goes
  /// first.
  List<SharedRecord> candidatesFor(
    AccountTransaction transaction,
    Currency currency, {
    required bool isSettlement,
  }) {
    int apart(SharedRecord record) =>
        (record.minor - transaction.minor.abs()).abs();

    return [
      for (final record in records)
        if (record.isSettlement == isSettlement &&
            pair(record.pairId)?.currency == currency &&
            (record.payer == Payer.me) == (transaction.minor < 0) &&
            (isFree(record) ||
                transaction.assignment?.sharedRecordId == record.id))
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
            builder: (_, transactions) => StreamBuilder(
              stream: data.transactionChanges,
              builder: (_, transactionChanges) => StreamBuilder(
                stream: data.duplicates,
                builder: (_, duplicates) => FeedDataBuilder(
                  data: data,
                  timeZone: timeZone,
                  builder: (context, shown) => builder(context, switch ((
                    settings.data,
                    pairs.data,
                    records.data,
                    changes.data,
                    transactions.data,
                    transactionChanges.data,
                    duplicates.data,
                    shown,
                  )) {
                    (
                      final settings?,
                      final pairs?,
                      final records?,
                      final changes?,
                      final transactions?,
                      final transactionChanges?,
                      final duplicates?,
                      final shown?,
                    ) =>
                      LedgerData(
                        pairs: pairs,
                        records: records,
                        changes: changes,
                        transactions: transactions,
                        transactionChanges: transactionChanges,
                        duplicates: duplicates,
                        shown: shown,
                        settings: settings,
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
