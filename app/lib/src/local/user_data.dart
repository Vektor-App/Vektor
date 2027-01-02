import 'dart:async';

import 'package:drift/drift.dart' show ComparableExpr;
import 'package:flutter/foundation.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'account.dart';
import 'account_transaction.dart';
import 'confirmed_payout.dart';
import 'debt.dart';
import 'deviation.dart';
import 'duplicate.dart';
import 'exchange.dart';
import 'imported_file.dart';
import 'item_mark.dart';
import 'local_db.dart';
import 'name_key.dart';
import 'original_notification.dart';
import 'pair.dart';
import 'period.dart';
import 'plan_row.dart';
import 'reserve_entry.dart';
import 'review_item.dart';
import 'savings_event.dart';
import 'scenario.dart';
import 'settings.dart';
import 'shared_record.dart';
import 'template_row.dart';
import 'time_zone.dart';
import 'transfer.dart';
import 'transfer_rule.dart';

/// The feed on this device. Without a [view] it could not be computed, or it
/// [isUnreadable]: it is of a newer version than the app. [hasUnsent]: the server
/// does not have every record of this device yet.
typedef SavedFeed = ({FeedView? view, bool isUnreadable, bool hasUnsent});

/// Without a notification of an app for so many days there is a warning.
const defaultSilenceDays = 3;

/// What the screens read of the data of a user, and how they change it.
class UserData {
  UserData(
    this._db,
    this.engine,
    this._clock,
    this._random, {
    this._device,
    this._syncTimeout = const Duration(seconds: 10),
  });

  final LocalDb _db;
  final SyncEngine engine;
  final Clock _clock;
  final RandomSource _random;

  /// This one: the accounts of its apps are known.
  final DeviceId? _device;

  /// How long a saved change may take to come back.
  final Duration _syncTimeout;

  /// Null until the first sync.
  late final Stream<Settings?> settings = _db
      .watchRows(_db.users, Settings.fromJson)
      .map((rows) => rows.firstOrNull);

  /// Without the archived ones, by name.
  late final Stream<List<Account>> accounts = allAccounts.map(
    (accounts) => [
      for (final account in accounts)
        if (!account.isArchived) account,
    ],
  );

  /// With the archived ones, by name.
  late final Stream<List<Account>> allAccounts = _both(
    everyAccount,
    _hiddenAccounts,
    (accounts, hidden) => [
      for (final account in accounts)
        if (!hidden.contains(account.id)) account,
    ],
  );

  /// Also those that the user does not see now, because the module of the second
  /// currency is off (UC-24).
  late final Stream<List<Account>> everyAccount = _db
      .watchRows(_db.accounts, Account.fromJson)
      .map((rows) => [...rows]..sort(_byName));

  /// Their ids.
  late final Stream<Set<String>> _hiddenAccounts = _both(
    everyAccount,
    settings,
    (accounts, settings) => {
      if (!(settings?.hasSecondCurrency ?? false))
        for (final account in accounts)
          if (!account.isPrimary) account.id,
    },
  );

  /// The ids of the transactions on them.
  late final Stream<Set<String>> hiddenTransactions = _both(
    _db.watchRows(_db.transactions, readTransaction),
    _hiddenAccounts,
    (rows, hidden) => {
      for (final (:transaction, mergedInto: _, isGone: _) in rows)
        if (hidden.contains(transaction.accountId)) transaction.id,
    },
  );

  /// The archived and the hidden ones count too: from the first one on the server
  /// keeps the main currency.
  late final Stream<bool> hasAccounts = everyAccount.map(
    (accounts) => accounts.isNotEmpty,
  );

  /// What keeps the second currency: an account in it, also an archived or a
  /// hidden one, or an active link whose ledger is in it.
  late final Stream<({bool hasAccount, Pair? pair})> secondCurrencyUse = _both(
    _both(everyAccount, pairs, (accounts, pairs) => (accounts, pairs)),
    settings,
    (used, settings) => (
      hasAccount: used.$1.any((account) => !account.isPrimary),
      pair: used.$2
          .where(
            (pair) =>
                pair.status == PairStatus.active &&
                pair.currency == settings?.secondCurrency,
          )
          .firstOrNull,
    ),
  );

  /// With all their versions, also the deleted ones.
  late final Stream<List<PlanItem>> planItems = _both(
    _planRows,
    archivedItems,
    (rows, archived) => planItemsOf(rows, archived: archived.keys),
  );

  /// When the goals in the archive were archived, by their ids.
  late final Stream<Map<String, DateTime>> archivedItems = _db
      .watchRows(_db.planItems, readArchivedItem)
      .map(Map.fromEntries);

  /// Every change of the plan, the last one first.
  late final Stream<List<PlanRow>> planHistory = _planRows.map(planHistoryOf);

  late final Stream<List<PlanRow>> _planRows = _db.watchRows(
    _db.planVersions,
    readPlanVersion,
  );

  /// In no order.
  late final Stream<List<Period>> periods = _db.watchRows(
    _db.periods,
    readPeriod,
  );

  /// Those that were confirmed, in no order.
  late final Stream<List<ConfirmedPayout>> payouts = _db.watchRows(
    _db.payouts,
    readConfirmedPayout,
  );

  /// Of the payments and the events, in no order.
  late final Stream<List<ItemMark>> itemMarks = _db.watchRows(
    _db.itemMarks,
    readItemMark,
  );

  /// What was changed for one period only, in no order.
  late final Stream<List<Deviation>> deviations = _db.watchRows(
    _db.deviations,
    readDeviation,
  );

  /// Of the contingency reserve, the last one first.
  late final Stream<List<ReserveEntry>> reserveEntries = _db
      .watchRows(_db.reserveEntries, readReserveEntry)
      .map((entries) => [...entries]..sort((a, b) => b.at.compareTo(a.at)));

  /// What else than the transfers has changed the goals and the cushion, in no
  /// order.
  late final Stream<List<SavingsEvent>> savingsEvents = _db.watchRows(
    _db.savingsEvents,
    readSavingsEvent,
  );

  /// In no order.
  late final Stream<List<Transfer>> transfers = _db.watchRows(
    _db.transfers,
    readTransfer,
  );

  /// The smallest amount first.
  late final Stream<List<TransferRule>> transferRules = _db
      .watchRows(_db.transferRules, readTransferRule)
      .map(
        (rules) => [...rules]
          ..sort((a, b) {
            final byAmount = a.minor.compareTo(b.minor);

            return byAmount == 0 ? a.id.compareTo(b.id) : byAmount;
          }),
      );

  /// How notifications are read, by the package of the app.
  late final Stream<List<SavedTemplate>> templates = _db
      .watchRows(_db.templates, readTemplateRow)
      .map(
        (templates) => [...templates]
          ..sort((a, b) {
            final byPackage = a.template.package.compareTo(b.template.package);

            return byPackage == 0 ? a.id.compareTo(b.id) : byPackage;
          }),
      );

  /// How statements are read, in no order.
  late final Stream<List<SavedStatementTemplate>> statementTemplates = _db
      .watchRows(_db.templates, readStatementTemplateRow);

  /// The files that were imported, the last one first.
  late final Stream<List<ImportedFile>> imports = _db
      .watchRows(_db.imports, readImportedFile)
      .map(
        (files) =>
            [...files]..sort((a, b) => b.importedAt.compareTo(a.importedAt)),
      );

  /// The apps that the devices of the user read, in no order.
  late final Stream<List<NotificationSource>> notificationSources = _db
      .watchRows(_db.notificationSources, readNotificationSource);

  /// Of all accounts, the last one first. The records of this device that the
  /// server does not have yet are not there, and neither are those that may be
  /// the same as another one, until the user decides about them.
  late final Stream<List<AccountTransaction>> transactions = _both(
    _both(
      _db.watchRows(_db.transactions, readTransaction).map(transactionsOf),
      _hiddenAccounts,
      (transactions, hidden) => [
        for (final transaction in transactions)
          if (!hidden.contains(transaction.accountId)) transaction,
      ],
    ),
    duplicates,
    (transactions, duplicates) {
      final undecided = {
        for (final item in duplicates)
          if (item.isWaiting) item.laterId,
      };

      return [
        for (final transaction in transactions)
          if (!undecided.contains(transaction.id)) transaction,
      ];
    },
  );

  /// Of all transactions, also those that do not count, in no order.
  late final Stream<List<TransactionRecord>> records = _both(
    _db.watchRows(_db.transactions, TransactionRecord.fromJson),
    _hiddenAccounts,
    (records, hidden) => [
      for (final record in records)
        if (!hidden.contains(record.transaction.accountId)) record,
    ],
  );

  /// The possible duplicates, also those that are decided, in no order.
  late final Stream<List<DuplicateItem>> duplicates = _db.watchRows(
    _db.reviewItems,
    readDuplicate,
  );

  /// Of all transactions, in no order.
  late final Stream<List<TransactionChange>> transactionChanges = _db.watchRows(
    _db.transactionHistory,
    readTransactionChange,
  );

  /// The people outside the app, with the archived ones, by name.
  late final Stream<List<Counterparty>> counterparties = _db
      .watchRows(_db.counterparties, readCounterparty)
      .map(
        (people) => [...people]
          ..sort((a, b) {
            final byName = nameKey(a.name).compareTo(nameKey(b.name));

            return byName == 0 ? a.id.compareTo(b.id) : byName;
          }),
      );

  /// With everybody, the last one first.
  late final Stream<List<DebtRecord>> debtRecords = _db
      .watchRows(_db.debtRecords, readDebtRecord)
      .map(debtRecordsOf);

  /// Also while their module is off, the last one first.
  late final Stream<List<ExchangeRecord>> exchanges = _db
      .watchRows(_db.exchanges, readExchange)
      .map(
        (exchanges) => [...exchanges]
          ..sort((a, b) {
            final byDay = b.date.compareTo(a.date);

            return byDay == 0 ? b.id.compareTo(a.id) : byDay;
          }),
      );

  /// Also while their module is off. Those of a broken link come after the
  /// others, then those of a deleted account, each by the login of the other one.
  late final Stream<List<Pair>> pairs = _db
      .watchRows(_db.pairs, readPair)
      .map(
        (pairs) => [...pairs]
          ..sort((a, b) {
            int rank(Pair pair) => pair.partner == null
                ? 2
                : pair.status == PairStatus.broken
                ? 1
                : 0;
            final byRank = rank(a).compareTo(rank(b));
            final byLogin = (a.partner ?? '').toLowerCase().compareTo(
              (b.partner ?? '').toLowerCase(),
            );

            return byRank != 0
                ? byRank
                : byLogin != 0
                ? byLogin
                : a.id.compareTo(b.id);
          }),
      );

  /// Of every ledger, also while the module is off, with the deleted ones: the
  /// last one first.
  late final Stream<List<SharedRecord>> sharedRecords = _both(
    _both(
      _db.watchRows(_db.sharedExpenses, readSharedExpense),
      _db.watchRows(_db.settlements, readSettlement),
      (expenses, settlements) => [...expenses, ...settlements],
    ),
    sharedChanges,
    sharedRecordsOf,
  );

  /// Of every record, the last one first.
  late final Stream<List<SharedChange>> sharedChanges = _db
      .watchRows(_db.sharedHistory, readSharedChange)
      .map(
        (changes) => [...changes]
          ..sort((a, b) {
            final byMoment = b.at.compareTo(a.at);

            return byMoment == 0 ? b.id.compareTo(a.id) : byMoment;
          }),
      );

  /// Also while their module is off, by name.
  late final Stream<List<Scenario>> scenarios = _db
      .watchRows(_db.scenarios, readScenario)
      .map(
        (scenarios) => [...scenarios]
          ..sort((a, b) {
            final byName = nameKey(a.name).compareTo(nameKey(b.name));

            return byName == 0 ? a.id.compareTo(b.id) : byName;
          }),
      );

  /// What the user decides or has decided about, in no order.
  late final Stream<List<ReviewItem>> reviewItems = _db.watchRows(
    _db.reviewItems,
    readReviewItem,
  );

  /// The notifications that were not recognized, the last one first.
  late final Stream<List<UnrecognizedItem>> unrecognized = _db
      .watchRows(_db.reviewItems, readUnrecognizedItem)
      .map((items) => items..sort((a, b) => b.postedAt.compareTo(a.postedAt)));

  /// The ids of those that were entered by hand here, not sent yet.
  late final Stream<Set<String>> replaced = _db.watchFeed().map(
    (cached) => {
      for (final command in cached.unsent)
        if (command case RecordTransaction(:final replacesReviewItemId?))
          replacesReviewItemId,
    },
  );

  /// As the server has computed it last, with the records of this device that it
  /// does not have yet.
  late final Stream<SavedFeed> feed = _db.watchFeed().map(
    (cached) => _readFeed(cached, _device, now()),
  );

  /// How many records were sent after more than 30 days without a connection. 0
  /// again when the user leaves the app or makes a new record.
  final sentAfterLongOffline = ValueNotifier(0);

  /// The last command that has linked a payment to its transaction, so that it
  /// can be undone. Null again when the user leaves the app or does something
  /// else.
  final confirmedPayment = ValueNotifier<MarkPayment?>(null);

  /// What a rule has set aside and the user has taken back, so that it can say
  /// where the money is now, until [hideTakenBack]. Null again when the user
  /// leaves the app.
  final takenBack = ValueNotifier<SetAsideByRule?>(null);

  /// The transactions that were entered here and that the server has joined with
  /// another one into a transfer, until [hideJoined].
  final joined = ValueNotifier<List<String>>(const []);

  /// The records that the server has refused, until [discard].
  late final Stream<List<OutboxEntry>> refused = _db.watchRefused();

  /// Of the [feed], by the id of the account.
  late final Stream<Map<String, BalanceView>> balances = feed.map(
    (feed) => {
      for (final balance
          in feed.view?.current.balances ?? const <BalanceView>[])
        balance.accountId: balance,
    },
  );

  /// The id of the account of the last transaction that was entered here.
  late final Stream<String?> lastAccount = _db.watchLastAccount();

  /// The one that a new entry starts with: that of the last transaction, else the
  /// first everyday one. Null while there is none.
  Future<Account?> entryAccount() async {
    final last = await lastAccount.first;
    final active = await accounts.first;

    return active.where((account) => account.id == last).firstOrNull ??
        active
            .where((account) => account.type == AccountType.everyday)
            .firstOrNull ??
        active.firstOrNull;
  }

  DateTime now() => _clock.now();

  /// False after an app update until the next sync: what is new in this version
  /// is not here yet.
  bool get isLoaded => _db.rev > 0;

  /// A flush can end before everything is sent, the next one goes on.
  void addSent(FlushReport report) {
    if (report.wasLongOffline) sentAfterLongOffline.value += report.sent;
  }

  /// Not when the user has said that it is a transfer.
  void addResult(Command command, CommandResult result) {
    if (command is! RecordTransaction || command.assignment != null) return;

    if (result.result case {
      'transactionId': final String id,
      'otherSideId': String(),
    }) {
      joined.value = [...joined.value, id];
    }
  }

  /// Throws what [submit] throws. [byRule] is the only part of its transfer.
  Future<void> takeBack(CommandId id, SetAsideByRule byRule) async {
    final SetAsideByRule(:transactionId, :target, :amount) = byRule;
    // Also for a lost answer: it is said when the money is not set aside.
    takenBack.value = byRule;

    await submit(
      Unassign(
        id,
        transactionId: transactionId,
        assignment: ToSavings([Split(target, amount)]),
      ),
    );
  }

  void hideTakenBack() => takenBack.value = null;

  void hideJoined(String id) => joined.value = [
    for (final other in joined.value)
      if (other != id) other,
  ];

  CommandId newCommandId() => CommandId.random(_random);

  /// Saves an entry on this device; it is sent as soon as there is a connection.
  Future<void> record(Command command) async {
    confirmedPayment.value = null;

    if (command case RecordTransaction(:final accountId)) {
      await _db.saveLastAccount(accountId);
    }

    await engine.record(command);
    sentAfterLongOffline.value = 0;
  }

  Future<void> discard(CommandId id) => _db.discard(id);

  /// Needs a connection. Completes when the change is in the replica too, so the
  /// screens show it. Throws [ServerUnavailable] also when it was saved but does
  /// not come back: the same command can be sent again. The result is null when
  /// another device was faster.
  Future<CommandResult?> submit(Command command) async {
    // Its undo can fail, and is then tried again.
    if (!_isUndo(command)) {
      confirmedPayment.value =
          command is MarkPayment && command.transactionId != null
          ? command
          : null;
    }

    final CommandResult result;

    try {
      result = await engine.submit(command);
    } on DomainError catch (error) {
      if (_isDoneElsewhere(command, error.code)) return null;

      rethrow;
    }

    await _reached(result.rev);
    // The screens read the replica again a moment after it has changed.
    await settings.take(1).drain<void>();

    return result;
  }

  /// The caught notifications that are on this device, the last one first. Of the
  /// app [package] or of all.
  Future<List<OriginalNotification>> originals({String? package}) async =>
      _db.watchOriginals(from: await _oldestOriginal(), package: package).first;

  /// By the [OriginalNotification.sourceRef]. Those that are too old to be shown
  /// can wait here for [purgeOriginals].
  Future<OriginalNotification?> original(String sourceRef) async =>
      (await originals())
          .where((original) => original.sourceRef == sourceRef)
          .firstOrNull;

  /// How many notifications of each app were not kept, by the package, for as
  /// long as the texts of the others are kept.
  late final Stream<Map<String, int>> droppedCounts = _db.watchDroppedCounts();

  Future<void> purgeOriginals() async => _db.purgeOriginals(
    from: await _oldestOriginal(),
    until: now().add(const Duration(days: originalsKeptDays)),
  );

  /// What became of the [originals] on the server: the [OriginalNotification
  /// .sourceRef] of those with a transaction, also a deleted one, and of those
  /// that wait for the user or were dismissed. [unsent] are the ones with an
  /// amount that the server does not have yet.
  Future<
    ({
      Set<String> transactions,
      Set<String> waiting,
      Set<String> dismissed,
      Set<String> unsent,
    })
  >
  recordedOf(List<OriginalNotification> originals) async {
    final refs = {for (final original in originals) original.sourceRef};
    Set<String> known(Iterable<String> found) => refs.intersection({...found});

    final cached = await _db.watchFeed().first;
    final transactions = await _db
        .watchRows(_db.transactions, _readSourceRef)
        .first;
    final items = await _db
        .watchRows(
          _db.reviewItems,
          (row) => (ref: _readSourceRef(row), status: row['status']),
        )
        .first;

    return (
      transactions: known(transactions),
      waiting: known([
        for (final (:ref, :status) in items)
          if (status == 'waiting') ref,
      ]),
      dismissed: known([
        for (final (:ref, :status) in items)
          if (status == 'dismissed') ref,
      ]),
      unsent: known([
        for (final command in cached.unsent)
          if (command case RecordNotification(
            :final sourceRef,
            parsed: != null,
          ))
            sourceRef,
      ]),
    );
  }

  /// Completes when the server has every record and the screens show it, or when
  /// that has to wait for a connection.
  Future<void> sent() async {
    await Future.any<void>([
      allSent(),
      engine.status.firstWhere((status) => !status.online),
    ]).timeout(_syncTimeout, onTimeout: () {});
  }

  /// Completes when the server has every record that it can take.
  Future<void> allSent() =>
      _db.watchFeed().firstWhere((cached) => cached.unsent.isEmpty);

  /// The first moment of the last day that is kept.
  Future<DateTime> _oldestOriginal() async {
    final timeZone = await this.timeZone();
    final today = dayOf(inTimeZone(now(), timeZone));

    return atClock(
      dayOf(
        DateTime.utc(today.year, today.month, today.day - originalsKeptDays),
      ),
      timeZone,
      hour: 0,
      minute: 0,
    );
  }

  /// Empty before the setup, then the one of the device counts.
  Future<String> timeZone() async =>
      (await _db.readRows(
        _db.users,
        Settings.fromJson,
      )).firstOrNull?.timeZone ??
      '';

  /// The texts that the template [id] was tried on. Only on this device.
  Future<List<String>> samplesOf(String id) => _db.samplesOf(id);

  /// At once, also when nothing else of the template is saved.
  Future<void> removeSample(String id, String sample) =>
      _db.removeSample(id, sample);

  /// Gives the id of the template. Throws what [submit] throws. The [samples]
  /// stay on this device.
  Future<String> saveTemplate(
    SaveTemplate command,
    List<String> samples,
  ) async {
    final id = await _saveTemplate(command);
    await _db.saveSamples(id, samples);

    return id;
  }

  /// The app [package] is read with the template [templateId] on this device from
  /// now on. Its account and what else the user has set for it stay. An app that
  /// is not read here is left alone. Throws what [submit] throws.
  Future<void> useTemplate(
    String templateId, {
    required String package,
    required DeviceId device,
  }) async {
    final source = await _sourceOf(package, device);
    if (source == null || source.templateId == templateId) return;

    await submit(
      SaveNotificationSource(
        newCommandId(),
        package: package,
        appLabel: source.appLabel,
        templateId: templateId,
        accountId: source.accountId,
        silenceDays: source.silenceDays,
        warningHidden: source.warningHidden,
      ),
    );
  }

  Future<NotificationSource?> _sourceOf(
    String package,
    DeviceId device,
  ) async => (await notificationSources.first)
      .where(
        (source) =>
            source.deviceId == device.value && source.package == package,
      )
      .firstOrNull;

  /// Saves a template from a file and reads the app with it on this device, for
  /// the account [accountId]. What else the user has set for the app stays.
  /// Throws what [submit] throws; then the same [command] can be sent again.
  Future<void> importTemplate(
    SaveTemplate command, {
    required String appLabel,
    required String accountId,
    required DeviceId device,
  }) async {
    final package = (command.template as NotificationTemplate).package;
    final templateId = await _saveTemplate(command);
    // Only now the replica is as new as the server.
    final was = await _sourceOf(package, device);

    await submit(
      SaveNotificationSource(
        newCommandId(),
        package: package,
        appLabel: appLabel,
        templateId: templateId,
        accountId: accountId,
        silenceDays: was?.silenceDays ?? defaultSilenceDays,
        warningHidden: was?.warningHidden ?? false,
      ),
    );
  }

  /// Gives the id of the template.
  Future<String> _saveTemplate(SaveTemplate command) async {
    final saved = await submit(command);

    return command.templateId ??
        (saved!.result! as Map)['templateId'] as String;
  }

  /// Another device was faster.
  static bool _isDoneElsewhere(
    Command command,
    DomainErrorCode code,
  ) => switch (command) {
    ArchiveAccount() ||
    DeleteAccount() ||
    // A goal can be on another account than was asked for.
    RestoreArchived(kind: ArchivedKind.account || ArchivedKind.counterparty) ||
    ArchiveCounterparty() ||
    DeleteCounterparty() ||
    DeleteDebtRecord() ||
    DeleteSharedExpense() ||
    DeleteSettlement() ||
    DeleteTransaction() ||
    DeletePlanItem() ||
    DeleteScenario() ||
    DeleteTemplate() ||
    DeleteTransferRule() => code == DomainErrorCode.notFound,
    // Not found can be what it was for.
    Assign(
      expectStatus: ExpectedStatus.waiting,
      assignment: EventSpend() ||
          PaymentPaid() ||
          ToSavings() ||
          Shared() ||
          Settlement(),
    ) ||
    Assign(expectStatus: ExpectedStatus.waiting, otherAccountId: String()) ||
    // Not found can be the person.
    RecordDebt(expectStatus: ExpectedStatus.waiting) ||
    // Not found can be the pair.
    RecordSharedExpense(expectStatus: ExpectedStatus.waiting) ||
    RecordSettlement(expectStatus: ExpectedStatus.waiting) ||
    DismissUnrecognized() => code == DomainErrorCode.alreadyReviewed,
    // Not found: the one who has invited is gone.
    AnswerInvitation() ||
    ResolveDuplicate() ||
    Unmerge() ||
    ResolveHold() ||
    MarkEveryday() ||
    Assign(expectStatus: ExpectedStatus.waiting) ||
    Unassign() ||
    CancelWithdrawal() =>
      code == DomainErrorCode.alreadyReviewed ||
          code == DomainErrorCode.notFound,
    _ => false,
  };

  /// Of the [confirmedPayment].
  bool _isUndo(Command command) =>
      command is MarkPayment &&
      command.mark == PaymentMark.unpaid &&
      command.itemId == confirmedPayment.value?.itemId &&
      command.occurrence == confirmedPayment.value?.occurrence;

  Future<void> _reached(int rev) async {
    if (_db.rev >= rev) return;

    final reached = Completer<void>();
    void fail() {
      if (!reached.isCompleted) {
        reached.completeError(const ServerUnavailable());
      }
    }

    final saved = _db.select(_db.syncState)
      ..where((row) => row.rev.isBiggerOrEqualValue(rev));
    final timer = Timer(_syncTimeout, fail);
    final replica = saved.watch().listen((rows) {
      if (rows.isNotEmpty && !reached.isCompleted) reached.complete();
    }, onDone: fail);
    final connection = engine.status.listen((status) {
      if (!status.online) fail();
    });

    try {
      await reached.future;
    } finally {
      timer.cancel();
      await replica.cancel();
      await connection.cancel();
    }
  }
}

/// The last values of both.
Stream<R> _both<A, B, R>(
  Stream<A> first,
  Stream<B> second,
  R Function(A a, B b) join,
) => Stream.multi((out) {
  (A,)? a;
  (B,)? b;
  var open = 2;
  void add() {
    if ((a, b) case ((final a,), (final b,))) out.add(join(a, b));
  }

  void close() {
    if (--open == 0) out.close();
  }

  final ofFirst = first.listen(
    (value) {
      a = (value,);
      add();
    },
    onError: out.addError,
    onDone: close,
  );
  final ofSecond = second.listen(
    (value) {
      b = (value,);
      add();
    },
    onError: out.addError,
    onDone: close,
  );
  out.onCancel = () =>
      Future.wait([ofFirst.cancel(), ofSecond.cancel()]).then((_) {});
});

int _byName(Account a, Account b) {
  final byName = nameKey(a.name).compareTo(nameKey(b.name));

  return byName == 0 ? a.id.compareTo(b.id) : byName;
}

String _readSourceRef(Map<String, Object?> row) => switch (row['source_ref']) {
  final String ref => ref,
  _ => throw const FormatException('Not from a notification'),
};

SavedFeed _readFeed(CachedFeed cached, DeviceId? device, DateTime now) {
  final (feed: json, :unsent, sources: _, recorded: _, undecided: _) = cached;
  final hasUnsent = unsent.isNotEmpty;
  if (json == null) {
    return (view: null, isUnreadable: false, hasUnsent: hasUnsent);
  }

  try {
    final feed = FeedView.fromJson(json);
    final view = ProvisionalFeed.apply(
      feed,
      _pendingRecords(cached, device, {
        for (final BalanceView(:accountId, :available) in feed.current.balances)
          accountId: available.currency,
      }),
      heard: {
        if (device?.value case final deviceId?)
          for (final source in cached.sources)
            if (source['device_id'] == deviceId &&
                cached.unsent.any(
                  (command) => _endsSilence(command, source, now),
                ))
              (deviceId: deviceId, package: '${source['package']}'),
      },
    );

    return (view: view, isUnreadable: false, hasUnsent: hasUnsent);
  } on MoneyOutOfRange {
    return (view: null, isUnreadable: false, hasUnsent: hasUnsent);
  } on DomainError {
    return (view: null, isUnreadable: true, hasUnsent: hasUnsent);
  }
}

/// Whether the server would not call the app of the [source] silent with the
/// [command]: an old notification that is read again ends nothing.
bool _endsSilence(Command command, Map<String, Object?> source, DateTime now) =>
    switch ((command, source['silence_days'])) {
      (
        RecordNotification(:final package, :final postedAt),
        final int silenceDays,
      ) =>
        package == source['package'] &&
            now.difference(postedAt) <= Duration(days: silenceDays),
      _ => false,
    };

/// Without those that do not change a number of the feed, or are not in the
/// currency of their account.
List<PendingRecord> _pendingRecords(
  CachedFeed cached,
  DeviceId? device,
  Map<String, Currency> currencyOf,
) {
  final accountOf = {
    for (final source in cached.sources)
      if (source['device_id'] == device?.value)
        source['package']: source['account_id'],
  };
  final known = {for (final row in cached.recorded) row['source_ref']};
  final holds = _openHolds(cached, device);
  bool isInCurrency(PendingRecord record) => switch (record) {
    PendingTransaction(:final amount) || PendingBalance(:final amount) =>
      amount.currency == currencyOf[record.accountId],
  };

  return <PendingRecord>[
    for (final command in cached.unsent)
      ...switch (command) {
        RecordTransaction(:final accountId, :final amount, :final occurredAt) =>
          [
            PendingTransaction(
              accountId: accountId,
              amount: amount,
              occurredAt: occurredAt,
            ),
          ],
        RecordBalance(
          :final accountId,
          :final amount,
          :final kind,
          :final at,
        ) =>
          [
            PendingBalance(
              accountId: accountId,
              amount: amount,
              kind: kind,
              at: at,
              source: BalanceSource.manual,
            ),
          ],
        RecordNotification(:final package, :final sourceRef, :final parsed?)
            // Only its answer is missing.
            when !known.contains(sourceRef) =>
          switch (accountOf[package]) {
            final String accountId => _caught(
              command,
              parsed,
              accountId,
              holds,
              currencyOf[accountId],
            ),
            _ => const [],
          },
        _ => const [],
      },
  ].where(isInCurrency).toList();
}

/// The holds of the server that a posting of this [device] can still settle, as
/// its `DuplicateMatcher` sees it: not those that have one, also while the user
/// has not said yet that the two are one. The records of one purchase together:
/// two phones can have caught it.
List<List<Map<String, Object?>>> _openHolds(
  CachedFeed cached,
  DeviceId? device,
) {
  final recorded = cached.recorded.where((row) => row['deleted_at'] == null);
  final waitsFor = {
    for (final item in cached.undecided)
      item['transaction_id']: item['other_transaction_id'],
  };
  Object? purchaseOf(Map<String, Object?> row) {
    final id = row['merged_into'] ?? row['id'];

    return waitsFor[id] ?? id;
  }

  final settled = {
    for (final row in recorded)
      if (row['status'] == 'posted' &&
          row['source'] == 'notification' &&
          row['device_id'] == device?.value)
        purchaseOf(row),
  };

  final holds = <Object?, List<Map<String, Object?>>>{};
  for (final row in recorded) {
    final purchase = purchaseOf(row);
    if (row['status'] == 'hold' && !settled.contains(purchase)) {
      (holds[purchase] ??= []).add(row);
    }
  }

  return [...holds.values];
}

/// A posting takes its hold out of [holds].
List<PendingRecord> _caught(
  RecordNotification command,
  ParsedNotification parsed,
  String accountId,
  List<List<Map<String, Object?>>> holds,
  Currency? currency,
) {
  final RecordNotification(:notificationKey, :postedAt) = command;
  final ParsedNotification(:amount, :isHold, :balance, :balanceKind) = parsed;
  // The server would not recognize it.
  if (amount.minor == 0 ||
      [amount, ?balance].any((money) => money.currency != currency)) {
    return const [];
  }

  bool isSettled(Map<String, Object?> hold) =>
      hold['account_id'] == accountId &&
      hold['notification_key'] == notificationKey &&
      hold['amount'] == amount.minor &&
      DateTime.tryParse('${hold['occurred_at']}')?.isAfter(postedAt) == false;
  final hold = isHold
      ? null
      : holds.where((purchase) => purchase.any(isSettled)).firstOrNull;
  holds.remove(hold);

  return [
    PendingTransaction(
      accountId: accountId,
      amount: amount,
      occurredAt: postedAt,
      isHold: isHold,
      notificationKey: notificationKey,
      replacesKnownHold: hold != null,
    ),
    if (balance != null)
      PendingBalance(
        accountId: accountId,
        amount: balance,
        kind: balanceKind,
        at: postedAt,
        source: BalanceSource.notification,
      ),
  ];
}
