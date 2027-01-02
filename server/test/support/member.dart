import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import 'auth_harness.dart';

typedef Json = Map<String, Object?>;

Json eur(int minor) => {'minor': minor, 'currency': 'EUR'};

Json czk(int minor) => {'minor': minor, 'currency': 'CZK'};

const equalShares = {'type': 'equal'};

/// A user who keeps shared expenses, with one account, payouts of 2000 on the
/// 15th and 500 for everyday, all in the primary [currency].
class Member {
  Member(this.server, this.login, {this.currency = 'EUR'});

  static const password = 'correct horse';

  final AuthHarness server;
  final String login;
  final String currency;
  late final String token;
  late final String account;

  static const today = '2026-12-24';

  Json _money(int minor) => {'minor': minor, 'currency': currency};

  /// With the [balance], and a review of everything from [threshold] on.
  Future<void> start({int balance = 100000, int threshold = 10000}) async {
    await server.createUser(login, password);
    token = await server.token(login, password);
    await send('updateSettings', {
      'primaryCurrency': currency,
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(threshold)},
      'modules': ['sharedExpenses'],
    });
    account = await addAccount(balance: balance);

    for (final data in [
      {'type': 'incomeSchedule', 'day': 15, 'accountId': account},
      {
        'type': 'expectedIncome',
        for (final kind in ['usual', 'cautious'])
          kind: {'type': 'incomeAmount', 'value': _money(200000)},
      },
      {'type': 'everydaySpending', 'amount': _money(50000)},
    ]) {
      await send('addPlanItem', {
        'kind': data['type'],
        'data': data,
        'effectiveFrom': today,
      });
    }

    await send('updateSettings', {'setupStep': 'done'});
  }

  Future<String> addAccount({
    String type = 'everyday',
    int balance = 100000,
    String role = 'primary',
  }) async =>
      (await send('createAccount', {
            'name': 'Card of $login',
            'type': type,
            'currencyRole': role,
            'balance': {
              'minor': balance,
              'currency': role == 'primary' ? currency : 'CZK',
            },
          }))['accountId']!
          as String;

  Future<Reply> command(String type, Json payload, {String? id}) =>
      server.command(token, type, payload, id: id);

  /// Returns the result.
  Future<Json> send(String type, Json payload) async {
    final reply = await command(type, payload);
    expect(reply.status, 200, reason: '$type $payload ${reply.json}');

    return (reply.json!['result'] as Json?) ?? const {};
  }

  /// A second after the last one: the balance of the account is of before it.
  Future<Json> expense(String pair, int amount, [Json changes = const {}]) {
    server.clock.advance(const Duration(seconds: 1));

    return send('recordSharedExpense', expenseOf(pair, amount, changes));
  }

  Json expenseOf(String pair, int amount, [Json changes = const {}]) => {
    'pairId': pair,
    'amount': _money(amount),
    'date': today,
    'payer': 'me',
    'shares': equalShares,
    ...changes,
  };

  Future<Json> settlement(String pair, int amount, [Json changes = const {}]) {
    server.clock.advance(const Duration(seconds: 1));

    return send('recordSettlement', {
      'pairId': pair,
      'amount': _money(amount),
      'date': today,
      'payer': 'me',
      ...changes,
    });
  }

  /// Entered by hand a second after the last one.
  Future<String> transaction(int amount, {String intent = 'everyday'}) async {
    server.clock.advance(const Duration(seconds: 1));

    return (await send('recordTransaction', {
          'accountId': account,
          'amount': eur(amount),
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': intent,
        }))['transactionId']!
        as String;
  }

  /// The id of a transaction that a phone has caught.
  Future<String> notified(int amount, {bool isHold = false}) async {
    await send('saveNotificationSource', {
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'accountId': account,
      'silenceDays': 3,
      'warningHidden': false,
    });
    server.clock.advance(const Duration(seconds: 1));
    final ref = server.random.uuid();
    await send('recordNotification', {
      'sourceRef': ref,
      'notificationKey': 'a' * 64,
      'package': 'com.example.bank',
      'postedAt': server.clock.now().toIso8601String(),
      'parsed': {
        'amount': eur(amount),
        'isHold': isHold,
        'balanceKind': 'available',
      },
    });

    return (await rowsOf('transactions'))
            .singleWhere((row) => row['source_ref'] == ref)['id']!
        as String;
  }

  Future<void> assign(String transactionId, Json assignment) => send('assign', {
    'transactionId': transactionId,
    'assignment': assignment,
  });

  Future<void> turn({
    required bool isOn,
    Module module = Module.sharedExpenses,
  }) => send('updateSettings', {
    'module': {'name': module.name, 'isOn': isOn},
  });

  Future<SyncBatch> sync([int since = 0, String on = today]) async {
    final reply = await server.sync(token, since: since, feedFor: on);
    expect(reply.status, 200, reason: '${reply.json}');
    final batch = SyncBatch.fromJson(reply.json);

    // One without its row breaks the replica for good.
    for (final change in batch.changes) {
      expect(change.row == null, change.op == ChangeOp.delete);
    }

    return batch;
  }

  Future<List<Json>> rowsOf(String entity) async => [
    for (final change in (await sync()).changes)
      if (change.entity == entity && change.op == ChangeOp.upsert) change.row!,
  ];

  Future<Json> rowOf(String entity, Object? id) async =>
      (await rowsOf(entity)).singleWhere((row) => row['id'] == id);

  Future<FeedView> feed({String on = today}) async => (await sync(0, on)).feed!;

  /// What the ledger [pair] says, above zero the other one owes. Null when it is
  /// not shown.
  Future<int?> balance(String pair) async => (await feed()).shared
      .where((view) => view.pairId == pair)
      .firstOrNull
      ?.balance
      .minor;

  Future<int> spent() async => (await feed()).current.everydaySpent!.minor;

  Future<int> canSpend() async => (await feed()).canSpend.untilPayout.minor;

  Future<Object?> assignmentOf(String transactionId) async =>
      (await rowOf('transactions', transactionId))['assignment'];

  Future<bool> isWaiting(String transactionId) async =>
      (await rowsOf('review_items')).any(
        (item) =>
            item['transaction_id'] == transactionId &&
            item['status'] == 'waiting',
      );
}

/// Without a [currency] as the app of v1.0.0 does it.
Future<String> link(Member inviter, Member other, {String? currency}) async {
  final pair =
      (await inviter.send('invitePartner', {
            'login': other.login,
            'currency': ?currency,
          }))['pairId']!
          as String;
  await other.send('answerInvitation', {
    'pairId': pair,
    'accept': true,
    'currency': ?currency,
  });

  return pair;
}

Future<(AuthHarness, List<Member>)> startMembers(List<String> logins) async {
  final server = await AuthHarness.start();
  final members = [for (final login in logins) Member(server, login)];

  for (final member in members) {
    await member.start();
  }

  return (server, members);
}
