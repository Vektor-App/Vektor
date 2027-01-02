import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vektor_core/vektor_core.dart';

const annaDevice = '9b2d7c1a-6e5f-4a3b-8c9d-1e2f3a4b5c6d';

typedef _User = ({String password, bool isTemporary});

/// The answers of the server to one app, which has one user. The real one is in
/// the e2e tests.
class FakeServer {
  late final http.Client client = MockClient(_answer);

  final users = <String, _User>{};

  /// By login. The others have [annaDevice].
  final userIds = <String, String>{};

  /// Of the last sign-in.
  String? deviceId;

  /// The tokens of open sessions with their logins.
  final sessions = <String, String>{};

  /// Why a session that is not open has ended. `sessionTerminated` if unknown.
  final ended = <String, String>{};

  /// Every request as `method path`, in their order.
  final requests = <String>[];

  /// The ids of the commands that were applied, by login.
  final commands = <String, List<String>>{};
  final terminated = <String>[];

  /// False: no answer, and nothing is done.
  var isOnline = true;

  /// Of a version without the export and the deletion of the user.
  var isOld = false;

  /// The next answer to this request is lost, after everything is done.
  String? losesAnswerTo;

  /// Gets the id of each command, also of one that is sent again.
  void Function(String id)? onCommand;

  /// No sync is answered, everything else is.
  var losesSync = false;

  /// The answer to every command instead of handling it.
  (String code, Map<String, Object?> params)? busy;

  /// The answers to sync wait for it.
  Future<void>? syncHeld;

  /// Runs before each request is handled.
  Future<void> Function(String request)? before;

  /// Runs after each request is handled, before its answer is sent.
  Future<void> Function(String request)? beforeAnswer;

  /// The answer to sign-in, to a change of the password and to the deletion of
  /// the user instead of the usual.
  (int, String, Map<String, Object?>)? refusal;

  /// The rows of the first sync.
  var rows = <Map<String, Object?>>[];

  /// The next recorded transaction becomes a transfer with this one.
  String? joinWith;

  /// The refusal of every command.
  (String code, Map<String, Object?> params)? commandRefusal;

  /// The row of the user. Call [change] after a change from another device.
  Map<String, Object?> settings = {
    'language': null,
    'primary_currency': 'EUR',
    'time_zone': 'Europe/Berlin',
    'threshold_primary': 20000,
    'modules': <String>[],
    'setup_step': 'done',
  };

  /// The rows of accounts by id.
  final accounts = <String, Map<String, Object?>>{};

  /// The rows of the people outside the app by id.
  final counterparties = <String, Map<String, Object?>>{};
  final debtRecords = <String, Map<String, Object?>>{};

  /// The rows of the exchanges by id, see [addExchange].
  final exchanges = <String, Map<String, Object?>>{};

  /// The rows of the joint payers by id, see [addPair].
  final pairs = <String, Map<String, Object?>>{};

  /// The rows of the ledgers of the pairs by id, see [addShared], and of what was
  /// done with them.
  final sharedExpenses = <String, Map<String, Object?>>{};
  final settlements = <String, Map<String, Object?>>{};
  final sharedHistory = <Map<String, Object?>>[];

  /// Those that this user has made of an own transaction: they follow it.
  final _authored = <String>{};

  /// A server that is older than the app does not say it, see [_isAuthor].
  var saysAuthor = true;

  /// Every statement that has come, also only to be looked at.
  final statements = <ImportRequest>[];

  /// The days of the imports, by the hash of the file.
  final imports = <String, DateTime>{};

  /// The rows of the imports.
  final importRows = <Map<String, Object?>>[];

  /// What an import does with the line of a number. Any other one is new.
  final lineStatuses = <int, ({ImportLineStatus status, bool isForReview})>{};

  /// By the id of the account, in minor units.
  final balances = <String, int>{};

  /// When the goals in the archive were archived, by id.
  final archivedGoals = <String, String>{};

  /// The rows of the versions of the plan, in the order in which they were made.
  final planVersions = <Map<String, Object?>>[];

  /// The rows of the transactions by id, and of what was corrected in them.
  final transactions = <String, Map<String, Object?>>{};
  final transactionHistory = <Map<String, Object?>>[];

  /// The rows of the periods, and of what went to the reserve and out of it.
  final periods = <Map<String, Object?>>[];
  final reserveEntries = <Map<String, Object?>>[];

  /// The rows of the confirmed payouts, and of what became of the payments.
  final payouts = <Map<String, Object?>>[];
  final itemMarks = <Map<String, Object?>>[];

  /// The rows of what was changed for one period only, see [setDeviation].
  final deviations = <Map<String, Object?>>[];

  /// The rows of the transfers by id, and of what else has changed the savings.
  final transfers = <String, Map<String, Object?>>{};
  final savingsEvents = <Map<String, Object?>>[];

  /// The rows of the transfer rules by id.
  final transferRules = <String, Map<String, Object?>>{};

  /// The rows of the what-if scenarios by id.
  final scenarios = <String, Map<String, Object?>>{};

  /// The rows of the templates by id, and of the apps that are read.
  final templates = <String, Map<String, Object?>>{};
  final notificationSources = <Map<String, Object?>>[];

  /// The rows of the "review" queue by id, see [addToReview].
  final reviewItems = <String, Map<String, Object?>>{};

  /// What `markPayment` has set, by the payment as `item date`.
  final paymentMarks = <String, ({PaymentMark mark, String? transactionId})>{};

  /// The bodies of the commands that were applied, each once.
  final applied = <Map<String, Object?>>[];

  /// False: the server has no feed.
  var hasFeed = true;

  /// Changes the feed: by default only the [balances] are in it, entered today.
  FeedView Function(FeedView feed)? editFeed;

  /// Fields of the feed of a newer server, instead of the usual ones.
  var newerFeed = const <String, Object?>{};

  final _results = <String, Object?>{};
  final _deletedAccounts = <String>{};
  final _deletedRules = <String>{};
  final _deletedScenarios = <String>{};
  final _deletedDeviations = <String>{};
  final _deletedTransfers = <String>{};
  final _deletedTemplates = <String>{};
  final _deletedSources = <String>{};
  final _deletedPeople = <String>{};
  final _deletedDebts = <String>{};
  final _deletedExchanges = <String>{};
  final _deletedPairs = <String>{};
  var _rev = 1;

  /// The data has changed: the waiting sync gets it.
  void change() {
    _rev++;
    wake();
  }

  /// The module of the second currency (UC-21). Call [change] after it when the
  /// app is open.
  void turnOnSecond({String currency = 'CZK', int threshold = 500000}) {
    settings = {
      ...settings,
      'second_currency': currency,
      'threshold_second': threshold,
      'modules': [
        ...settings['modules']! as List,
        if (!_hasSecond) Module.secondCurrency.name,
      ],
    };
  }

  /// The currency stays, as the server keeps it.
  void turnOffSecond() {
    settings['modules'] = [
      for (final module in settings['modules']! as List)
        if (module != Module.secondCurrency.name) module,
    ];
    change();
  }

  void deleteAccount(String id) {
    accounts.remove(id);
    balances.remove(id);
    _deletedAccounts.add(id);
    change();
  }

  String addAccount(
    String name, {
    String type = 'everyday',
    int minor = 0,
    bool isSecond = false,
  }) {
    final id =
        '00000000-0000-4000-9000-${'${accounts.length + _deletedAccounts.length}'.padLeft(12, '0')}';
    accounts[id] = {
      'id': id,
      'name': name,
      'type': type,
      'currency_role': isSecond ? 'second' : 'primary',
      'status': 'active',
      'archived_at': null,
    };
    balances[id] = minor;

    return id;
  }

  /// Entered by hand, with [columns] instead of the usual ones.
  String addTransaction(
    String accountId,
    int minor, {
    String at = '2026-12-24T10:00:00.000Z',
    String on = '2026-12-24',
    Map<String, Object?> columns = const {},
  }) {
    final id =
        '00000000-0000-4000-b000-${'${transactions.length}'.padLeft(12, '0')}';
    transactions[id] = {
      'id': id,
      'account_id': accountId,
      'amount': minor,
      'occurred_at': at,
      'occurred_on': on,
      'source': 'manual',
      'status': 'posted',
      'kind': 'everyday',
      'assignment': null,
      'transfer_id': null,
      'merged_into': null,
      'remaining': null,
      'merchant': null,
      'deleted_at': null,
      ...columns,
    };

    return id;
  }

  /// Gives the id of the item.
  String addToReview(String transactionId, {String kind = 'large'}) {
    final id =
        '00000000-0000-4000-b002-${'${reviewItems.length}'.padLeft(12, '0')}';
    reviewItems[id] = {
      'id': id,
      'kind': kind,
      'reason': null,
      'status': 'waiting',
      'transaction_id': transactionId,
      'other_transaction_id': null,
      'package': null,
      'device_id': null,
      'device_name': null,
      'source_ref': null,
      'posted_at': null,
    };

    return id;
  }

  /// As if a notification of [package] was not recognized.
  String addUnrecognized(
    String sourceRef, {
    String package = 'com.bank',
    String status = 'waiting',
    String reason = 'notParsed',
    ({String id, String name})? device,
    String at = '2026-12-24T10:00:00.000Z',
  }) {
    final id = addToReview('', kind: 'unrecognized');
    reviewItems[id] = {
      ...reviewItems[id]!,
      'reason': reason,
      'status': status,
      'transaction_id': null,
      'package': package,
      'device_id': device?.id ?? deviceId,
      'device_name': device?.name ?? 'Phone',
      'source_ref': sourceRef,
      'posted_at': at,
    };

    return id;
  }

  /// [laterId] may be the same as [firstId]. The record of its [purpose] was made
  /// with it. Gives the id of the item.
  String addDuplicate(String laterId, String firstId, {Assignment? purpose}) {
    final id = addToReview(laterId, kind: 'duplicate');
    reviewItems[id]!
      ..['other_transaction_id'] = firstId
      ..['purpose'] = purpose == null ? null : {'assignment': purpose.toJson()};
    if (purpose?.sharedRecordId case final recordId?) _authored.add(recordId);

    return id;
  }

  /// Everything of a notification is done once.
  void _recordNotification(Map<String, Object?> payload) {
    final ref = payload['sourceRef']! as String;
    if (transactions.values.any((row) => row['source_ref'] == ref)) return;

    final item = reviewItems.values
        .where((row) => row['source_ref'] == ref)
        .firstOrNull;
    final parsed = payload['parsed'] as Map<String, Object?>?;
    final package = payload['package']! as String;

    if (parsed == null) {
      if (item == null) addUnrecognized(ref, package: package);

      return;
    }

    item?['status'] = 'resolved';
    addTransaction(
      notificationSources.firstWhere(
            (row) => row['package'] == package,
          )['account_id']!
          as String,
      (parsed['amount']! as Map)['minor']! as int,
      at: payload['postedAt']! as String,
      columns: {
        'source': 'notification',
        'source_ref': ref,
        'merchant': parsed['merchant'],
      },
    );
  }

  /// This device or another one has decided about the pair [itemId].
  void resolveDuplicate(String itemId, {required bool isOne}) {
    final item = reviewItems[itemId]!..['status'] = 'reviewed';
    if (isOne) {
      transactions[item['transaction_id']]!['merged_into'] =
          item['other_transaction_id'];
    }
  }

  /// This device or another one has decided what the transaction was.
  void review(
    String transactionId,
    Assignment? assignment, {
    String at = '2026-12-24T11:40:00.000Z',
  }) {
    if (transactions[transactionId]!['assignment']
        case {'type': 'debt', 'recordId': final String old}
        when assignment is! Debt || assignment.recordId != old) {
      deleteDebt(old);
    }
    if (transactions[transactionId]!['assignment']
        case {'type': 'exchange', 'exchangeId': final String old}
        when assignment is! Exchange || assignment.exchangeId != old) {
      _leaveExchange(old, transactionId);
    }
    final old = _sharedOf(transactionId);
    if (old != null && assignment?.sharedRecordId != old) {
      _follow(old, {'deleted': true});
    }
    // A deletion of the record has written it already.
    if (_sharedOf(transactionId) != assignment?.sharedRecordId) {
      correct(
        transactionId,
        'assignment',
        transactions[transactionId]!['assignment'],
        assignment?.toJson(),
        at: at,
      );
    }
    transactions[transactionId]!['assignment'] = assignment?.toJson();

    for (final row in reviewItems.values) {
      if (row['transaction_id'] == transactionId) {
        row['status'] = assignment == null ? 'waiting' : 'reviewed';
      }
    }
  }

  bool _isInReview(Object? transactionId) => reviewItems.values.any(
    (row) =>
        row['transaction_id'] == transactionId && row['status'] == 'waiting',
  );

  /// Another device or this one has corrected the transaction [id].
  void correct(
    String id,
    String field,
    Object? was,
    Object? became, {
    String at = '2026-12-24T11:30:00.000Z',
  }) => transactionHistory.add({
    'id':
        '00000000-0000-4000-b001-${'${transactionHistory.length}'.padLeft(12, '0')}',
    'transaction_id': id,
    'at': at,
    'field': field,
    'was': was,
    'became': became,
  });

  /// A closed period from [start] to the day before [end].
  String addClosedPeriod(
    String start,
    String end, {
    String kind = 'regular',
    String? payoutId,
    List<PayoutDeduction> allocation = const [],
  }) => _addPeriod(start, end, kind, payoutId, allocation);

  /// The current one, from [start] on.
  String addOpenPeriod(
    String start, {
    String kind = 'regular',
    String? payoutId,
    List<PayoutDeduction> allocation = const [],
  }) => _addPeriod(start, null, kind, payoutId, allocation);

  String _addPeriod(
    String start,
    String? end,
    String kind,
    String? payoutId,
    List<PayoutDeduction> allocation,
  ) {
    final id =
        '00000000-0000-4000-a002-${'${periods.length}'.padLeft(12, '0')}';
    periods.add({
      'id': id,
      'kind': kind,
      'status': end == null ? 'open' : 'closed',
      'start_date': start,
      'end_date': end,
      'closed_at': end == null ? null : '${end}T09:30:00.000Z',
      'payout_id': payoutId,
      'allocation': [for (final group in allocation) group.toJson()],
    });

    return id;
  }

  /// Gives the id. In minor units.
  String addPayout(
    String expected,
    int minor, {
    String? actual,
    String? transactionId,
    Corridor? forecast,
    String? commandId,
  }) {
    final id =
        '00000000-0000-4000-a005-${'${payouts.length}'.padLeft(12, '0')}';
    payouts.add({
      'id': id,
      'expected_date': expected,
      'actual_date': actual ?? expected,
      'amount': minor,
      'transaction_id': transactionId,
      'expected_at_confirm': forecast?.toJson(),
      'forecast_at_prev_open': forecast?.toJson(),
      'no_payout': minor == 0,
      'command_id': commandId,
      'history': null,
    });
    if (transactionId != null) review(transactionId, Payout(id));

    return id;
  }

  void addMark(
    ItemRef item,
    String mark, {
    String? periodId,
    String? carriedTo,
  }) => itemMarks.add({
    'id': '00000000-0000-4000-a006-${'${itemMarks.length}'.padLeft(12, '0')}',
    'item_id': item.itemId,
    'occurrence': '${item.occurrence}',
    'period_id': periodId,
    'mark': mark,
    'transaction_id': null,
    'carried_to': carriedTo,
    'marked_at': '2026-12-24T09:30:00.000Z',
  });

  /// One change of an item takes the place of the last one, extra contributions
  /// add up. [isCut]: one of "no payout".
  void setDeviation(
    String periodId,
    ItemRef item,
    DeviationChange change, {
    String? reason,
    bool isCut = false,
  }) {
    deviations.removeWhere((row) {
      final old = DeviationChange.fromJson(row['change']);
      final isReplaced =
          change is! ExtraContribution &&
          row['period_id'] == periodId &&
          row['item_id'] == item.itemId &&
          row['occurrence'] == item.occurrence?.toString() &&
          (change is MoveDate
              ? old is MoveDate || old is Skip
              : old is! MoveDate);
      if (isReplaced) _deletedDeviations.add(row['id']! as String);

      return isReplaced;
    });
    deviations.add({
      'id':
          '00000000-0000-4000-a007-${'${deviations.length + _deletedDeviations.length}'.padLeft(12, '0')}',
      'period_id': periodId,
      'item_id': item.itemId,
      'occurrence': item.occurrence?.toString(),
      'change': change.toJson(),
      'reason': reason,
      'after_transactions': null,
      'cut_from': isCut ? const <Object?>[] : null,
    });
  }

  /// What [ConfirmPayout] does, also from another device. The feed of the new
  /// period is up to [editFeed].
  void confirmPayout(Map<String, Object?> payload, {String? commandId}) {
    final expected = payload['expectedDate']! as String;
    if (payouts.any((row) => row['expected_date'] == expected)) return;

    final actual = payload['actualDate']! as String;
    final payoutId = addPayout(
      expected,
      (payload['amount']! as Map)['minor'] as int,
      actual: actual,
      transactionId: payload['transactionId'] as String?,
      commandId: commandId,
    );
    final open = periods.where((row) => row['end_date'] == null).firstOrNull;
    open
      ?..['end_date'] = actual
      ..['status'] = 'closed'
      ..['closed_at'] = '2026-12-24T12:00:00.000Z';
    final opened = addOpenPeriod(
      actual,
      payoutId: payoutId,
      allocation: [
        for (final entry in payload['deviations'] as List<Object?>? ?? const [])
          if (entry case {'item': final item, 'change': final change})
            if (DeviationChange.fromJson(change) case SetAmount(:final amount))
              PayoutDeduction(
                kind: PayoutDeductionKind.contributions,
                amount: Money(0 - amount.minor, amount.currency),
                items: [
                  if (ItemRef.fromJson(item) case ItemRef(
                    :final itemId,
                    :final occurrence,
                  ))
                    CanSpendItem(
                      id: itemId,
                      amount: Money(0 - amount.minor, amount.currency),
                      occurrence: occurrence,
                    ),
                ],
              ),
      ],
    );

    for (final entry in payload['closingMarks']! as List<Object?>) {
      final ClosingMark(:item, :mark) = ClosingMark.fromJson(entry);
      if (item.occurrence == null) continue;

      addMark(
        item,
        mark.name,
        periodId: open?['id'] as String?,
        carriedTo: mark == ClosingMarkKind.carried ? opened : null,
      );
    }
  }

  void _correctPayout(Object? id, int minor, Object? reason) {
    final row = payouts.firstWhere((row) => row['id'] == id);
    Map<String, Object?> money(Object? minor) => {
      'minor': minor,
      'currency': settings['primary_currency'],
    };

    if (row['amount'] == minor) return;

    row
      ..['history'] = [
        ...?row['history'] as List<Object?>?,
        {
          'at': '2026-12-24T12:00:00.000Z',
          'was': money(row['amount']),
          'became': money(minor),
          'reason': ?reason,
        },
      ]
      ..['amount'] = minor;
  }

  /// In minor units, on top of the entries before it.
  void addReserveEntry(
    String kind,
    int amount, {
    required String at,
    String? periodId,
  }) {
    final was = reserveEntries.lastOrNull?['became'] as int? ?? 0;
    reserveEntries.add({
      'id':
          '00000000-0000-4000-a003-${'${reserveEntries.length}'.padLeft(12, '0')}',
      'kind': kind,
      'amount': amount,
      'period_id': periodId,
      'was': was,
      'became': was + amount,
      'at': at,
    });
  }

  /// "[minor] to [toId], from [fromId] or any account, goes to [target]". Gives
  /// the id.
  String addRule(
    String toId,
    int minor,
    SavingsTarget target, {
    String? fromId,
    String? id,
  }) {
    final rule =
        id ??
        '00000000-0000-4000-b004-${'${transferRules.length}'.padLeft(12, '0')}';
    transferRules[rule] = {
      'id': rule,
      'to_account': toId,
      'from_account': fromId,
      'amount': minor,
      'target': target.toJson(),
    };

    return rule;
  }

  /// Another one, or another content of the one with this [id]. Gives the id.
  String addScenario(
    String name,
    List<ScenarioChange> changes, {
    bool isOn = false,
    String? id,
  }) {
    final scenario =
        id ??
        '00000000-0000-4000-b006-${'${scenarios.length}'.padLeft(12, '0')}';
    scenarios[scenario] = {
      'id': scenario,
      'name': name,
      'enabled': scenarios[scenario]?['enabled'] ?? isOn,
      'changes': [for (final change in changes) change.toJson()],
    };

    return scenario;
  }

  void deleteScenario(String id) {
    scenarios.remove(id);
    _deletedScenarios.add(id);
    change();
  }

  /// Another one, or another content of the one with this [id].
  String addTemplate(Map<String, Object?> body, {String? id}) {
    final template =
        id ??
        '00000000-0000-4000-b005-${'${templates.length + _deletedTemplates.length}'.padLeft(12, '0')}';
    templates[template] = {
      'id': template,
      'kind': body['kind'],
      'body': body,
      'version': 1,
    };

    return template;
  }

  void deleteTemplate(String id) {
    templates.remove(id);
    _deletedTemplates.add(id);

    for (final row in notificationSources) {
      if (row['template_id'] == id) row['template_id'] = null;
    }
    change();
  }

  /// The app [package] is not read any more on the device.
  void removeSource(String package, String deviceId) {
    final row = notificationSources.firstWhere(
      (row) => row['package'] == package && row['device_id'] == deviceId,
    );
    notificationSources.remove(row);
    _deletedSources.add(row['id']! as String);
    change();
  }

  /// The app [package] is read on a device of the user.
  void addSource(
    String package, {
    required String deviceId,
    String? appLabel,
    String? templateId,
    String? accountId,
    int silenceDays = 3,
    bool warningHidden = false,
    String? lastNotificationAt,
  }) {
    notificationSources
      ..removeWhere(
        (row) => row['package'] == package && row['device_id'] == deviceId,
      )
      ..add({
        'id':
            '00000000-0000-4000-b006-${'$package$deviceId'.hashCode.toRadixString(16).padLeft(12, '0')}',
        'device_id': deviceId,
        'device_name': 'Phone',
        'package': package,
        'app_label': appLabel ?? package,
        'template_id': templateId,
        'account_id': accountId,
        'chosen_at': '2026-12-24T12:00:00.000Z',
        'last_notification_at': lastNotificationAt,
        'silence_days': silenceDays,
        'warning_hidden': warningHidden,
      });
  }

  /// A rule has set the amount of the transaction [id] aside, which is the only
  /// side that is seen. Gives the id of the transfer.
  String setAsideByRule(String id, SavingsTarget target) {
    final row = transactions[id]!;
    final minor = row['amount']! as int;
    final transfer = addTransfer(
      id,
      ToSavings([Split(target, Money(minor.abs(), currencies['EUR']!))]),
    );
    transfers[transfer] = {
      ...transfers[transfer]!,
      if (minor > 0) ...{'debit_tx': null, 'credit_tx': id},
      'by_rule': true,
    };

    return transfer;
  }

  /// Only the side that is seen, of the transaction [debitId]. Gives the id.
  String addTransfer(
    String debitId,
    Assignment assignment, {
    String? otherAccountId,
  }) {
    final id =
        '00000000-0000-4000-b003-${'${transfers.length}'.padLeft(12, '0')}';
    transfers[id] = {
      'id': id,
      'debit_tx': debitId,
      'credit_tx': null,
      'other_account': otherAccountId,
      'assignment': assignment.toJson(),
      'by_rule': false,
    };
    transactions[debitId]!['transfer_id'] = id;

    return id;
  }

  /// As [addTransfer], also of the side that came in.
  void _addSide(String id, Assignment assignment, String? otherAccountId) {
    final transfer = addTransfer(
      id,
      assignment,
      otherAccountId: otherAccountId,
    );

    if (transactions[id]!['amount']! as int > 0) {
      transfers[transfer] = {
        ...transfers[transfer]!,
        'debit_tx': null,
        'credit_tx': id,
      };
    }
  }

  void _removeTransferOf(String id) {
    final transfer = transactions[id]!['transfer_id'] as String?;
    if (transfer == null) return;

    transfers.remove(transfer);
    _deletedTransfers.add(transfer);
    transactions[id]!['transfer_id'] = null;
  }

  /// What was in the savings at the start, in minor units.
  void addOpening(
    SavingsTarget target,
    int minor, {
    String at = '2026-12-02T09:00:00.000Z',
  }) => savingsEvents.add({
    'id':
        '00000000-0000-4000-a004-${'${savingsEvents.length}'.padLeft(12, '0')}',
    'target': target.toJson(),
    'kind': 'opening',
    'amount': minor,
    'reason': null,
    'was': 0,
    'became': minor,
    'recovery_date': null,
    'transaction_id': null,
    'at': at,
  });

  /// What is in the [target], in minor units.
  int savedIn(SavingsTarget target) => [
    for (final event in savingsEvents)
      if (SavingsTarget.fromJson(event['target']) == target)
        event['amount']! as int,
    for (final transfer in transfers.values)
      if (transfer['assignment'] case final json? when !_isDeleted(transfer))
        if (Assignment.fromJson(json) case ToSavings(:final splits))
          for (final split in splits)
            if (split.target == target) split.amount.minor,
  ].fold(0, (sum, amount) => sum + amount);

  /// Its row stays with the deleted sides.
  bool _isDeleted(Map<String, Object?> transfer) => [
    transactions[transfer['debit_tx']],
    transactions[transfer['credit_tx']],
  ].nonNulls.every((side) => side['deleted_at'] != null);

  /// The feed does not have them, but the plan versions are still there.
  final closedGoals = <String>{};

  /// When the cushion is full again after a withdrawal.
  String? recoveryDate = '2027-06-15';

  /// The transaction [id] takes its amount out of a goal or of the cushion, as far
  /// as there is something.
  void take(String id, Assignment assignment) {
    final (target, reason) = switch (assignment) {
      FromGoal(:final goalId) => (SavingsTarget.goal(goalId), null),
      FromCushion(:final reason) => (SavingsTarget.cushion, reason),
      _ => throw ArgumentError.value(assignment),
    };
    final row = transactions[id]!;
    final amount = (row['amount']! as int).abs();
    final was = savedIn(target);
    final taken = amount < was ? amount : was;

    _addSavingsEvent({
      'target': target.toJson(),
      'kind': reason == null ? 'spent' : 'withdrawal',
      'amount': -taken,
      'reason': reason,
      'was': was,
      'became': was - taken,
      'recovery_date': reason == null ? null : recoveryDate,
      'transaction_id': id,
      'at': row['occurred_at'],
    });
  }

  /// Gives back what the transaction [id] has taken, if it has.
  void giveBack(Object? id) {
    final own = savingsEvents.where((event) => event['transaction_id'] == id);
    final last = own.lastOrNull;
    if (last == null || last['kind'] == 'cancel') return;

    final amount = -(last['amount']! as int);
    final was = savedIn(SavingsTarget.fromJson(last['target']));
    _addSavingsEvent({
      ...last,
      'kind': 'cancel',
      'amount': amount,
      'reason': null,
      'was': was,
      'became': was + amount,
      'recovery_date': null,
      'at': '2026-12-24T12:00:00.000Z',
    });
  }

  void _addSavingsEvent(Map<String, Object?> row) => savingsEvents.add({
    ...row,
    'id':
        '00000000-0000-4000-a004-${'${savingsEvents.length}'.padLeft(12, '0')}',
  });

  /// Gives the id of the item, [itemId] for another version of it. Without
  /// [data] it is deleted.
  String addPlanVersion(
    PlanItemData? data, {
    String from = '2026-12-01',
    String? itemId,
    String? kind,
    String? reason,
    PlanItemData? was,
    GoalDates? goalDates,
    String at = '2026-12-24T09:00:00.000Z',
  }) {
    String id(String group) =>
        '00000000-0000-4000-$group-${'${planVersions.length}'.padLeft(12, '0')}';
    final item = itemId ?? id('a000');
    planVersions.add({
      'id': id('a001'),
      'item_id': item,
      'seq': planVersions.where((row) => row['item_id'] == item).length + 1,
      'kind':
          kind ??
          (itemId == null
              ? 'added'
              : data == null
              ? 'deleted'
              : 'changed'),
      'effective_from': from,
      'reason': reason,
      'data': data?.toJson(),
      'was': was?.toJson(),
      'goal_dates': goalDates?.toJson(),
      'created_at': at,
    });

    return item;
  }

  Completer<void> _change = Completer();

  /// Ends the wait of the sync requests.
  void wake() {
    _change.complete();
    _change = Completer();
  }

  void end(String login, String reason) {
    for (final token in [...sessions.keys]) {
      if (sessions[token] == login) {
        sessions.remove(token);
        ended[token] = reason;
      }
    }

    wake();
  }

  Future<http.Response> _answer(http.Request request) async {
    final name = '${request.method} ${request.url.path}';
    requests.add(name);
    await before?.call(name);
    if (name == 'POST /v1/commands') {
      onCommand?.call((jsonDecode(request.body) as Map)['id'] as String);
    }
    if (!isOnline) throw http.ClientException('Connection refused');

    final response = await _handle(name, request);
    await beforeAnswer?.call(name);
    if (losesAnswerTo == name) {
      losesAnswerTo = null;
      throw http.ClientException('Connection reset');
    }

    return response;
  }

  Future<http.Response> _handle(String name, http.Request request) async {
    final body = request.body.isEmpty
        ? const <String, Object?>{}
        : jsonDecode(request.body) as Map<String, Object?>;
    final isPassword =
        name.endsWith('/login') ||
        name.endsWith('/password') ||
        name == 'DELETE /v1/me';
    if (refusal case (final status, final code, final params) when isPassword) {
      return _error(status, code, params);
    }

    if (name == 'POST /v1/auth/login') return _login(body);

    final token = request.headers['authorization']?.split(' ').last;
    http.Response? refuse() => sessions.containsKey(token)
        ? null
        : _error(401, ended[token] ?? 'sessionTerminated');
    if (refuse() case final refusal?) return refusal;

    final login = sessions[token]!;
    final user = users[login]!;

    switch (name) {
      case 'POST /v1/auth/logout':
        sessions.remove(token);

        return http.Response('', 204);
      case 'POST /v1/auth/password':
        if (body['current'] != user.password) {
          return _error(422, 'wrongPassword');
        }
        users[login] = (password: body['next']! as String, isTemporary: false);

        return http.Response('', 204);
    }

    if (user.isTemporary) return _error(403, 'passwordChangeRequired');

    if (isOld && (name == 'DELETE /v1/me' || name == 'GET /v1/export')) {
      return http.Response('', 404);
    }

    if (name == 'DELETE /v1/me') {
      if (body['password'] != user.password) {
        return _error(422, 'wrongPassword');
      }
      users.remove(login);
      sessions.removeWhere((_, owner) => owner == login);

      return http.Response('', 204);
    }

    if (name == 'GET /v1/export') {
      return busy == null
          ? _json({
              'formatVersion': 1,
              'accounts': [...accounts.values],
            })
          : _error(429, busy!.$1, busy!.$2);
    }

    if (name == 'POST /v1/import/preview') {
      if (busy case (final code, final params)?) {
        return _error(429, code, params);
      }

      return _readStatement(body) ??
          _json(_previewOf(statements.last).toJson());
    }

    if (name == 'POST /v1/commands') {
      if (busy case (final code, final params)?) {
        return _error(429, code, params);
      }

      final id = body['id']! as String;
      if (_results.containsKey(id)) {
        return _json({'rev': _rev, 'result': _results[id]});
      }

      if (commandRefusal case (final code, final params)?) {
        return _error(422, code, params);
      }

      final payload = body['payload']! as Map<String, Object?>;
      if (body['type'] == 'importStatement') {
        if (_readStatement(payload) case final refusal?) return refusal;
        if (imports.containsKey(statements.last.fileHash)) {
          return _error(422, 'fileAlreadyImported', {'date': '2026-12-24'});
        }
      }

      if (_refusedField(payload) case final field?) {
        return _error(422, 'invalidPayload', {'field': 'payload.$field'});
      }

      final goesAlone =
          body['type'] == 'deleteTransaction' ||
          body['type'] == 'resolveHold' && payload['decision'] == 'cancelled';
      if (goesAlone && _isHeldBySavings(payload['transactionId']! as String)) {
        return _error(422, 'invalidPayload', {
          'field': 'payload.transactionId',
        });
      }

      if (body['type'] == 'answerInvitation' &&
          payload['currency'] != pairs[payload['pairId']]!['currency']) {
        return _error(422, 'invitationRejected', {'reason': 'changed'});
      }

      if (_reviewed(body['type']! as String, payload)) {
        return _error(422, 'alreadyReviewed');
      }

      if (body['type'] == 'recordExchange') {
        final decided = [
          for (final side in ['from', 'to'])
            if ((payload[side]! as Map)['transactionId'] case final String id
                when _assignmentOf(transactions[id]!) is Map &&
                    (payload['expectStatus'] != null ||
                        (_assignmentOf(transactions[id]!)! as Map)['type'] ==
                            'exchange'))
              id,
        ];

        if (decided.isNotEmpty) {
          return _error(422, 'alreadyReviewed', {'list': decided});
        }
      }

      // After "no payout" on another device.
      if (body['type'] == 'confirmPayout' &&
          payload['noPayout'] != true &&
          payouts.any(
            (row) =>
                row['expected_date'] == payload['expectedDate'] &&
                row['amount'] == 0,
          )) {
        return _error(422, 'alreadyReviewed', {
          'field': 'payload.expectedDate',
        });
      }

      _results[id] = _apply(id, body['type']! as String, payload);
      applied.add(body);
      (commands[login] ??= []).add(id);

      return _json({'rev': _rev, 'result': _results[id]});
    }

    final query = request.url.queryParameters;
    if (int.parse(query['since']!) >= _rev && query['wait'] != '0') {
      await _change.future;
    }
    await syncHeld;
    if (losesSync) throw http.ClientException('Connection reset');

    return refuse() ?? _json(_batch(login, int.parse(query['since']!)));
  }

  /// Everything, also what has not changed.
  Map<String, Object?> _batch(String login, int since) => {
    'rev': _rev,
    'changes': [
      if (since < _rev) ...[
        _upsert('users', userIds[login] ?? annaDevice, {
          'login': login,
          ...settings,
        }),
        for (final row in rows) _upsert('sessions', row['id']! as String, row),
        for (final MapEntry(key: id, value: row) in accounts.entries)
          _upsert('accounts', id, row),
        for (final id in {for (final row in planVersions) row['item_id']})
          _upsert('plan_items', id! as String, {
            'id': id,
            'status': archivedGoals.containsKey(id) ? 'archived' : 'active',
            'archived_at': archivedGoals[id],
          }),
        for (final row in planVersions)
          _upsert('plan_versions', row['id']! as String, row),
        for (final row in periods)
          _upsert('periods', row['id']! as String, row),
        for (final row in payouts)
          _upsert('payouts', row['id']! as String, row),
        for (final row in itemMarks)
          _upsert('item_marks', row['id']! as String, row),
        for (final row in deviations)
          _upsert('deviations', row['id']! as String, row),
        for (final row in reserveEntries)
          _upsert('reserve_entries', row['id']! as String, row),
        for (final MapEntry(key: id, value: row) in transactions.entries)
          _upsert('transactions', id, {
            ...row,
            if (saysAuthor) 'is_record_author': _isAuthor(id),
          }),
        for (final row in transactionHistory)
          _upsert('transaction_history', row['id']! as String, row),
        for (final MapEntry(key: id, value: row) in transfers.entries)
          _upsert('transfers', id, row),
        for (final row in savingsEvents)
          _upsert('savings_events', row['id']! as String, row),
        for (final MapEntry(key: id, value: row) in reviewItems.entries)
          _upsert('review_items', id, row),
        for (final MapEntry(key: id, value: row) in transferRules.entries)
          _upsert('transfer_rules', id, row),
        for (final MapEntry(key: id, value: row) in scenarios.entries)
          _upsert('scenarios', id, row),
        for (final MapEntry(key: id, value: row) in templates.entries)
          _upsert('templates', id, row),
        for (final row in notificationSources)
          _upsert('notification_sources', row['id']! as String, row),
        for (final row in importRows)
          _upsert('imports', row['id']! as String, row),
        for (final MapEntry(key: id, value: row) in counterparties.entries)
          _upsert('counterparties', id, row),
        for (final MapEntry(key: id, value: row) in debtRecords.entries)
          _upsert('debt_records', id, row),
        for (final MapEntry(key: id, value: row) in exchanges.entries)
          _upsert('exchanges', id, row),
        for (final MapEntry(key: id, value: row) in pairs.entries)
          _upsert('pairs', id, row),
        for (final MapEntry(key: id, value: row) in sharedExpenses.entries)
          _upsert('shared_expenses', id, row),
        for (final MapEntry(key: id, value: row) in settlements.entries)
          _upsert('settlements', id, row),
        for (final row in sharedHistory)
          _upsert('shared_history', row['id']! as String, row),
        for (final (entity, ids) in [
          ('accounts', _deletedAccounts),
          ('transfers', _deletedTransfers),
          ('transfer_rules', _deletedRules),
          ('scenarios', _deletedScenarios),
          ('templates', _deletedTemplates),
          ('notification_sources', _deletedSources),
          ('deviations', _deletedDeviations),
          ('counterparties', _deletedPeople),
          ('debt_records', _deletedDebts),
          ('exchanges', _deletedExchanges),
          ('pairs', _deletedPairs),
        ])
          for (final id in ids) {'entity': entity, 'id': id, 'op': 'delete'},
      ],
    ],
    'hasMore': false,
    if (_feed()?.toJson() case final feed?) 'feed': {...feed, ...newerFeed},
  };

  FeedView? _feed() {
    final currency = currencies[settings['primary_currency']];
    if (!hasFeed || currency == null || settings['time_zone'] == null) {
      return null;
    }

    final feed = FeedView(
      rev: _rev,
      computedFor: LocalDate(2026, 12, 24),
      current: CurrentPeriodView(
        balances: _balancesOf(isArchived: false),
        archivedBalances: _balancesOf(isArchived: true),
      ),
      canSpend: canSpendOf([
        CanSpendTerm(
          kind: CanSpendTermKind.balances,
          amount: Money(0, currency),
          items: [
            for (final MapEntry(key: id, value: minor) in balances.entries)
              if (accounts[id]?['type'] == 'everyday' &&
                  !_isSecond(id) &&
                  !_isArchived(id))
                CanSpendItem(id: id, amount: Money(minor, currency)),
          ],
        ),
      ]),
      debts: (settings['modules']! as List).contains(Module.debts.name)
          ? _debts(currency)
          : const [],
      shared:
          (settings['modules']! as List).contains(Module.sharedExpenses.name)
          ? _shared()
          : const [],
    );

    return editFeed?.call(feed) ?? feed;
  }

  bool _isArchived(String id) => accounts[id]?['status'] == 'archived';

  bool _isSecond(Object? accountId) =>
      accounts[accountId]?['currency_role'] == 'second';

  bool get _hasSecond =>
      (settings['modules']! as List).contains(Module.secondCurrency.name);

  /// Of the money on the account.
  Currency _currencyOf(Object? accountId) =>
      currencies[settings[_isSecond(accountId)
          ? 'second_currency'
          : 'primary_currency']]!;

  /// Those of the second currency only while its module is on.
  List<BalanceView> _balancesOf({required bool isArchived}) => [
    for (final MapEntry(key: id, value: minor) in balances.entries)
      if (_isArchived(id) == isArchived && (!_isSecond(id) || _hasSecond))
        BalanceView(
          accountId: id,
          available: Money(minor, _currencyOf(id)),
          source: BalanceSource.manual,
          asOf: DateTime.utc(2026, 12, 24, 9),
          holds: Money(0, _currencyOf(id)),
          besides: switch (besides[id]) {
            null => null,
            final minor => Money(minor, _currencyOf(id)),
          },
          firstAt: firstAt[id],
        ),
  ];

  /// What closes a debt takes from the part that is due first.
  List<DebtView> _debts(Currency currency) => [
    for (final id in counterparties.keys)
      if (debtRecords.values.where((row) => row['counterparty_id'] == id)
          case final rows when rows.isNotEmpty)
        () {
          final signed = [
            for (final row in rows)
              (
                row: row,
                minor: DebtKind.values.byName(row['kind']! as String).isGiven
                    ? row['amount']! as int
                    : -(row['amount']! as int),
              ),
          ];
          final balance = signed.fold(0, (sum, one) => sum + one.minor);
          var left = balance.abs();
          final parts = <DebtPart>[];

          for (final (:row, :minor)
              in signed.where((one) => one.minor.sign == balance.sign).toList()
                ..sort(
                  (a, b) => (b.row['expected_date'] as String? ?? '9')
                      .compareTo(a.row['expected_date'] as String? ?? '9'),
                )) {
            final size = minor.abs() < left ? minor.abs() : left;
            left -= size;
            if (size == 0) continue;

            parts.insert(
              0,
              DebtPart(
                recordId: row['id']! as String,
                amount: Money(size * balance.sign, currency),
                expectedDate: switch (row['expected_date']) {
                  final String date => LocalDate.parse(date),
                  _ => null,
                },
              ),
            );
          }

          return DebtView(
            counterpartyId: id,
            balance: Money(balance, currency),
            parts: parts,
          );
        }(),
  ];

  /// Gives the id.
  String addPerson(String name, {bool isArchived = false}) {
    final id =
        '00000000-0000-4000-a0c1-${'${counterparties.length}'.padLeft(12, '0')}';
    counterparties[id] = {
      'id': id,
      'name': name,
      'status': isArchived ? 'archived' : 'active',
      'archived_at': isArchived ? '2026-12-24T09:00:00.000Z' : null,
    };

    return id;
  }

  /// Gives the id. The other one is [partner], null after the deletion of that
  /// account.
  String addPair(
    String? partner,
    PairStatus status, {
    bool isInviter = true,
    String invitedAt = '2026-12-20T09:00:00.000Z',
    // Null: the primary one of this user.
    String? currency,
  }) {
    final id = '00000000-0000-4000-a0f1-${'${pairs.length}'.padLeft(12, '0')}';
    pairs[id] = {
      'id': id,
      'partner': partner,
      'status': status.name,
      'is_inviter': isInviter,
      'invited_at': invitedAt,
      'currency': currency ?? settings['primary_currency'],
      'default_shares': {'type': 'equal'},
    };

    return id;
  }

  /// The other user has deleted the account.
  void deletePair(String id) {
    pairs.remove(id);
    _deletedPairs.add(id);
    change();
  }

  /// This device or another one has done it, or the other user.
  void setPairStatus(String id, PairStatus status) {
    pairs[id] = {...pairs[id]!, 'status': status.name};
    change();
  }

  /// Of the pairs with records. Those in the second currency only while its module
  /// is on.
  List<SharedView> _shared() => [
    for (final MapEntry(key: id, value: pair) in pairs.entries)
      if ((_hasSecond || pair['currency'] != settings['second_currency'])
              ? currencies[pair['currency']]
              : null
          case final currency?)
        if ([
              ...sharedExpenses.values,
              ...settlements.values,
            ].where((row) => row['pair_id'] == id)
            case final rows when rows.isNotEmpty)
          SharedView(
            pairId: id,
            balance: rows
                .where((row) => row['deleted'] == false)
                .map((row) => _claimOf(row, currency))
                .fold(Money(0, currency), (sum, claim) => sum + claim),
          ),
  ];

  static Money _claimOf(Map<String, Object?> row, Currency currency) {
    final amount = Money(row['amount']! as int, currency);
    final payer = Payer.values.byName(row['payer']! as String);
    final claim = switch (row['shares']) {
      null => amount,
      final shares => Shares.split(
        amount,
        ShareSpec.fromJson(shares),
        payer,
      ).other,
    };

    return payer == Payer.me ? claim : Money(0 - claim.minor, currency);
  }

  /// Gives the id. In minor units. A settlement has no [shares].
  String addShared(
    String pairId,
    int minor, {
    Payer payer = Payer.me,
    ShareSpec? shares = const EqualShares(),
    String date = '2026-12-10',
    String? whatFor,
    String? transactionId,
    // Who has recorded it. Null: the payer.
    bool? isOwn,
    String? at,
    bool isOtherCurrency = false,
  }) {
    final rows = shares == null ? settlements : sharedExpenses;
    final id =
        '00000000-0000-4000-a0${shares == null ? 'd2' : 'd1'}-${'${rows.length}'.padLeft(12, '0')}';
    rows[id] = {
      'id': id,
      'pair_id': pairId,
      'amount': minor,
      'date': date,
      'payer': payer.name,
      if (shares != null) ...{'shares': shares.toJson(), 'what_for': whatFor},
      'deleted': false,
      'is_other_currency': isOtherCurrency,
    };
    _addSharedHistory(
      id,
      isOwn: isOwn ?? payer == Payer.me,
      at: at ?? '${date}T18:00:00.000Z',
      was: null,
      became: {
        'amount': _ofPair(pairId, minor),
        'date': date,
        'payer': payer.name,
        'shares': ?shares?.toJson(),
        'whatFor': ?whatFor,
      },
    );
    if (transactionId != null) {
      if (isOwn ?? payer == Payer.me) _authored.add(id);

      review(
        transactionId,
        shares == null ? Settlement(id) : Shared(id),
        at: at ?? '${date}T18:00:00.000Z',
      );
    }

    return id;
  }

  /// This device has changed the record [id], or the partner did. The keys are
  /// those of the history.
  void changeShared(
    String id,
    Map<String, Object?> became, {
    bool isOwn = true,
    String at = '2026-12-24T11:30:00.000Z',
  }) {
    final row = _sharedRow(id);
    String columnOf(String key) => key == 'whatFor' ? 'what_for' : key;
    Object? stored(String key, Object? value) =>
        key == 'amount' ? (value! as Map)['minor'] : value;
    Object? shown(String key, Object? value) => key == 'amount'
        ? _ofPair(row['pair_id']! as String, value! as int)
        : value;

    _addSharedHistory(
      id,
      isOwn: isOwn,
      at: at,
      was: {for (final key in became.keys) key: shown(key, row[columnOf(key)])},
      became: became,
    );
    for (final MapEntry(:key, :value) in became.entries) {
      row[columnOf(key)] = stored(key, value);
    }

    // The money of a transaction is not that of the record any more.
    if (became.containsKey('payer') || became['deleted'] == true) {
      _authored.remove(id);
      for (final transactionId in [...transactions.keys]) {
        if (_sharedOf(transactionId) == id) {
          correct(
            transactionId,
            'assignment',
            transactions[transactionId]!['assignment'],
            null,
            at: at,
          );
          transactions[transactionId]!['assignment'] = null;
          for (final item in reviewItems.values) {
            if (item['transaction_id'] == transactionId) {
              item['status'] = 'waiting';
            }
          }
        }
      }
    }
  }

  void _addSharedHistory(
    String id, {
    required bool isOwn,
    required String at,
    required Map<String, Object?>? was,
    required Map<String, Object?> became,
  }) => sharedHistory.add({
    'id':
        '00000000-0000-4000-a0d3-${'${sharedHistory.length}'.padLeft(12, '0')}',
    'pair_id': _sharedRow(id)['pair_id'],
    'record_id': id,
    'is_own': isOwn,
    'at': at,
    'was': was,
    'became': became,
  });

  Map<String, Object?> _ofPair(String id, int minor) => {
    'minor': minor,
    'currency': pairs[id]!['currency'],
  };

  Map<String, Object?> _sharedRow(String id) =>
      sharedExpenses[id] ?? settlements[id]!;

  /// The record of a ledger that the transaction is of.
  String? _sharedOf(String transactionId) =>
      switch (transactions[transactionId]!['assignment']) {
        null => null,
        final json => Assignment.fromJson(json).sharedRecordId,
      };

  /// Null: it is of no record, also not as a possible duplicate.
  bool? _isAuthor(String transactionId) {
    final awaited = reviewItems.values
        .where(
          (item) =>
              item['transaction_id'] == transactionId &&
              item['kind'] == 'duplicate' &&
              item['status'] == 'waiting',
        )
        .firstOrNull?['purpose'];
    final recordId =
        _sharedOf(transactionId) ??
        switch (awaited) {
          {'assignment': final Object json} => Assignment.fromJson(
            json,
          ).sharedRecordId,
          _ => null,
        };

    return recordId == null ? null : _authored.contains(recordId);
  }

  /// What the transaction does to the record [id], when it was made with it.
  void _follow(String id, Map<String, Object?> became) {
    final row = _sharedRow(id);
    if (_authored.contains(id) &&
        row['deleted'] == false &&
        pairs[row['pair_id']]!['status'] == PairStatus.active.name) {
      changeShared(id, became);
    }
  }

  /// Gives the id. In minor units.
  String addDebt(
    String personId,
    DebtKind kind,
    int minor, {
    String date = '2026-12-10',
    String? expected,
    String? transactionId,
  }) {
    final id =
        '00000000-0000-4000-a0c2-${'${debtRecords.length}'.padLeft(12, '0')}';
    debtRecords[id] = {
      'id': id,
      'counterparty_id': personId,
      'kind': kind.name,
      'amount': minor,
      'date': date,
      'expected_date': expected,
      'transaction_id': transactionId,
    };
    if (transactionId != null) review(transactionId, Debt(id));

    return id;
  }

  /// Of two transactions that are there. Gives the id.
  String addExchange(
    String fromId,
    String toId, {
    List<Map<String, Object?>> history = const [],
  }) {
    final id =
        '00000000-0000-4000-a0e1-${'${exchanges.length + _deletedExchanges.length}'.padLeft(12, '0')}';
    exchanges[id] = {'id': id, 'history': history};
    _followExchange(id, fromId, toId);
    review(fromId, Exchange(id));
    review(toId, Exchange(id));

    return id;
  }

  /// The amounts, the accounts and the day are those of the transactions.
  void _followExchange(String id, String fromId, String toId) {
    final from = transactions[fromId]!;
    final to = transactions[toId]!;
    exchanges[id] = {
      ...exchanges[id]!,
      'from_account': from['account_id'],
      'from_amount': (from['amount']! as int).abs(),
      'to_account': to['account_id'],
      'to_amount': to['amount'],
      'date': (_isSecond(from['account_id']) ? to : from)['occurred_on'],
      'from_tx': fromId,
      'to_tx': toId,
    };
  }

  /// [id] is for something else now: the other side waits.
  void _leaveExchange(String exchangeId, String id) {
    final row = exchanges.remove(exchangeId);
    if (row == null) return;

    _deletedExchanges.add(exchangeId);
    final otherId = (row['from_tx'] == id ? row['to_tx'] : row['from_tx'])!;
    transactions[otherId]!['assignment'] = null;
    if (reviewItems.values.every((item) => item['transaction_id'] != otherId)) {
      addToReview(otherId as String);
    }
    review(otherId as String, null);
  }

  Object? _recordExchange(Map<String, Object?> payload) {
    final [from, to] = [
      for (final (side, sign) in [('from', -1), ('to', 1)])
        switch (payload[side]) {
          {'transactionId': final String id} => id,
          {
            'accountId': final String accountId,
            'amount': {'minor': final int minor},
          } =>
            _recordSide(accountId, sign * minor, payload['date']! as String),
          _ => throw ArgumentError.value(payload),
        },
    ];
    final id = addExchange(from, to);
    change();

    return {'exchangeId': id};
  }

  String _recordSide(String accountId, int minor, String day) {
    balances[accountId] = balances[accountId]! + minor;

    return addTransaction(
      accountId,
      minor,
      at: '${day}T11:00:00.000Z',
      on: day,
    );
  }

  /// This device or another one has archived the person [id].
  void archivePerson(String id) {
    counterparties[id] = {
      ...counterparties[id]!,
      'status': 'archived',
      'archived_at': '2026-12-24T12:00:00.000Z',
    };
    change();
  }

  void deletePerson(String id) {
    counterparties.remove(id);
    _deletedPeople.add(id);
    change();
  }

  void deleteDebt(String id) {
    debtRecords.remove(id);
    _deletedDebts.add(id);
  }

  /// See `BalanceView.besides`, by the accounts.
  final Map<String, int> besides = {};

  /// See `BalanceView.firstAt`, by the accounts. Empty: a server of an older
  /// version.
  final Map<String, DateTime> firstAt = {};

  /// This device or another one has archived the account [id].
  void archiveAccount(String id) {
    accounts[id] = {
      ...accounts[id]!,
      'status': 'archived',
      'archived_at': '2026-12-24T12:00:00.000Z',
    };
    for (final row in notificationSources) {
      if (row['account_id'] == id) row['account_id'] = null;
    }
    change();
  }

  /// This device or another one has archived the goal [id], see [closedGoals].
  void archiveGoal(String id) {
    closedGoals.add(id);
    archivedGoals[id] = '2026-12-24T12:00:00.000Z';
    change();
  }

  /// The rules of `UpdateSettings` for another primary currency.
  String? _refusedField(Map<String, Object?> payload) {
    final currency = settings['primary_currency'];
    final next = payload['primaryCurrency'] ?? currency;
    if (currency == null || next == currency) return null;
    if (accounts.isNotEmpty) return 'primaryCurrency';

    return settings['threshold_primary'] != null &&
            payload['thresholds'] == null
        ? 'thresholds'
        : null;
  }

  static PairStatus _answerOf(Map<String, Object?> payload) =>
      payload['accept'] == true ? PairStatus.active : PairStatus.declined;

  /// Another decision was made before.
  bool _reviewed(String type, Map<String, Object?> payload) => switch (type) {
    'resolveDuplicate' || 'markEveryday' || 'dismissUnrecognized' =>
      reviewItems[payload['reviewItemId']]!['status'] != 'waiting',
    'assign' || 'recordDebt' || 'recordSharedExpense' || 'recordSettlement' =>
      payload['expectStatus'] != null && !_isInReview(payload['transactionId']),
    'unassign' =>
      !_isInReview(payload['transactionId']) &&
          '${_assignmentOf(transactions[payload['transactionId']]!)}' !=
              '${payload['assignment']}',
    'unmerge' => transactions[payload['transactionId']]!['merged_into'] == null,
    'resolveHold' =>
      transactions[payload['transactionId']]!['status'] != 'hold',
    'answerInvitation' => ![
      PairStatus.invited.name,
      _answerOf(payload).name,
    ].contains(pairs[payload['pairId']]!['status']),
    'cancelWithdrawal' => !_isTaken(switch (_assignmentOf(
      transactions[payload['transactionId']]!,
    )) {
      null => null,
      final json => Assignment.fromJson(json),
    }),
    _ => false,
  };

  static bool _isTaken(Assignment? assignment) =>
      assignment is FromGoal || assignment is FromCushion;

  Object? _assignmentOf(Map<String, Object?> transaction) =>
      (transfers[transaction['transfer_id']] ?? transaction)['assignment'];

  /// Makes a transfer of two transactions.
  void join(String id, String otherId) {
    for (final side in [id, otherId]) {
      transactions[side]!['transfer_id'] =
          '00000000-0000-4000-b009-000000000001';
    }
  }

  /// The transfer that has taken [minor] out of the savings on [accountId] and has
  /// no other side yet.
  Map<String, Object?>? _takenFrom(Object? accountId, Object? minor) =>
      transfers.values.where((transfer) {
        final debit = transactions[transfer['debit_tx']];

        return transfer['credit_tx'] == null &&
            transfer['assignment'] != null &&
            _isTaken(Assignment.fromJson(transfer['assignment'])) &&
            debit?['account_id'] == accountId &&
            debit?['amount'] == -(minor! as int);
      }).firstOrNull;

  /// What [id] was corrected to, on both sides of its transfer. Its records, its
  /// savings and its payout follow.
  void _edit(Map<String, Object?> payload) {
    final id = payload['transactionId']! as String;
    final amount = payload['amount'] as Map<String, Object?>?;
    final otherAmount = payload['otherAmount'] as Map<String, Object?>?;
    final exchangeId = switch (transactions[id]!['assignment']) {
      {'type': 'exchange', 'exchangeId': final String exchangeId} => exchangeId,
      _ => null,
    };
    final before = _amountsOf(exchangeId);

    for (final side in [id, ?payload['otherSideId'] as String?]) {
      final row = transactions[side]!;
      final accountId = row['account_id']! as String;
      final currency = _currencyOf(accountId).code;
      balances[accountId] = balances[accountId]! - (row['amount']! as int);

      if (amount?['minor'] case final int minor) {
        final next = side == id
            ? minor
            : otherAmount?['minor'] as int? ?? -minor;
        if (next != row['amount'] || otherAmount == null) {
          correct(
            side,
            'amount',
            {'minor': row['amount'], 'currency': currency},
            {'minor': next, 'currency': currency},
          );
        }
        row['amount'] = next;
        if (row['remaining'] != null) row['remaining'] = next;
      }

      if (payload['date'] case final String date) {
        final at = row['occurred_at'] as String?;
        if (at == null) {
          correct(side, 'occurredOn', row['occurred_on'], date);
        } else {
          final next = '$date${at.substring(10)}';
          correct(side, 'occurredAt', at, next);
          row['occurred_at'] = next;
        }
        row['occurred_on'] = date;
      }

      if (payload[side == id ? 'accountId' : 'otherAccountId']
          case final String next) {
        correct(side, 'accountId', accountId, next);
        row['account_id'] = next;
      }

      final next = row['account_id']! as String;
      balances[next] = balances[next]! + (row['amount']! as int);
    }

    if (_sharedOf(id) case final shared?) {
      _follow(shared, {
        if (amount != null)
          'amount': _ofPair(
            _sharedRow(shared)['pair_id']! as String,
            (amount['minor']! as int).abs(),
          ),
        'date': ?payload['date'],
      });
    }

    if (exchangeId != null) {
      final row = exchanges[exchangeId]!;
      _followExchange(
        exchangeId,
        row['from_tx']! as String,
        row['to_tx']! as String,
      );
      final after = _amountsOf(exchangeId);
      if ('$after' != '$before') {
        exchanges[exchangeId]!['history'] = [
          ...row['history']! as List,
          {'at': '2026-12-24T11:30:00.000Z', 'was': before, 'became': after},
        ];
      }
    }

    final transfer = transfers[transactions[id]!['transfer_id']];
    final assignment = switch (transfer?['assignment'] ??
        transactions[id]!['assignment']) {
      null => null,
      final json => Assignment.fromJson(json),
    };

    switch (assignment) {
      case ToSavings(splits: [Split(:final target)], :final from)
          when amount != null:
        final minor = (amount['minor']! as int).abs();
        transfer!['assignment'] = ToSavings([
          Split(target, Money(minor, currencies['EUR']!)),
        ], from: from).toJson();
      case FromGoal() || FromCushion():
        final debit = transfer!['debit_tx']! as String;
        giveBack(debit);
        take(debit, assignment!);
      case Payout(:final payoutId) when amount != null:
        _correctPayout(payoutId, amount['minor']! as int, payload['reason']);
      default:
    }
  }

  Map<String, Object?>? _amountsOf(String? exchangeId) =>
      switch (exchanges[exchangeId]) {
        null => null,
        final row => {
          for (final side in ['from', 'to'])
            side: {
              'minor': row['${side}_amount'],
              'currency': _currencyOf(row['${side}_account']).code,
            },
        },
      };

  /// Null: not of a transfer, or it is not here.
  String? _otherSideOf(String id) {
    final transferId = transactions[id]!['transfer_id'];
    if (transferId == null) return null;

    return transactions.entries
        .where((e) => e.key != id && e.value['transfer_id'] == transferId)
        .firstOrNull
        ?.key;
  }

  /// One side of a transfer with a hold goes alone, but the user takes its
  /// savings back first.
  bool _isHeldBySavings(String id) {
    final other = _otherSideOf(id);
    final transfer = transfers[transactions[id]!['transfer_id']];

    return other != null &&
        [id, other].any((side) => transactions[side]!['status'] == 'hold') &&
        transfer?['assignment'] != null &&
        Assignment.fromJson(transfer!['assignment']) is! OwnTransfer;
  }

  /// With its records. A transfer goes as a whole, but only when the bank has
  /// posted both sides.
  void _delete(String id, String? otherSideId) {
    final sides = [id, ?otherSideId];
    final isPart =
        otherSideId != null &&
        sides.any((side) => transactions[side]!['status'] == 'hold');

    for (final side in isPart ? [id] : sides) {
      final row = transactions[side]!;
      final accountId = row['account_id']! as String;
      balances[accountId] = balances[accountId]! - (row['amount']! as int);
      giveBack(side);

      if (row['status'] == 'hold') {
        row['status'] = 'cancelled';
      } else {
        for (final record in transactions.values) {
          if (record == row || record['merged_into'] == side) {
            record['deleted_at'] = '2026-12-24T12:00:00.000Z';
          }
        }
      }

      if (row['assignment'] case {
        'type': 'paymentPaid',
        'itemId': final item,
      }) {
        itemMarks.removeWhere((mark) => mark['item_id'] == item);
      }
      if (row['assignment'] case {
        'type': 'debt',
        'recordId': final String record,
      }) {
        deleteDebt(record);
      }
      if (_sharedOf(side) case final shared?) {
        _follow(shared, {'deleted': true});
      }
      if (row['assignment'] case {
        'type': 'exchange',
        'exchangeId': final String exchange,
      }) {
        if (isPart) {
          _leaveExchange(exchange, side);
        } else if (exchanges.remove(exchange) != null) {
          _deletedExchanges.add(exchange);
        }
      }
      reviewItems.removeWhere((_, item) => item['transaction_id'] == side);
    }

    final transferId = transactions[id]!['transfer_id'] as String?;
    if (transferId == null) return;

    // Of a deleted one the row stays.
    if (isPart) {
      _leaveTransfer(id);
    } else if (transactions[id]!['status'] == 'cancelled') {
      _removeTransfer(transferId);
    }
  }

  void _removeTransfer(String id) {
    if (transfers.remove(id) != null) _deletedTransfers.add(id);
  }

  /// The other side of [id] waits then, a hold only when it is large.
  void _leaveTransfer(String id) {
    final otherId = _otherSideOf(id)!;
    final other = transactions[otherId]!;
    final transferId = other['transfer_id']! as String;
    other['transfer_id'] = null;

    if (other['status'] != 'hold' ||
        (other['amount']! as int).abs() >=
            (settings['threshold_primary']! as int)) {
      addToReview(otherId);
      review(otherId, null);
    }
    _removeTransfer(transferId);
  }

  Object? _apply(String id, String type, Map<String, Object?> payload) {
    switch (type) {
      case 'terminateSession':
        terminated.add(payload['sessionId']! as String);

        return null;
      case 'updateSettings':
        const columns = {
          'language': 'language',
          'primaryCurrency': 'primary_currency',
          'secondCurrency': 'second_currency',
          'timeZone': 'time_zone',
          'setupStep': 'setup_step',
        };

        final step = payload['setupStep'];
        if (step != null && _stepOf(step) < _stepOf(settings['setup_step'])) {
          payload = {...payload}..remove('setupStep');
        }

        for (final MapEntry(key: field, value: column) in columns.entries) {
          settings[column] = payload[field] ?? settings[column];
        }

        if (payload['thresholds'] case {'primary': {'minor': final minor}}) {
          settings['threshold_primary'] = minor;
        }
        if (payload['thresholds'] case {'second': {'minor': final minor}}) {
          settings['threshold_second'] = minor;
        }
        settings['modules'] = switch (payload) {
          {'modules': final modules?} => modules,
          {'module': {'name': final String name, 'isOn': final bool isOn}} => [
            for (final module in settings['modules']! as List)
              if (module != name) module,
            if (isOn) name,
          ],
          _ => settings['modules'],
        };
        change();

        return null;
      case 'createAccount':
        final id = addAccount(
          payload['name']! as String,
          type: payload['type']! as String,
          minor: (payload['balance']! as Map)['minor'] as int,
          isSecond: payload['currencyRole'] == 'second',
        );
        change();

        return {'accountId': id};
      case 'deleteAccount':
        deleteAccount(payload['accountId']! as String);

        return null;
      case 'addPlanItem' || 'revisePlanItem':
        final from = payload['effectiveFrom']! as String;
        final itemId = addPlanVersion(
          PlanItemData.fromJson(payload['data']),
          from: from,
          itemId: payload['itemId'] as String?,
          reason: payload['reason'] as String?,
          was: _planItem(payload['itemId'])?.at(LocalDate.parse(from)),
          at: '2026-12-24T12:00:00.000Z',
        );
        if (payload['opening'] case {'minor': final int minor}) {
          addOpening(
            (payload['data']! as Map)['type'] == 'goal'
                ? SavingsTarget.goal(itemId)
                : SavingsTarget.cushion,
            minor,
            at: '2026-12-24T12:00:00.000Z',
          );
        }
        change();

        return type == 'addPlanItem' ? {'itemId': itemId} : null;
      case 'deletePlanItem':
        final from = payload['effectiveFrom']! as String;
        addPlanVersion(
          null,
          from: from,
          itemId: payload['itemId']! as String,
          reason: payload['reason'] as String?,
          was: _planItem(payload['itemId'])?.at(LocalDate.parse(from)),
          at: '2026-12-24T12:00:00.000Z',
        );
        change();

        return null;
      case 'archiveGoal':
        archiveGoal(payload['goalId']! as String);

        return null;
      case 'archiveAccount':
        archiveAccount(payload['accountId']! as String);

        return null;
      case 'restoreArchived':
        final id = payload['id']! as String;
        if (accounts[id] case final account?) {
          accounts[id] = {...account, 'status': 'active', 'archived_at': null};
        }
        if (counterparties[id] case final person?) {
          counterparties[id] = {
            ...person,
            'status': 'active',
            'archived_at': null,
          };
        }
        closedGoals.remove(id);
        archivedGoals.remove(id);
        change();

        return null;
      case 'saveCounterparty':
        final name = payload['name']! as String;
        final id = switch (payload['counterpartyId']) {
          final String id => id,
          _ => addPerson(name),
        };
        counterparties[id] = {...counterparties[id]!, 'name': name};
        change();

        return {'counterpartyId': id};
      case 'archiveCounterparty':
        final id = payload['counterpartyId']! as String;
        counterparties[id] = {
          ...counterparties[id]!,
          'status': 'archived',
          'archived_at': '2026-12-24T12:00:00.000Z',
        };
        change();

        return null;
      case 'deleteCounterparty':
        deletePerson(payload['counterpartyId']! as String);

        return null;
      case 'invitePartner':
        final login = payload['login']! as String;
        final id =
            pairs.keys
                .where((id) => pairs[id]!['partner'] == login)
                .firstOrNull ??
            addPair(login, PairStatus.invited);
        pairs[id] = {
          ...pairs[id]!,
          'status': PairStatus.invited.name,
          'is_inviter': true,
          'currency': ?payload['currency'],
          'invited_at': '2026-12-24T12:00:00.000Z',
        };
        change();

        return {'pairId': id};
      case 'answerInvitation':
        setPairStatus(payload['pairId']! as String, _answerOf(payload));

        return null;
      case 'recordSharedExpense' || 'recordSettlement':
        final minor = (payload['amount']! as Map)['minor'] as int;
        final payer = Payer.values.byName(payload['payer']! as String);
        final signed = payer == Payer.me ? -minor : minor;
        final accountId = payload['accountId'] as String?;
        final transactionId = accountId == null
            ? payload['transactionId'] as String?
            : addTransaction(accountId, signed);
        if (accountId != null) {
          balances[accountId] = balances[accountId]! + signed;
        }
        final recordId = addShared(
          payload['pairId']! as String,
          minor,
          payer: payer,
          shares: switch (payload['shares']) {
            null => null,
            final shares => ShareSpec.fromJson(shares),
          },
          date: payload['date']! as String,
          whatFor: payload['whatFor'] as String?,
          transactionId: transactionId,
          isOwn: true,
          at: '2026-12-24T11:30:00.000Z',
          isOtherCurrency: payload['isOtherCurrency'] == true,
        );
        change();

        return {
          type == 'recordSettlement' ? 'settlementId' : 'expenseId': recordId,
          'transactionId': transactionId,
        };
      case 'editSharedExpense' || 'editSettlement':
        final id = (payload['expenseId'] ?? payload['settlementId'])! as String;
        final became = {
          for (final key in ['amount', 'date', 'payer', 'shares'])
            key: ?payload[key],
          if (payload['whatFor'] case final String text)
            'whatFor': text.isEmpty ? null : text,
        };
        if (became.isNotEmpty) changeShared(id, became);
        // It is in no history.
        if (payload['isOtherCurrency'] case final bool isOther) {
          _sharedRow(id)['is_other_currency'] = isOther;
        }
        change();

        return null;
      case 'deleteSharedExpense' || 'deleteSettlement':
        changeShared(
          (payload['expenseId'] ?? payload['settlementId'])! as String,
          {'deleted': true},
        );
        change();

        return null;
      case 'setDefaultShares':
        final id = payload['pairId']! as String;
        pairs[id] = {...pairs[id]!, 'default_shares': payload['shares']};
        change();

        return null;
      case 'breakPair':
        setPairStatus(payload['pairId']! as String, PairStatus.broken);

        return null;
      case 'recordDebt':
        final kind = DebtKind.values.byName(payload['kind']! as String);
        final minor = (payload['amount']! as Map)['minor'] as int;
        final accountId = payload['accountId'] as String?;
        final transactionId = accountId == null
            ? payload['transactionId'] as String?
            : addTransaction(accountId, kind.isGiven ? -minor : minor);
        if (accountId != null) {
          balances[accountId] =
              balances[accountId]! + (kind.isGiven ? -minor : minor);
        }
        final recordId = addDebt(
          payload['counterpartyId']! as String,
          kind,
          minor,
          date: payload['date']! as String,
          expected: payload['expectedDate'] as String?,
          transactionId: transactionId,
        );
        change();

        return {'recordId': recordId, 'transactionId': transactionId};
      case 'editDebtRecord':
        final row = debtRecords[payload['recordId']]!;
        debtRecords[payload['recordId']! as String] = {
          ...row,
          'counterparty_id': payload['counterpartyId'],
          'kind': payload['kind'],
          'amount': (payload['amount'] as Map?)?['minor'] ?? row['amount'],
          'date': payload['date'] ?? row['date'],
          'expected_date': payload['expectedDate'],
        };
        change();

        return null;
      case 'deleteDebtRecord':
        final id = payload['recordId']! as String;
        if (debtRecords[id]!['transaction_id'] case final String linked) {
          review(linked, null);
        } else {
          deleteDebt(id);
        }
        change();

        return null;
      case 'recordExchange':
        return _recordExchange(payload);
      case 'undoPlanVersion':
        final id = payload['itemId']! as String;
        final item = _planItem(id)!;
        final PlanVersion(:effectiveFrom) = item.made.last;
        addPlanVersion(
          PlanItem(
            id: id,
            versions: item.made.sublist(0, item.made.length - 1),
          ).at(effectiveFrom),
          from: '$effectiveFrom',
          itemId: id,
          kind: 'undo',
          was: item.at(effectiveFrom),
          at: '2026-12-24T12:00:00.000Z',
        );
        change();

        return null;
      case 'markPayment':
        final {'itemId': id, 'occurrence': date, 'mark': mark} = payload;
        paymentMarks['$id $date'] = (
          mark: PaymentMark.values.byName(mark! as String),
          transactionId: payload['transactionId'] as String?,
        );
        for (final row in transactions.values) {
          if (row['assignment'] case {'itemId': final String other}
              when other == id) {
            review(row['id']! as String, null);
          }
        }
        if (payload['transactionId'] case final String paidWith) {
          review(
            paidWith,
            PaymentPaid(id! as String, LocalDate.parse(date! as String)),
          );
        }
        change();

        return null;
      // The balances of the feed were entered before it.
      case 'recordTransaction':
        final id = payload['accountId']! as String;
        final amount = payload['amount']! as Map;
        balances[id] = balances[id]! + (amount['minor'] as int);
        final isLarge = payload['intent'] == 'review';
        reviewItems[payload['replacesReviewItemId']]?['status'] = 'reviewed';
        final transactionId = addTransaction(
          id,
          amount['minor'] as int,
          at: payload['occurredAt']! as String,
          columns: {if (isLarge) 'kind': 'large'},
        );
        if (payload['assignment'] case {'type': 'largeOther'} && final large) {
          transactions[transactionId]!['assignment'] = large;
        } else if (_takenFrom(payload['otherAccountId'], amount['minor'])
            case final transfer? when payload['assignment'] != null) {
          transfer['credit_tx'] = transactionId;
          transactions[transactionId]!['transfer_id'] = transfer['id'];
        } else if (payload['assignment'] case final assignment?) {
          addTransfer(
            transactionId,
            Assignment.fromJson(assignment),
            otherAccountId: payload['otherAccountId'] as String?,
          );
          final purpose = Assignment.fromJson(assignment);
          if (_isTaken(purpose)) take(transactionId, purpose);
        } else if (isLarge) {
          addToReview(transactionId);
        }

        final otherSide = joinWith;
        if (otherSide != null) join(transactionId, otherSide);
        joinWith = null;
        change();

        return {'transactionId': transactionId, 'otherSideId': ?otherSide};
      // Only the amount and the account, as if the balances were older.
      case 'editTransaction':
        _edit(payload);
        change();

        return null;
      case 'deleteTransaction':
        _delete(
          payload['transactionId']! as String,
          payload['otherSideId'] as String?,
        );
        change();

        return null;
      case 'recordBalance':
        final id = payload['accountId']! as String;
        final minor = (payload['amount']! as Map)['minor'] as int;
        final difference = minor - balances[id]!;
        final threshold =
            settings[_isSecond(id) ? 'threshold_second' : 'threshold_primary']
                as int?;
        balances[id] = minor;

        if (threshold != null && difference.abs() >= threshold) {
          final transactionId = addTransaction(
            id,
            difference,
            at: payload['at']! as String,
            columns: {'kind': 'discrepancy', 'remaining': difference},
          );
          addToReview(transactionId, kind: 'discrepancy');
        }
        change();

        return null;
      case 'dismissUnrecognized':
        reviewItems[payload['reviewItemId']]!['status'] = 'dismissed';
        change();

        return null;
      case 'resolveDuplicate':
        resolveDuplicate(
          payload['reviewItemId']! as String,
          isOne: payload['decision'] == 'merge',
        );
        change();

        return null;
      case 'unmerge':
        transactions[payload['transactionId']]!['merged_into'] = null;
        change();

        return null;
      case 'resolveHold':
        final row = transactions[payload['transactionId']]!;
        if (payload['decision'] == 'keep') {
          row['hold_kept_at'] = '2026-12-24T12:00:00.000Z';
        } else {
          if (_otherSideOf(payload['transactionId']! as String) != null) {
            _leaveTransfer(payload['transactionId']! as String);
          }
          row['status'] = 'cancelled';
        }
        change();

        return null;
      case 'markEveryday':
        final item = reviewItems[payload['reviewItemId']]!;
        review(item['transaction_id']! as String, const Everyday());
        change();

        return null;
      case 'assign':
        final id = payload['transactionId']! as String;
        final assignment = Assignment.fromJson(payload['assignment']);
        giveBack(id);
        review(id, assignment);

        final isOfTransfer =
            _isTaken(assignment) ||
            assignment is OwnTransfer ||
            assignment is ToSavings;

        if (isOfTransfer && transactions[id]!['transfer_id'] == null) {
          _addSide(id, assignment, payload['otherAccountId'] as String?);
        } else if (!isOfTransfer) {
          _removeTransferOf(id);
        }

        if (_isTaken(assignment)) take(id, assignment);

        // That of a side is in its transfer.
        if (transactions[id]!['transfer_id'] case final transferId?) {
          transfers[transferId]?['other_account'] = payload['otherAccountId'];
          transactions[id]!['assignment'] = null;
          transfers[transferId]?['assignment'] = assignment.toJson();
        }
        change();

        return null;
      case 'unassign':
        final id = payload['transactionId']! as String;
        final transferId = transactions[id]!['transfer_id'];
        final transfer = transfers[transferId];

        if (transfer == null) {
          review(id, null);
        } else if (transfer['debit_tx'] != null &&
            transfer['credit_tx'] != null) {
          final sides = [transfer['debit_tx'], transfer['credit_tx']];
          final decided = reviewItems.values
              .where((row) => sides.contains(row['transaction_id']))
              .firstOrNull;
          transfer
            ..['assignment'] = decided == null
                ? const OwnTransfer().toJson()
                : null
            ..['by_rule'] = false;
          if (decided != null) {
            review(decided['transaction_id']! as String, null);
          }
        } else {
          _removeTransferOf(id);
          review(id, null);
        }
        change();

        return null;
      case 'cancelWithdrawal':
        final id = payload['transactionId']! as String;
        final transferId = transactions[id]!['transfer_id'];
        final transfer = transfers[transferId]!;
        giveBack(transfer['debit_tx']);

        if (transfer['credit_tx'] != null) {
          transfer['assignment'] = null;
        } else {
          transfers.remove(transferId);
          _deletedTransfers.add(transferId! as String);
          transactions[id]!['transfer_id'] = null;
        }

        if (reviewItems.values.every((row) => row['transaction_id'] != id)) {
          addToReview(id);
        }
        review(id, null);
        change();

        return null;
      case 'confirmPayout':
        confirmPayout(payload, commandId: id);
        change();

        return {'payoutId': payouts.last['id']};
      case 'correctPayout':
        _correctPayout(
          payload['payoutId'],
          (payload['amount']! as Map)['minor'] as int,
          payload['reason'],
        );
        change();

        return null;
      case 'replacePayoutTransaction':
        final id = payload['transactionId']! as String;
        final row = payouts.firstWhere(
          (row) => row['id'] == payload['payoutId'],
        );
        if (row['transaction_id'] case final String was) review(was, null);
        _correctPayout(
          payload['payoutId'],
          transactions[id]!['amount']! as int,
          payload['reason'],
        );
        row['transaction_id'] = id;
        review(id, Payout(payload['payoutId']! as String));
        change();

        return null;
      case 'answerDelayedPayout':
        final id = payload['transactionId']! as String;

        if (payload['isPayout']! as bool) {
          deviations.removeWhere((row) {
            final isCut = row['cut_from'] != null;
            if (isCut) _deletedDeviations.add(row['id']! as String);

            return isCut;
          });
          final payoutId = payouts.last['id']! as String;
          _correctPayout(payoutId, transactions[id]!['amount']! as int, null);
          payouts.last['transaction_id'] = id;
          review(id, Payout(payoutId));
        } else {
          review(id, const OtherIncome());
        }
        change();

        return null;
      // What it does to the numbers is up to [editFeed].
      case 'setDeviation':
        setDeviation(
          payload['periodId']! as String,
          ItemRef.fromJson(payload['item']),
          DeviationChange.fromJson(payload['change']),
          reason: payload['reason'] as String?,
        );
        change();

        return null;
      case 'saveTransferRule':
        final id = addRule(
          payload['toAccountId']! as String,
          (payload['amount']! as Map)['minor'] as int,
          SavingsTarget.fromJson(payload['target']),
          fromId: payload['fromAccountId'] as String?,
          id: payload['ruleId'] as String?,
        );
        change();

        return {'ruleId': id};
      case 'deleteTransferRule':
        transferRules.remove(payload['ruleId']);
        _deletedRules.add(payload['ruleId']! as String);
        change();

        return null;
      case 'saveScenario':
        final id = addScenario(payload['name']! as String, [
          for (final change in payload['changes']! as List)
            ScenarioChange.fromJson(change),
        ], id: payload['id'] as String?);
        change();

        return {'scenarioId': id};
      case 'toggleScenario':
        scenarios[payload['id']]!['enabled'] = payload['enabled'];
        change();

        return null;
      case 'applyScenario':
        scenarios[payload['id']]!['enabled'] = false;
        change();

        return null;
      case 'deleteScenario':
        deleteScenario(payload['id']! as String);

        return null;
      case 'saveTemplate':
        final id = addTemplate(
          payload['template']! as Map<String, Object?>,
          id: payload['templateId'] as String?,
        );
        change();

        return {'templateId': id};
      case 'deleteTemplate':
        deleteTemplate(payload['templateId']! as String);

        return null;
      case 'saveNotificationSource':
        addSource(
          payload['package']! as String,
          deviceId: deviceId!,
          appLabel: payload['appLabel']! as String,
          templateId: payload['templateId'] as String?,
          accountId: payload['accountId'] as String?,
          silenceDays: payload['silenceDays']! as int,
          warningHidden: payload['warningHidden']! as bool,
        );
        change();

        return null;
      case 'deleteNotificationSource':
        removeSource(payload['package']! as String, deviceId!);

        return null;
      case 'recordNotification':
        _recordNotification(payload);
        change();

        return null;
      case 'importStatement':
        final ImportRequest(:accountId, :fileName, :fileHash, :lines) =
            statements.last;
        imports[fileHash] = DateTime.utc(2026, 12, 24, 12);
        importRows.add({
          'id': id,
          'file_name': fileName,
          'line_count': lines.length,
          'imported_at': '2026-12-24T12:00:00.000Z',
        });
        for (final line in lines) {
          if (lineStatuses[line.lineNo]?.status == ImportLineStatus.known) {
            continue;
          }

          addTransaction(
            accountId,
            line.amount.minor,
            on: '${line.occurredOn}',
            columns: {'source': 'statement', 'occurred_at': null},
          );
        }
        change();

        return null;
      default:
        throw ArgumentError.value(type, 'type');
    }
  }

  /// Keeps it. Gives the refusal of one that the server cannot read.
  http.Response? _readStatement(Map<String, Object?> json) {
    try {
      statements.add(CommandCodec.decodeImport(json));

      return null;
    } on DomainError catch (error) {
      return _error(422, error.code.name, error.params);
    }
  }

  /// Every line is new, until the file is imported.
  ImportPreview _previewOf(ImportRequest request) {
    final importedAt = imports[request.fileHash];

    return ImportPreview(
      lines: [
        for (final line in request.lines)
          (
            lineNo: line.lineNo,
            status: importedAt == null
                ? lineStatuses[line.lineNo]?.status ?? ImportLineStatus.added
                : ImportLineStatus.known,
            isForReview: lineStatuses[line.lineNo]?.isForReview ?? false,
          ),
      ],
      total: request.lines.fold(
        Money(
          0,
          (request.lines.firstOrNull?.amount ?? request.balance!.amount)
              .currency,
        ),
        (sum, line) => sum + line.amount,
      ),
      alreadyImportedAt: importedAt,
    );
  }

  PlanItem? _planItem(Object? id) {
    final rows = planVersions.where((row) => row['item_id'] == id);
    if (rows.isEmpty) return null;

    return PlanItem(
      id: id! as String,
      versions: [
        for (final row in rows)
          PlanVersion(
            id: row['id']! as String,
            kind: PlanVersionKind.values.byName(row['kind']! as String),
            effectiveFrom: LocalDate.parse(row['effective_from']! as String),
            data: row['data'] == null
                ? null
                : PlanItemData.fromJson(row['data']),
          ),
      ],
    );
  }

  http.Response _login(Map<String, Object?> body) {
    final login = body['login']! as String;
    final user = users[login];
    if (user == null || body['password'] != user.password) {
      return _error(401, 'wrongCredentials');
    }

    deviceId = body['deviceId'] as String?;
    final token = 'token-${ended.length}-${sessions.length}-$login';
    sessions[token] = login;

    return _json({
      'token': token,
      'user': {'id': userIds[login] ?? annaDevice, 'login': login},
      'mustChangePassword': user.isTemporary,
    });
  }
}

/// With the sums of the [terms], whatever amounts they have.
CanSpendView canSpendOf(
  List<CanSpendTerm> terms, {
  LocalDate? payout,
  bool delayed = false,
  DateTime? balanceAsOf,
}) {
  Money sum(Iterable<Money> amounts) => amounts.reduce((a, b) => a + b);
  final zero = Money(0, terms.first.amount.currency);
  final summed = [
    for (final CanSpendTerm(:kind, :items) in terms)
      CanSpendTerm(
        kind: kind,
        amount: sum([zero, for (final item in items) item.amount]),
        items: items,
      ),
  ];

  return CanSpendView(
    untilPayout: sum([for (final term in summed) term.amount]),
    terms: summed,
    nextExpectedPayout: payout,
    delayed: delayed,
    balanceAsOf: balanceAsOf,
  );
}

int _stepOf(Object? name) => SetupStep.values.byName(name! as String).index;

Map<String, Object?> _upsert(
  String entity,
  String id,
  Map<String, Object?> row,
) => {'entity': entity, 'id': id, 'op': 'upsert', 'row': row};

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json'},
);

http.Response _error(
  int status,
  String code, [
  Map<String, Object?> params = const {},
]) => http.Response(jsonEncode({'code': code, 'params': params}), status);

Map<String, Object?> sessionRow(
  String id, {
  required String deviceId,
  String name = 'Phone',
  String lastSeenAt = '2026-12-20T10:00:00.000Z',
}) => {
  'id': id,
  'device_id': deviceId,
  'device_name': name,
  'created_at': '2026-12-01T10:00:00.000Z',
  'last_seen_at': lastSeenAt,
};
