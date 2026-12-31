import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _nobody = '3f2504e0-4f89-41d3-9a0c-0305e82c33ff';

typedef Json = Map<String, Object?>;

const _equal = {'type': 'equal'};

Json _percent(int own) => {'type': 'percent', 'own': own};

Matcher _refused(String reason) =>
    isError(422, 'invitationRejected', {'reason': reason});

/// What a command of [login] holds until its end.
String _lockOf(String login) =>
    'SELECT pg_advisory_xact_lock(hashtextextended(id::text, 0)) '
    "FROM users WHERE login = '$login'";

/// Completes when somebody waits for the lock of [login].
Future<void> _waitForLockOf(AuthHarness server, String login) async {
  final waited = Stopwatch()..start();

  while ((await server.rows(
    "SELECT 1 FROM pg_locks JOIN users ON login = '$login' "
    "WHERE locktype = 'advisory' AND NOT granted AND database = "
    '(SELECT oid FROM pg_database WHERE datname = current_database()) '
    'AND (classid::bigint << 32 | objid::bigint) = '
    'hashtextextended(id::text, 0)',
  )).isEmpty) {
    if (waited.elapsed > const Duration(seconds: 10)) {
      fail('Nobody waits for $login');
    }
  }
}

/// A user with the module on.
class _Member {
  _Member(this.server, this.login);

  final AuthHarness server;
  final String login;
  late final String token;

  Future<void> start({String? currency = 'EUR'}) async {
    await server.createUser(login, _password);
    token = await server.token(login, _password);
    await send('updateSettings', {
      'primaryCurrency': ?currency,
      'timeZone': 'Europe/Berlin',
      'modules': ['sharedExpenses'],
    });
  }

  Future<Reply> command(String type, Json payload, {String? id}) =>
      server.command(token, type, payload, id: id);

  Future<Json> send(String type, Json payload) async {
    final reply = await command(type, payload);
    expect(reply.status, 200, reason: '$type $payload ${reply.json}');

    return (reply.json!['result'] as Json?) ?? const {};
  }

  Future<Reply> invite(String login) =>
      command('invitePartner', {'login': login});

  /// Returns the id of the pair.
  Future<String> invited(String login) async =>
      (await send('invitePartner', {'login': login}))['pairId']! as String;

  Future<Reply> answer(String pair, {required bool accept}) =>
      command('answerInvitation', {'pairId': pair, 'accept': accept});

  Future<Reply> turn({required bool isOn}) => command('updateSettings', {
    'module': {'name': 'sharedExpenses', 'isOn': isOn},
  });

  Future<Reply> useCurrency(String code) =>
      command('updateSettings', {'primaryCurrency': code});

  Future<SyncBatch> sync([int since = 0]) async =>
      SyncBatch.fromJson((await server.sync(token, since: since)).json);

  /// The rows of the pairs that a new device gets.
  Future<List<Json>> pairs() async => [
    for (final change in (await sync()).changes)
      if (change.entity == 'pairs' && change.op == ChangeOp.upsert) change.row!,
  ];

  /// A device that has everything up to [since] gets nothing but the pair.
  Future<Change> onlyChangeSince(int since) async =>
      (await sync(since)).changes.single;
}

void main() {
  late AuthHarness server;
  late _Member anna;
  late _Member boris;

  setUp(() async {
    server = await AuthHarness.start();
    anna = _Member(server, 'anna');
    boris = _Member(server, 'boris');
    await anna.start();
    await boris.start();
  });

  Future<String> linked() async {
    final pair = await anna.invited('boris');
    expect((await boris.answer(pair, accept: true)).status, 200);

    return pair;
  }

  test('an invitation is accepted: each sees the pair and the login of the '
      'other, nothing else', () async {
    await anna.send('createAccount', {
      'name': 'Secret card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': {'minor': 1, 'currency': 'EUR'},
    });
    final before = {
      for (final member in [anna, boris]) member: (await member.sync()).rev,
    };
    final pair = await anna.invited('boris');
    final row = {
      'id': pair,
      'status': 'invited',
      'invited_at': '2026-12-24T00:00:00.000Z',
      'currency': null,
      'default_shares': _equal,
    };
    final [toAnna, toBoris] = [
      for (final member in [anna, boris])
        await member.onlyChangeSince(before[member]!),
    ];

    expect(toAnna.row, {...row, 'partner': 'boris', 'is_inviter': true});
    expect(toBoris.row, {...row, 'partner': 'anna', 'is_inviter': false});

    final after = (await anna.sync()).rev;
    expect((await boris.answer(pair, accept: true)).status, 200);

    // The device of the inviter gets the answer too.
    expect((await anna.onlyChangeSince(after)).row, {
      ...row,
      'partner': 'boris',
      'is_inviter': true,
      'status': 'active',
      'currency': 'EUR',
    });
    expect(await boris.pairs(), [
      {
        ...row,
        'partner': 'anna',
        'is_inviter': false,
        'status': 'active',
        'currency': 'EUR',
      },
    ]);

    // Neither the data nor the id of the other one.
    final ids = {
      for (final [login, id] in await server.rows(
        'SELECT login, id::text FROM users',
      ))
        login! as String: id! as String,
    };
    for (final path in ['/v1/sync?since=0&wait=0', '/v1/export']) {
      final reply = await server.request('GET', path, token: boris.token);
      final text = jsonEncode(reply.json);

      expect(text, isNot(contains('Secret card')), reason: path);
      expect(text, isNot(contains(ids['anna'])), reason: path);
    }
  });

  test('the devices of the partner are woken', () async {
    final since = (await boris.sync()).rev;
    final waiting = server.sync(boris.token, since: since, wait: 25);
    await anna.invited('boris');

    final reply = await waiting.timeout(const Duration(seconds: 10));
    expect(
      SyncBatch.fromJson(reply.json).changes.single.row,
      containsPair('partner', 'anna'),
    );
  });

  test('S-23a: login not found', () async {
    final before = await server.dump();

    for (final login in ['nobody', 'Boris', "' OR ''='"]) {
      expect(await anna.invite(login), isError(422, 'userNotFound'));
    }
    expect(await server.dump(), before);
  });

  test('S-23b: invitation to self, linked user or other currency', () async {
    final chris = _Member(server, 'chris');
    await chris.start(currency: 'CZK');
    // The setup of these two has not begun.
    final dana = _Member(server, 'dana');
    await dana.start(currency: null);
    await _Member(server, 'erin').start(currency: null);
    await linked();
    final before = await server.dump();

    for (final (from, to, reason) in [
      (anna, 'anna', 'self'),
      (anna, 'boris', 'linked'),
      (boris, 'anna', 'linked'),
      (anna, 'chris', 'currency'),
      (chris, 'anna', 'currency'),
      (anna, 'dana', 'currency'),
      (dana, 'erin', 'currency'),
    ]) {
      expect(
        await from.invite(to),
        _refused(reason),
        reason: '${from.login} $to',
      );
    }
    expect(await server.dump(), before);
  });

  test('S-23e: B declines, and A can ask again', () async {
    final pair = await anna.invited('boris');
    expect((await boris.answer(pair, accept: false)).status, 200);

    expect(
      (await anna.pairs()).single,
      allOf(containsPair('status', 'declined'), containsPair('currency', null)),
    );

    server.clock.advance(const Duration(days: 1));
    expect(await anna.invited('boris'), pair);
    expect(
      (await boris.pairs()).single,
      allOf(
        containsPair('status', 'invited'),
        containsPair('is_inviter', false),
        containsPair('invited_at', '2026-12-25T00:00:00.000Z'),
      ),
    );

    // The one who has declined can also be the one who asks.
    await boris.answer(pair, accept: false);
    expect(await boris.invited('anna'), pair);
    expect(await boris.answer(pair, accept: true), isError(422, 'notFound'));
    expect((await anna.answer(pair, accept: true)).status, 200);
    expect((await boris.pairs()).single, containsPair('status', 'active'));
  });

  test('test_inviter_cannot_accept_own_invitation', () async {
    final chris = _Member(server, 'chris');
    await chris.start();
    final pair = await anna.invited('boris');
    final before = await server.dump();

    for (final accept in [true, false]) {
      for (final member in [anna, chris]) {
        expect(
          await member.answer(pair, accept: accept),
          isError(422, 'notFound'),
          reason: '${member.login} $accept',
        );
      }
      expect(
        await boris.answer(_nobody, accept: accept),
        isError(422, 'notFound'),
      );
    }
    expect(await server.dump(), before);
  });

  test('somebody else neither sees nor changes a pair', () async {
    final chris = _Member(server, 'chris');
    await chris.start();
    final pair = await linked();
    final before = await server.dump();

    for (final (type, more) in [
      ('answerInvitation', {'accept': true}),
      ('breakPair', const <String, Object?>{}),
      ('setDefaultShares', {'shares': _equal}),
    ]) {
      expect(
        await chris.command(type, {'pairId': pair, ...more}),
        isError(422, 'notFound'),
        reason: type,
      );
    }
    expect(await server.dump(), before);
    expect(await chris.pairs(), isEmpty);

    // A pair of the same person with another one is a pair of its own.
    final other = await anna.invited('chris');
    expect((await boris.pairs()).single, containsPair('id', pair));
    expect((await chris.pairs()).single, containsPair('id', other));
    expect(await anna.pairs(), hasLength(2));
  });

  test('a repeated command and the same answer from another device change '
      'nothing', () async {
    final id = server.random.uuid();
    final first = await anna.command('invitePartner', {
      'login': 'boris',
    }, id: id);
    final pair = (first.json!['result']! as Json)['pairId']! as String;
    Future<int> pairs() async =>
        (await server.rows('SELECT count(*)::int FROM pairs')).single.single!
            as int;

    // The answer was lost; and the other phone asks the same.
    final again = await anna.command('invitePartner', {
      'login': 'boris',
    }, id: id);
    expect(again.json, first.json);
    server.clock.advance(const Duration(days: 1));
    final rev = (await boris.sync()).rev;
    expect(await anna.invited('boris'), pair);
    expect((await boris.sync()).rev, rev);
    expect(await pairs(), 1);

    // He was asked meanwhile, so he answers instead.
    expect(await boris.invite('anna'), _refused('received'));

    final answer = server.random.uuid();
    final payload = {'pairId': pair, 'accept': true};
    final accepted = await boris.command(
      'answerInvitation',
      payload,
      id: answer,
    );
    final since = (await anna.sync()).rev;
    final repeated = await boris.command(
      'answerInvitation',
      payload,
      id: answer,
    );
    expect(repeated.json, accepted.json);
    expect((await boris.answer(pair, accept: true)).status, 200);
    expect(
      await boris.answer(pair, accept: false),
      isError(422, 'alreadyReviewed'),
    );

    // The answer to the invitation, sent again after the link has ended.
    await anna.send('breakPair', {'pairId': pair});
    await boris.send('breakPair', {'pairId': pair});
    expect(
      (await boris.command('answerInvitation', payload, id: answer)).json,
      accepted.json,
    );
    expect(
      await boris.answer(pair, accept: true),
      isError(422, 'alreadyReviewed'),
    );
    final change = await anna.onlyChangeSince(since);
    expect(change.row, containsPair('status', 'broken'));
  });

  test('two who invite each other at once get one pair', () async {
    for (var i = 0; i < 5; i++) {
      final replies = await Future.wait([
        anna.invite('boris'),
        boris.invite('anna'),
      ]);
      final refused = replies.where((reply) => reply.status != 200);
      expect(refused.single, _refused('received'));

      final row = (await anna.pairs()).single;
      final isAnna = row['is_inviter']! as bool;
      await (isAnna ? boris : anna).answer(row['id']! as String, accept: false);
    }
  });

  test('both can break the link and be linked again', () async {
    for (final member in [anna, boris]) {
      final pair = await linked();
      await member.send('breakPair', {'pairId': pair});

      for (final one in [anna, boris]) {
        expect(
          (await one.pairs()).singleWhere((row) => row['id'] == pair),
          allOf(
            containsPair('status', 'broken'),
            containsPair('currency', 'EUR'),
          ),
        );
      }
    }
    expect(await anna.pairs(), hasLength(2));

    // Only a link can be broken.
    final pair = await anna.invited('boris');
    for (final status in ['invited', 'declined']) {
      expect(
        await anna.command('breakPair', {'pairId': pair}),
        isError(422, 'invalidPayload', {'field': 'payload.pairId'}),
        reason: status,
      );
      await boris.answer(pair, accept: false);
    }
  });

  test('either sets the usual shares, and each sees the own one', () async {
    final pair = await anna.invited('boris');
    Future<Reply> set(_Member member, Json shares) =>
        member.command('setDefaultShares', {'pairId': pair, 'shares': shares});
    Future<Object?> of(_Member member) async =>
        (await member.pairs()).single['default_shares'];

    expect(
      await set(anna, _percent(60)),
      isError(422, 'invalidPayload', {'field': 'payload.pairId'}),
    );
    await boris.answer(pair, accept: true);

    for (final (member, shares, forAnna, forBoris) in [
      (anna, _percent(60), _percent(60), _percent(40)),
      (boris, _percent(33), _percent(67), _percent(33)),
      (boris, _percent(0), _percent(100), _percent(0)),
      (anna, _equal, _equal, _equal),
    ]) {
      final since = {
        for (final one in [anna, boris]) one: (await one.sync()).rev,
      };
      expect((await set(member, shares)).status, 200);
      expect(await of(anna), forAnna);
      expect(await of(boris), forBoris);

      for (final MapEntry(key: one, value: rev) in since.entries) {
        expect((await one.onlyChangeSince(rev)).id, pair);
      }
    }

    await boris.send('breakPair', {'pairId': pair});
    expect(await set(anna, _percent(60)), isError(422, 'pairBroken'));
  });

  test('while the module is off every command is refused, and the pair stays '
      'for both', () async {
    final pair = await linked();
    expect((await anna.turn(isOn: false)).status, 200);
    final before = await server.dump();

    for (final (type, payload) in [
      ('invitePartner', {'login': 'boris'}),
      ('answerInvitation', {'pairId': pair, 'accept': true}),
      ('breakPair', {'pairId': pair}),
      ('setDefaultShares', {'pairId': pair, 'shares': _equal}),
    ]) {
      expect(
        await anna.command(type, payload),
        isError(422, 'moduleDisabled', {'module': 'sharedExpenses'}),
        reason: type,
      );
    }
    expect(await server.dump(), before);

    // It is off only for her, and what he does arrives.
    await boris.send('setDefaultShares', {
      'pairId': pair,
      'shares': _percent(30),
    });
    expect((await anna.turn(isOn: true)).status, 200);
    expect(
      (await anna.pairs()).single,
      allOf(
        containsPair('status', 'active'),
        containsPair('default_shares', _percent(70)),
      ),
    );
  });

  test('S-23f: an invitation waits for one whose module is off', () async {
    await boris.turn(isOn: false);
    final pair = await anna.invited('boris');

    // It is shown to him already.
    expect(
      (await boris.pairs()).single,
      allOf(
        containsPair('id', pair),
        containsPair('partner', 'anna'),
        containsPair('status', 'invited'),
        containsPair('is_inviter', false),
      ),
    );
    expect(
      await boris.answer(pair, accept: true),
      isError(422, 'moduleDisabled'),
    );
    await boris.turn(isOn: true);
    expect((await boris.answer(pair, accept: true)).status, 200);
  });

  test('the primary currency cannot change with a pair, can with an '
      'invitation, and accepting it is rejected then', () async {
    final pair = await anna.invited('boris');
    expect((await boris.useCurrency('CZK')).status, 200);

    expect(await boris.answer(pair, accept: true), _refused('currency'));
    expect((await boris.pairs()).single, containsPair('status', 'invited'));

    // Both have another one meanwhile: it is the common one.
    expect((await anna.useCurrency('CZK')).status, 200);
    expect((await boris.answer(pair, accept: true)).status, 200);
    expect((await anna.pairs()).single, containsPair('currency', 'CZK'));

    final refused = isError(422, 'invalidPayload', {
      'field': 'payload.primaryCurrency',
    });
    for (final member in [anna, boris]) {
      expect(await member.useCurrency('EUR'), refused);
      expect((await member.useCurrency('CZK')).status, 200);
    }

    await anna.send('breakPair', {'pairId': pair});
    for (final member in [anna, boris]) {
      expect(await member.useCurrency('EUR'), refused);
    }
  });

  test(
    'an acceptance waits for what the other one does at that moment',
    () async {
      final pair = await anna.invited('boris');

      final reply = await server.overtake(
        () => boris.answer(pair, accept: true),
        ["UPDATE users SET primary_currency = 'CZK' WHERE login = 'anna'"],
        hold: _lockOf('anna'),
      );

      expect(reply, _refused('currency'));
    },
  );

  group('the deletion of an account', () {
    test('leaves the ledger to the other one, to read only', () async {
      final pair = await linked();
      final chris = _Member(server, 'chris');
      await chris.start();
      await chris.answer(await anna.invited('chris'), accept: false);
      final asked = await anna.invited('chris');
      final since = {
        for (final one in [boris, chris]) one: (await one.sync()).rev,
      };

      expect((await server.deleteMe(anna.token, _password)).status, 204);

      final left = await boris.onlyChangeSince(since[boris]!);
      expect(left.row, {
        'id': pair,
        'partner': null,
        'status': 'broken',
        'is_inviter': false,
        'invited_at': '2026-12-24T00:00:00.000Z',
        'currency': 'EUR',
        'default_shares': _equal,
      });
      // Nobody is there to wait for the answer.
      final gone = await chris.onlyChangeSince(since[chris]!);
      expect((gone.id, gone.op), (asked, ChangeOp.delete));
      expect(await chris.pairs(), isEmpty);
      expect(await server.dump(), isNot(contains('anna')));

      // Somebody else with the same login is another person.
      await server.createUser('anna', _password);
      expect((await boris.pairs()).single, containsPair('partner', null));
      expect(
        await boris.command('setDefaultShares', {
          'pairId': pair,
          'shares': _equal,
        }),
        isError(422, 'pairBroken'),
      );

      // The last one takes the ledger along.
      expect((await server.deleteMe(boris.token, _password)).status, 204);
      expect(await server.rows('SELECT 1 FROM pairs'), isEmpty);
    });

    test('wakes the devices of the other one', () async {
      await linked();
      final since = (await boris.sync()).rev;
      final waiting = server.sync(boris.token, since: since, wait: 25);

      await server.deleteMe(anna.token, _password);

      final reply = await waiting.timeout(const Duration(seconds: 10));
      expect(SyncBatch.fromJson(reply.json).changes, hasLength(1));
    });

    test('waits for what the other one does at that moment', () async {
      await linked();

      final reply = await server.overtake(
        () => server.deleteMe(anna.token, _password),
        const [],
        hold: _lockOf('boris'),
      );

      expect(reply.status, 204);
    });

    test('waits also for one whose invitation comes at that moment', () async {
      late Future<Reply> reply;

      await server.db.transaction((ofAnna) async {
        await ofAnna.execute(_lockOf('anna'));

        // She invites him, he has read already that he has no pair.
        await server.db.transaction((invitation) async {
          await invitation.execute(_lockOf('boris'));
          reply = server.deleteMe(boris.token, _password);
          await waitForLock(server.db);
          await invitation.execute(
            "INSERT INTO pairs (id, user_a, user_b, status, invited_by, "
            "invited_at) SELECT '$_nobody', a.id, b.id, 'invited', a.id, now() "
            "FROM users a, users b WHERE a.login = 'anna' "
            "AND b.login = 'boris'",
          );
        });
        await _waitForLockOf(server, 'anna');
      });

      expect((await reply).status, 204);
      expect(await server.rows('SELECT 1 FROM pairs'), isEmpty);
      expect(
        (await anna.sync()).changes.map((change) => change.op),
        contains(ChangeOp.delete),
      );
    });

    test('of both at once', () async {
      await linked();

      final replies = await Future.wait([
        for (final member in [anna, boris])
          server.deleteMe(member.token, _password),
      ]);

      expect([for (final reply in replies) reply.status], [204, 204]);
      expect(await server.rows('SELECT 1 FROM pairs'), isEmpty);
    });
  });

  test('the export contains the pair', () async {
    final pair = await linked();

    for (final (member, partner) in [(anna, 'boris'), (boris, 'anna')]) {
      final reply = await server.request(
        'GET',
        '/v1/export',
        token: member.token,
      );
      expect(reply.json!['pairs'], [
        allOf(containsPair('id', pair), containsPair('partner', partner)),
      ]);
    }
  });
}
