import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/testing.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'support/commands.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _second = Duration(seconds: 1);

final _applied = http.Response('{"rev": 1, "result": null}', 200);
final _down = http.Response('', 503);

http.Response _refusal(int status, String code) => http.Response(
  jsonEncode({'code': code, 'params': <String, Object?>{}}),
  status,
);

/// The page of a rev with [language] of the user or the name of a session.
http.Response _page(
  int rev, {
  String? language,
  String? device,
  bool hasMore = false,
}) => http.Response(
  jsonEncode({
    'rev': rev,
    'changes': [
      if (language != null)
        {
          'entity': 'users',
          'id': _id,
          'op': 'upsert',
          'row': {'language': language},
        },
      if (device != null)
        {
          'entity': 'sessions',
          'id': _id,
          'op': 'upsert',
          'row': {'device_name': device},
        },
    ],
    'hasMore': hasMore,
  }),
  200,
);

/// The time of a [FakeAsync], so timers and the clock move together.
class _AsyncClock implements Clock {
  _AsyncClock(this._async);

  final FakeAsync _async;

  @override
  DateTime now() => DateTime.utc(2026, 12, 24, 12).add(_async.elapsed);
}

/// A store on a disk: it takes time and can fail.
class _DiskStore extends MemoryReplicaStore {
  _DiskStore(super._clock);

  Duration? readTime;
  Duration? writeTime;
  Exception? readError;

  void Function(String what)? onChange;

  /// The feed of every batch.
  final feeds = <FeedView?>[];

  @override
  Future<void> applyBatch(SyncBatch batch) async {
    feeds.add(batch.feed);
    onChange?.call('batch ${batch.rev}');
    await super.applyBatch(batch);
  }

  @override
  Future<void> enqueue(Command command) async {
    if (writeTime case final time?) await Future<void>.delayed(time);
    await super.enqueue(command);
  }

  @override
  Future<void> markSent(CommandId id, int rev) async {
    onChange?.call('sent at $rev');
    await super.markSent(id, rev);
  }

  @override
  Future<List<OutboxEntry>> pending() async {
    if (readError case final error?) throw error;
    // Old already when it is returned.
    final entries = await super.pending();
    if (readTime case final time?) await Future<void>.delayed(time);

    return entries;
  }
}

/// An engine and the server it talks to, in the time of a [FakeAsync].
class _Harness {
  _Harness(this.async);

  final FakeAsync async;

  /// The time and the id of every command that was sent.
  final commands = <(int seconds, String id)>[];

  /// The time and the query of every sync request.
  final syncs = <(int seconds, String query)>[];
  final statuses = <bool>[];
  var wipes = 0;

  /// The answers, by default a success and a sync that never ends.
  FutureOr<http.Response> Function() onCommand = () => _applied;
  FutureOr<http.Response> Function() onSync = _never;

  static Future<http.Response> _never() => Completer<http.Response>().future;

  final errors = <Object>[];

  /// Given to `onFlushed`.
  final reports = <FlushReport>[];

  /// Given to `onSent`: the id of the command and the result.
  final answers = <(String, Object?)>[];
  Future<void> Function() onWipe = () async {};

  late final store = _DiskStore(_AsyncClock(async));
  late final engine = SyncEngine(
    api: ApiClient(
      Uri.parse('https://vektor.example'),
      MockClient((request) async {
        final seconds = async.elapsed.inSeconds;

        if (request.url.path == '/v1/commands') {
          final body = jsonDecode(request.body) as Map<String, Object?>;
          commands.add((seconds, body['id']! as String));

          return onCommand();
        }

        final query = request.url.queryParameters;
        syncs.add((seconds, '${query['since']}/${query['wait']}'));

        return onSync();
      }),
      token: 'token',
    ),
    store: store,
    clock: _AsyncClock(async),
    onWipe: () {
      wipes++;

      return onWipe();
    },
    onError: (error, _) => errors.add(error),
    onFlushed: reports.add,
    onSent: (command, result) => answers.add(('${command.id}', result.result)),
  );

  List<int> get commandTimes => [for (final (seconds, _) in commands) seconds];
  List<int> get syncTimes => [for (final (seconds, _) in syncs) seconds];

  /// Runs what can go on without waiting and returns the result of [future].
  T settle<T>(Future<T> future) {
    late T result;
    unawaited(future.then((value) => result = value));
    async.flushMicrotasks();

    return result;
  }

  void enqueue(int count) {
    for (var i = 0; i < count; i++) {
      settle(store.enqueue(testCommand(i)));
    }
  }

  /// Answers the syncs from [answers] in turn, then never.
  void answerSyncs(List<FutureOr<http.Response> Function()> answers) {
    final left = [...answers];
    onSync = () => left.isEmpty ? _never() : left.removeAt(0)();
  }
}

/// An answer that comes after [delay].
Future<http.Response> Function() _after(Duration delay, http.Response answer) =>
    () => Future.delayed(delay, () => answer);

void _test(String name, void Function(_Harness h) body) =>
    test(name, () => fakeAsync((async) => body(_Harness(async))));

void main() {
  final ids = [for (var i = 0; i < 4; i++) testCommand(i).id.value];

  group('flush', () {
    _test('sends the outbox in order, one at a time', (h) {
      h
        ..enqueue(3)
        ..onCommand = _after(_second, _applied);
      late FlushReport report;
      unawaited(h.engine.flush().then((value) => report = value));

      h.async.elapse(const Duration(seconds: 3));

      expect(h.commands, [(0, ids[0]), (1, ids[1]), (2, ids[2])]);
      expect(h.store.outbox, isEmpty);
      expect((report.sent, report.failed), (3, 0));
      expect(report.wasLongOffline, isFalse);
    });

    _test('retries the same command after 2, 4, ... 60 s', (h) {
      h
        ..enqueue(2)
        ..onCommand = () => _down;
      unawaited(h.engine.flush());

      h.async.elapse(const Duration(seconds: 200));

      expect(h.commandTimes, [0, 2, 6, 14, 30, 62, 122, 182]);
      expect({for (final (_, id) in h.commands) id}, {ids[0]});
      expect(h.store.outbox, hasLength(2));

      // A success starts the delays again.
      h.commands.clear();
      final answers = [_applied, _down, _applied];
      h.onCommand = () => answers.removeAt(0);
      h.async.elapse(const Duration(seconds: 60));

      expect(h.commands, [(242, ids[0]), (242, ids[1]), (244, ids[1])]);
      expect(h.store.outbox, isEmpty);
    });

    for (final (name, answer) in <(String, FutureOr<http.Response> Function())>[
      ('503', () => _down),
      ('a lost connection', () => throw http.ClientException('reset')),
      ('a page of another server', () => http.Response('<html>', 200)),
      ('401 of a proxy', () => http.Response('', 401)),
      ('429 without JSON', () => http.Response('', 429)),
      ('429 loginBusy', () => _refusal(429, 'loginBusy')),
      ('429 loginLocked', () => _refusal(429, 'loginLocked')),
    ]) {
      _test('$name keeps the record and tries again', (h) {
        h
          ..enqueue(1)
          ..onCommand = answer;
        unawaited(h.engine.flush());

        h.async.elapse(_second);
        expect(h.store.outbox.single.failure, isNull);
        expect(h.wipes, 0);

        h.onCommand = () => _applied;
        h.async.elapse(_second);
        expect(h.commands, [(0, ids[0]), (2, ids[0])]);
        expect(h.store.outbox, isEmpty);
      });
    }

    _test('a request without an answer keeps the record', (h) {
      h
        ..enqueue(1)
        ..onCommand = _Harness._never;
      unawaited(h.engine.flush());

      h.async.elapse(const Duration(seconds: 32));

      expect(h.commands, [(0, ids[0]), (32, ids[0])]);
      expect(h.store.outbox.single.failure, isNull);
    });

    for (final (status, code) in [
      (401, 'sessionExpired'),
      (403, 'passwordChangeRequired'),
    ]) {
      _test('$code stops it and keeps the records', (h) {
        h
          ..enqueue(2)
          ..onCommand = () => _refusal(status, code);

        final report = h.settle(h.engine.flush());
        h.async.elapse(const Duration(minutes: 5));

        expect((report.sent, report.failed), (0, 0));
        expect(h.commands, hasLength(1));
        expect(h.store.outbox.map((entry) => entry.failure), [null, null]);
        expect(h.wipes, 0);

        // After the sign-in.
        h.onCommand = () => _applied;
        expect(h.settle(h.engine.flush()).sent, 2);
      });
    }

    _test('422 marks the record failed and goes on', (h) {
      h.enqueue(3);
      final answers = [_applied, _refusal(422, 'futureDate'), _applied];
      h.onCommand = () => answers.removeAt(0);

      final report = h.settle(h.engine.flush());

      expect((report.sent, report.failed), (2, 1));
      expect(h.store.outbox.single.command.id.value, ids[1]);
      expect(h.store.outbox.single.failure!.code, DomainErrorCode.futureDate);

      // It is not sent again.
      expect(h.settle(h.engine.flush()).sent, 0);
      expect(h.commands, hasLength(3));
    });

    _test('a second flush joins the first', (h) {
      h
        ..enqueue(2)
        ..onCommand = _after(_second, _applied);
      final reports = <FlushReport>[];
      unawaited(h.engine.flush().then(reports.add));
      unawaited(h.engine.flush().then(reports.add));

      h.async.elapse(const Duration(seconds: 5));

      expect(h.commandTimes, [0, 1]);
      expect(reports, hasLength(2));
      expect(reports.first, same(reports.last));
    });

    _test('record during a flush is sent by it', (h) {
      h.onCommand = _after(_second, _applied);

      // The second comes while the first is sent, the third just after.
      h.settle(h.engine.record(testCommand(0)));
      h.settle(h.engine.record(testCommand(1)));
      h.async.elapse(const Duration(seconds: 2));
      h.settle(h.engine.record(testCommand(2)));
      h.async.elapse(_second);

      expect(h.commands, [(0, ids[0]), (1, ids[1]), (2, ids[2])]);
      expect(h.store.outbox, isEmpty);
    });

    _test('no record is left behind at the end of a flush', (h) {
      // The second record comes in every microtask after the first is answered.
      for (var steps = 0; steps < 100; steps++) {
        h.onCommand = () {
          h.onCommand = () => _applied;
          var later = Future<void>.value();

          for (var i = 0; i < steps; i++) {
            later = later.then((_) {});
          }

          unawaited(
            later.then((_) => h.engine.record(testCommand(2 * steps + 1))),
          );

          return _applied;
        };
        unawaited(h.engine.record(testCommand(2 * steps)));
        h.async.elapse(_second);

        expect(h.store.outbox, isEmpty, reason: '$steps');
      }
    });

    _test('no record is left behind while the outbox is read', (h) {
      h.store.readTime = _second;
      unawaited(h.engine.record(testCommand(0)));
      // The first is sent, and the outbox is read again.
      h.async.elapse(const Duration(milliseconds: 1500));
      expect(h.store.outbox, isEmpty);

      unawaited(h.engine.record(testCommand(1)));
      h.async.elapse(const Duration(seconds: 5));

      expect(h.store.outbox, isEmpty);
    });

    _test('record without a connection returns at once', (h) {
      h.onCommand = () => _down;

      h.settle(h.engine.record(testCommand(0)));

      expect(h.store.outbox, hasLength(1));
    });

    _test('stop ends a pause at once and keeps the records', (h) {
      h
        ..enqueue(2)
        ..onCommand = () => _down;
      late FlushReport report;
      unawaited(h.engine.flush().then((value) => report = value));
      h.async.elapse(_second);

      h.settle(h.engine.stop().then((_) => 0));

      expect(report.sent, 0);
      expect(h.async.pendingTimers, isEmpty);
      expect(h.store.outbox, hasLength(2));

      h.onCommand = () => _applied;
      expect(h.settle(h.engine.flush()).sent, 2);
    });

    _test('stop leaves the rest of the outbox', (h) {
      h
        ..enqueue(3)
        ..onCommand = _after(_second, _applied);
      unawaited(h.engine.flush());
      h.async.flushMicrotasks();
      unawaited(h.engine.stop());

      h.async.elapse(const Duration(minutes: 1));

      expect(h.commands, [(0, ids[0])]);
      expect(h.store.outbox.map((entry) => entry.command.id.value), [
        ids[1],
        ids[2],
      ]);
    });

    _test('a refused record starts the delays again', (h) {
      h.enqueue(2);
      final answers = [
        _down,
        _down,
        _refusal(422, 'futureDate'),
        _down,
        _applied,
      ];
      h.onCommand = () => answers.removeAt(0);
      unawaited(h.engine.flush());

      h.async.elapse(const Duration(minutes: 1));

      expect(h.commandTimes, [0, 2, 6, 6, 8]);
    });

    _test('413 marks the record failed and goes on', (h) {
      h.enqueue(2);
      final answers = [http.Response('', 413), _applied];
      h.onCommand = () => answers.removeAt(0);

      final report = h.settle(h.engine.flush());

      expect((report.sent, report.failed), (1, 1));
      expect(h.store.outbox.single.command.id.value, ids[0]);
      expect(
        h.store.outbox.single.failure!.code,
        DomainErrorCode.invalidPayload,
      );
    });

    _test('goes on at once when run reaches the server again', (h) {
      h
        ..onCommand = (() => _down)
        ..onSync = () => _down;
      unawaited(h.engine.record(testCommand(0)));
      h.async.elapse(const Duration(seconds: 40));
      expect(h.commandTimes, [0, 2, 6, 14, 30]);

      // The next one of the outbox itself would come at 62 s.
      unawaited(h.engine.run());
      h
        ..answerSyncs([() => _page(0)])
        ..onCommand = () => _applied;
      h.async.elapse(_second);

      expect(h.commandTimes.skip(5), [40]);
      expect(h.store.outbox, isEmpty);
    });

    _test('a record or an early answer does not cut the pause', (h) {
      h
        ..onCommand = (() => _down)
        ..onSync = () => _page(0);
      unawaited(h.engine.run());
      h.async.elapse(_second);

      for (var i = 0; i < 10; i++) {
        h.settle(h.engine.record(testCommand(i)));
        h.async.elapse(_second);
      }

      expect(h.commandTimes, [1, 3, 7]);
      expect(h.syncTimes, hasLength(greaterThan(5)));
    });

    _test('an error of the store in a flush of record goes to onError', (h) {
      final error = Exception('disk');
      h.store.readError = error;

      h.settle(h.engine.record(testCommand(0)));

      expect(h.errors, [error]);
      expect(h.store.outbox, hasLength(1));

      // A flush of the caller reports only to the caller.
      expect(h.engine.flush(), throwsA(error));
      h.async.flushMicrotasks();
      expect(h.errors, [error]);

      h.store.readError = null;
      expect(h.settle(h.engine.flush()).sent, 1);
    });

    _test('records that join a flush of record report its error once', (h) {
      h.onCommand = _after(_second, _applied);
      h.settle(h.engine.record(testCommand(0)).then((_) => 0));
      h.settle(h.engine.record(testCommand(1)).then((_) => 0));
      h.store.readError = Exception('disk');

      h.async.elapse(const Duration(seconds: 5));

      expect(h.errors, hasLength(1));
    });

    _test('stop during a record leaves it in the outbox', (h) {
      h.store.writeTime = _second;
      unawaited(h.engine.record(testCommand(0)));
      h.async.flushMicrotasks();
      var hasStopped = false;
      unawaited(h.engine.stop().then((_) => hasStopped = true));

      h.async.elapse(const Duration(minutes: 1));

      expect(hasStopped, isTrue);
      expect(h.commands, isEmpty);
      expect(h.store.outbox, hasLength(1));

      expect(h.settle(h.engine.flush()).sent, 1);
    });

    _test('stop lets the command that is being sent finish', (h) {
      h
        ..enqueue(2)
        ..onCommand = _after(_second, _applied);
      unawaited(h.engine.flush());
      h.async.flushMicrotasks();
      var hasStopped = false;
      unawaited(h.engine.stop().then((_) => hasStopped = true));
      h.async.flushMicrotasks();
      expect(hasStopped, isFalse);

      // The next flush does not run next to the old one.
      unawaited(h.engine.flush());
      h.async.elapse(const Duration(seconds: 5));

      expect(hasStopped, isTrue);
      expect(h.commands, [(0, ids[0]), (1, ids[1])]);
      expect(h.store.outbox, isEmpty);
    });

    _test('the report of a flush of record goes to onFlushed', (h) {
      h
        ..enqueue(1)
        ..onCommand = _after(_second, _applied);
      unawaited(h.engine.record(testCommand(1)));
      h.async.elapse(_second);
      expect(h.reports, isEmpty);

      h.async.elapse(_second);

      expect(h.reports.single.sent, 2);
    });

    _test('the results of the applied commands go to onSent once, also of one '
        'that ends after a stop', (h) {
      final replies = [
        http.Response('{"rev": 1, "result": 1}', 200),
        _refusal(422, 'zeroAmount'),
        http.Response('{"rev": 2, "result": 2}', 200),
      ];
      h
        ..enqueue(3)
        ..onCommand = () async => replies.removeAt(0);
      h.settle(h.engine.flush());

      expect(h.answers, [
        ('${testCommand(0).id}', 1),
        ('${testCommand(2).id}', 2),
      ]);

      h.onCommand = _after(
        _second,
        http.Response('{"rev": 3, "result": 3}', 200),
      );
      unawaited(h.engine.record(testCommand(3)));
      h.async.flushMicrotasks();
      unawaited(h.engine.stop());
      h.async.elapse(_second);

      expect(h.answers.last, ('${testCommand(3).id}', 3));
    });

    _test('the report of a stopped flush does not go to onFlushed', (h) {
      h
        ..enqueue(1)
        ..onCommand = _after(_second, _applied);
      late FlushReport stopped;
      unawaited(h.engine.flush().then((value) => stopped = value));
      h.async.flushMicrotasks();
      unawaited(h.engine.stop());
      h.async.elapse(_second);
      expect(stopped.sent, 1);
      expect(h.reports, isEmpty);

      h.settle(h.engine.flush());

      expect(h.reports, hasLength(1));
    });

    _test('wasLongOffline counts from the sync before the flush', (h) {
      h.settle(
        h.store
            .applyBatch(const SyncBatch(rev: 1, changes: [], hasMore: false))
            .then((_) => 0),
      );
      h.async.elapse(const Duration(days: 30));
      expect(h.settle(h.engine.flush()).wasLongOffline, isFalse);

      h.async.elapse(_second);
      h
        ..enqueue(1)
        ..onCommand = _after(_second, _applied)
        ..answerSyncs([() => _page(1)]);
      late FlushReport report;
      unawaited(h.engine.flush().then((value) => report = value));
      unawaited(h.engine.run());
      h.async.elapse(_second);

      expect(report.wasLongOffline, isTrue);
    });
  });

  group('run', () {
    _test('asks again at once after a batch and at the end of the wait', (h) {
      h.answerSyncs([
        () => _page(1, language: 'ru'),
        _after(const Duration(seconds: 25), _page(1)),
        _after(const Duration(seconds: 10), _page(2, language: 'en')),
      ]);
      unawaited(h.engine.run());

      h.async.elapse(const Duration(seconds: 40));

      expect(h.syncs, [(0, '0/0'), (0, '1/25'), (25, '1/25'), (35, '2/25')]);
      expect(h.store.row('users', _id), {'language': 'en'});
      expect(h.store.rev, 2);
    });

    _test('gives the feed of the last page to the store', (h) {
      h.answerSyncs([
        () => http.Response(
          '{"rev": 1, "changes": [{"entity": "sessions", "id": "$_id", '
          '"op": "delete"}], "hasMore": true}',
          200,
        ),
        () => http.Response(
          '{"rev": 2, "changes": [], "hasMore": false, "feed": {"rev": 2, '
          '"computedFor": "2026-12-24", "current": {}, "canSpend": '
          '{"untilPayout": {"minor": 5, "currency": "EUR"}}}}',
          200,
        ),
      ]);
      unawaited(h.engine.run());
      h.async.flushMicrotasks();

      expect(h.store.feeds.single?.canSpend.untilPayout.minor, 5);
    });

    _test('waits 2 s after an empty answer before the end of the wait', (h) {
      h.answerSyncs([
        () => _page(0),
        _after(const Duration(seconds: 24), _page(0)),
        () => _page(0),
        () => _page(1, language: 'ru'),
      ]);
      unawaited(h.engine.run());

      h.async.elapse(const Duration(seconds: 40));

      expect(h.syncTimes, [0, 0, 26, 28, 28]);
    });

    _test('shows nothing before the last page', (h) {
      h.answerSyncs([
        () => _page(5, language: 'ru', hasMore: true),
        _after(_second, _page(7, language: 'en')),
      ]);
      unawaited(h.engine.run());
      h.async.flushMicrotasks();

      expect(h.syncs, [(0, '0/0'), (0, '5/0')]);
      expect(h.store.rev, 0);
      expect(h.store.row('users', _id), isNull);

      h.async.elapse(_second);
      expect(h.store.rev, 7);
      expect(h.store.row('users', _id), {'language': 'en'});
    });

    _test('a batch waits for the answer to the command being sent', (h) {
      final order = <String>[];
      h.store.onChange = order.add;
      h.enqueue(1);
      h
        ..onCommand = _after(_second * 3, _applied)
        ..answerSyncs([_after(_second, _page(1, language: 'ru'))]);

      unawaited(h.engine.flush());
      unawaited(h.engine.run());
      h.async.elapse(_second * 2);
      // It can have the command in it, and nobody knows yet that it was sent.
      expect(order, isEmpty);

      h.async.elapse(_second * 2);
      expect(order, ['sent at 1', 'batch 1']);
    });

    _test('a batch does not wait for the pause after a failed command', (h) {
      h.enqueue(1);
      h
        ..onCommand = (() => _down)
        ..answerSyncs([_after(_second, _page(1, language: 'ru'))]);

      unawaited(h.engine.flush());
      unawaited(h.engine.run());
      h.async.elapse(_second);

      expect(h.store.rev, 1);
    });

    _test('keeps the changes of every page', (h) {
      h.answerSyncs([
        () => _page(5, language: 'ru', hasMore: true),
        () => _page(6, device: 'Phone', hasMore: true),
        () => _page(7),
      ]);
      unawaited(h.engine.run());
      h.async.flushMicrotasks();

      expect(h.store.rev, 7);
      expect(h.store.row('users', _id), {'language': 'ru'});
      expect(h.store.row('sessions', _id), {'device_name': 'Phone'});
    });

    _test('a page that does not move on is asked for after a pause', (h) {
      h.answerSyncs([
        () => _page(5, language: 'ru', hasMore: true),
        () => _page(5, hasMore: true),
        () => _page(0, hasMore: true),
        () => _page(6, language: 'en'),
      ]);
      unawaited(h.engine.run());

      h.async.elapse(const Duration(seconds: 6));

      expect(h.syncs, [
        (0, '0/0'),
        (0, '5/0'),
        (2, '0/0'),
        (6, '0/0'),
        (6, '6/25'),
      ]);
      expect(h.store.rev, 6);
    });

    _test('a failed page leaves the old data and rev', (h) {
      h.answerSyncs([
        () => _page(1, language: 'ru'),
        () => _page(5, language: 'en', hasMore: true),
        () => _down,
        () => _page(6, language: 'de'),
      ]);
      unawaited(h.engine.run());
      h.async.elapse(_second);

      expect(h.store.rev, 1);
      expect(h.store.row('users', _id), {'language': 'ru'});

      // From the old rev again.
      h.async.elapse(_second);
      expect(h.syncs[3], (2, '1/0'));
      expect(h.store.rev, 6);
    });

    _test('retries after 2, 4, ... 60 s and shows it is offline', (h) {
      h
        ..onSync = (() => _down)
        ..engine.status.listen((status) => h.statuses.add(status.online));
      unawaited(h.engine.run());

      h.async.elapse(const Duration(seconds: 130));
      expect(h.syncTimes, [0, 2, 6, 14, 30, 62, 122]);
      expect({...h.statuses.skip(1)}, {false});

      // The first answer after the break comes without a wait.
      h.answerSyncs([() => _page(0)]);
      h.async.elapse(const Duration(seconds: 60));
      expect(h.syncs.skip(7), [(182, '0/0'), (182, '0/25')]);
      expect(h.statuses.last, isTrue);
    });

    _test('status starts with the current one for every listener', (h) {
      h.answerSyncs([() => _page(0)]);
      final first = <DateTime?>[];
      h.engine.status.listen((status) => first.add(status.dataAsOf));
      h.async.elapse(_second);
      unawaited(h.engine.run());
      h.async.elapse(_second);
      final second = <DateTime?>[];
      h.engine.status.listen((status) => second.add(status.dataAsOf));
      h.async.flushMicrotasks();

      final synced = DateTime.utc(2026, 12, 24, 12, 0, 1);
      expect(first, [null, synced]);
      expect(second, [synced]);
    });

    _test('a second run joins the first', (h) {
      unawaited(h.engine.run());
      unawaited(h.engine.run());
      h.async.flushMicrotasks();

      expect(h.syncs, hasLength(1));
    });

    _test('stop ends the long-poll at once', (h) {
      h.answerSyncs([() => _page(0)]);
      final run = h.engine.run().then((_) => true);
      h.async.elapse(const Duration(seconds: 5));

      h.settle(h.engine.stop().then((_) => 0));

      expect(h.settle(run), isTrue);
      expect(h.async.pendingTimers, isEmpty);

      // It can be started again.
      unawaited(h.engine.run());
      h.async.flushMicrotasks();
      expect(h.syncTimes, [0, 0, 5]);
    });

    _test('checkOnline does not wait for the end of the pause', (h) {
      h.onSync = () => _down;
      unawaited(h.engine.run());
      h.async.elapse(const Duration(seconds: 20));
      final before = h.syncs.length;

      expect(h.settle(h.engine.checkOnline()), isFalse);
      expect(h.syncs, hasLength(before + 1));

      h.answerSyncs([() => _page(1, language: 'ru')]);
      expect(h.settle(h.engine.checkOnline()), isTrue);
      expect(h.syncTimes[before + 1], 20);

      // While the server answers nothing more is sent.
      final after = h.syncs.length;
      expect(h.settle(h.engine.checkOnline()), isTrue);
      expect(h.syncs, hasLength(after));
    });

    _test('checkOnline does not cut off a request that is on its way', (h) {
      final answer = Completer<http.Response>();
      h.answerSyncs([() => _down, () => answer.future]);
      unawaited(h.engine.run());
      h.async.elapse(const Duration(seconds: 5));
      expect(h.syncs, hasLength(2));

      bool? isOnline;
      unawaited(h.engine.checkOnline().then((value) => isOnline = value));
      h.async.elapse(_second);
      expect(isOnline, isNull);
      answer.complete(_page(1, language: 'ru'));
      h.async.elapse(_second);

      expect(isOnline, isTrue);
    });

    _test('checkOnline ends with the sync', (h) {
      h.answerSyncs([() => _down, _Harness._never]);
      unawaited(h.engine.run());
      h.async.elapse(const Duration(seconds: 5));

      final check = h.engine.checkOnline();
      h.settle(h.engine.stop().then((_) => 0));

      expect(h.settle(check), isFalse);
    });

    _test('stop ends a pause at once', (h) {
      h.onSync = () => _down;
      final run = h.engine.run().then((_) => true);
      h.async.elapse(_second);

      h.settle(h.engine.stop().then((_) => 0));

      expect(h.settle(run), isTrue);
      expect(h.async.pendingTimers, isEmpty);
    });

    for (final (status, code) in [
      (401, 'sessionExpired'),
      (403, 'passwordChangeRequired'),
    ]) {
      _test('$code ends it with this error and keeps the data', (h) {
        h
          ..enqueue(1)
          ..answerSyncs([
            () => _page(1, language: 'ru'),
            () => _refusal(status, code),
          ]);
        Object? error;
        unawaited(h.engine.run().catchError((Object e) => error = e));

        h.async.elapse(const Duration(minutes: 1));

        expect(
          error,
          isA<DomainError>().having((e) => e.code.name, 'code', code),
        );
        expect(h.syncs, hasLength(2));
        expect(h.wipes, 0);
        expect(h.store.row('users', _id), isNotNull);
        expect(h.store.outbox, hasLength(1));
      });
    }

    for (final answer in [
      http.Response('', 429),
      _refusal(429, 'loginLocked'),
      http.Response('<html>', 401),
      _refusal(422, 'invalidPayload'),
    ]) {
      _test('${answer.statusCode} "${answer.body}" is tried again', (h) {
        h.answerSyncs([() => answer]);
        unawaited(h.engine.run());

        h.async.elapse(const Duration(seconds: 2));

        expect(h.syncTimes, [0, 2]);
        expect(h.wipes, 0);
      });
    }
  });

  group('sessionTerminated wipes once, after all work has ended', () {
    _test('in run, while a command is being sent', (h) {
      h
        ..enqueue(2)
        ..onCommand = _after(_second, _refusal(401, 'sessionTerminated'))
        ..onSync = () => _refusal(401, 'sessionTerminated');
      unawaited(h.engine.flush());
      unawaited(h.engine.run());

      h.async.flushMicrotasks();
      expect(h.wipes, 0);

      h.async.elapse(const Duration(minutes: 1));
      expect(h.wipes, 1);
      expect(h.commands, hasLength(1));
      expect(h.syncs, hasLength(1));
    });

    _test('in flush, while a sync waits', (h) {
      h
        ..enqueue(1)
        ..onCommand = () => _refusal(401, 'sessionTerminated');
      unawaited(h.engine.run());
      unawaited(h.engine.flush());

      h.async.flushMicrotasks();

      expect(h.wipes, 1);
      expect(h.async.pendingTimers, isEmpty);
    });

    _test('in submit', (h) {
      h.onCommand = () => _refusal(401, 'sessionTerminated');

      expect(
        h.engine.submit(testCommand(0)),
        throwsA(isA<SessionTerminated>()),
      );
      h.async.flushMicrotasks();

      expect(h.wipes, 1);
    });
  });

  group('after sessionTerminated', () {
    void terminate(_Harness h) {
      h.onSync = () => _refusal(401, 'sessionTerminated');
      unawaited(h.engine.run());
      h.async.flushMicrotasks();
    }

    void expectDead(_Harness h) {
      final sent = h.commands.length + h.syncs.length;
      final left = h.store.outbox.length;
      h.onSync = () => _page(1, language: 'ru');

      expect(
        h.engine.record(testCommand(5)),
        throwsA(isA<SessionTerminated>()),
      );
      expect(
        h.engine.submit(testCommand(6)),
        throwsA(isA<SessionTerminated>()),
      );
      expect(h.settle(h.engine.flush()).sent, 0);
      h.settle(h.engine.run().then((_) => 0));
      h.async.elapse(const Duration(minutes: 2));

      expect(h.commands.length + h.syncs.length, sent);
      expect(h.store.outbox, hasLength(left));
      expect(h.store.rev, 0);
    }

    _test('nothing is stored or sent during and after the wipe', (h) {
      final wiped = Completer<void>();
      h
        ..enqueue(1)
        ..onWipe = () => wiped.future;
      terminate(h);
      expect(h.wipes, 1);
      expectDead(h);

      wiped.complete();
      h.async.flushMicrotasks();
      expectDead(h);
      expect(h.wipes, 1);
      expect(h.errors, isEmpty);
    });

    _test('the wipe waits for a record that is being stored', (h) {
      h
        ..store.writeTime = _second
        ..onWipe = () async {
          expect(h.store.outbox, hasLength(1));
        };
      Object? error;
      unawaited(
        h.engine
            .record(testCommand(0))
            .then<void>((_) {}, onError: (Object e) => error = e),
      );
      terminate(h);
      expect(h.wipes, 0);

      h.async.elapse(const Duration(minutes: 1));

      expect(h.wipes, 1);
      expect(h.errors, isEmpty);
      // It was wiped, so it is not reported as stored.
      expect(error, isA<SessionTerminated>());
      expect(h.commands, isEmpty);
    });

    _test('in run and flush at once, a failed wipe is reported once', (h) {
      final terminated = _refusal(401, 'sessionTerminated');
      h
        ..enqueue(1)
        ..onWipe = (() async => throw Exception('disk'))
        ..onCommand = _after(_second, terminated)
        ..onSync = _after(_second, terminated);
      unawaited(h.engine.flush());
      unawaited(h.engine.run());

      h.async.elapse(const Duration(minutes: 1));

      expect(h.commands, hasLength(1));
      expect(h.syncs, hasLength(1));
      expect(h.wipes, 1);
      expect(h.errors, hasLength(1));
    });

    _test('a failed wipe goes to onError and can be repeated', (h) {
      final error = Exception('disk');
      h.onWipe = () async => throw error;
      terminate(h);
      expect(h.errors, [error]);
      expectDead(h);

      expect(h.engine.retryWipe(), throwsA(error));
      h.async.flushMicrotasks();
      expect(h.wipes, 2);

      h.onWipe = () async {};
      h.settle(h.engine.retryWipe().then((_) => 0));
      expect(h.wipes, 3);
      expectDead(h);

      // It has succeeded.
      h.settle(h.engine.retryWipe().then((_) => 0));
      expect(h.wipes, 3);
      expect(h.errors, [error]);
    });

    _test('retryWipe of a live session wipes nothing', (h) {
      h.settle(h.engine.retryWipe().then((_) => 0));

      expect(h.wipes, 0);
    });
  });

  group('a late sessionTerminated after stop does not wipe', () {
    void stop(_Harness h) => h.settle(h.engine.stop().then((_) => 0));
    final terminated = _refusal(401, 'sessionTerminated');

    /// The session has really ended: the next run finds out.
    void expectWipedByRun(_Harness h) {
      expect(h.wipes, 0);

      h.onSync = () => terminated;
      unawaited(h.engine.run());
      h.async.flushMicrotasks();

      expect(h.wipes, 1);
    }

    _test('in submit', (h) {
      h.onCommand = _after(_second, terminated);
      expect(
        h.engine.submit(testCommand(0)),
        throwsA(isA<SessionTerminated>()),
      );
      h.async.flushMicrotasks();
      stop(h);
      h.async.elapse(const Duration(seconds: 2));

      expectWipedByRun(h);
    });

    _test('in flush', (h) {
      h
        ..enqueue(1)
        ..onCommand = _after(_second, terminated);
      unawaited(h.engine.flush());
      h.async.flushMicrotasks();
      unawaited(h.engine.stop());
      h.async.elapse(const Duration(seconds: 2));

      expect(h.store.outbox, hasLength(1));
      expectWipedByRun(h);
    });

    test('in the long-poll', () {
      fakeAsync((async) {
        var wipes = 0;
        final body = StreamController<List<int>>();
        final engine = SyncEngine(
          api: ApiClient(
            Uri.parse('https://vektor.example'),
            MockClient.streaming(
              (_, _) async => http.StreamedResponse(body.stream, 401),
            ),
          ),
          store: MemoryReplicaStore(_AsyncClock(async)),
          clock: _AsyncClock(async),
          onWipe: () async => wipes++,
          onError: (error, _) => fail('$error'),
        );
        unawaited(engine.run());
        async.flushMicrotasks();

        // The whole answer is here, but the engine has not read it yet.
        body.add(terminated.bodyBytes);
        unawaited(body.close());
        scheduleMicrotask(() => unawaited(engine.stop()));
        async.elapse(_second);

        expect(wipes, 0);
      });
    });
  });

  group('submit', () {
    _test('returns the result and passes the outbox by', (h) {
      h.onCommand = () => http.Response('{"rev": 7, "result": "x"}', 200);

      final result = h.settle(h.engine.submit(testCommand(0)));

      expect((result.rev, result.result), (7, 'x'));
      expect(h.store.outbox, isEmpty);
    });

    _test('is sent after a new run, before its first answer', (h) {
      h
        ..onSync = (() => _down)
        ..engine.status.listen((status) => h.statuses.add(status.online));
      unawaited(h.engine.run());
      h.async.flushMicrotasks();
      h.settle(h.engine.stop().then((_) => 0));
      h.onSync = _Harness._never;
      expect(h.statuses, [true, false]);

      // One that joins an offline run does not know more than it.
      h.onSync = () => _down;
      unawaited(h.engine.run());
      h.async.flushMicrotasks();
      unawaited(h.engine.run());
      h.async.flushMicrotasks();
      expect(h.statuses, [true, false, true, false]);

      h.settle(h.engine.stop().then((_) => 0));
      h.onSync = _Harness._never;
      unawaited(h.engine.run());

      expect(h.settle(h.engine.submit(testCommand(0))).rev, 1);
      expect(h.statuses, [true, false, true, false, true]);
    });

    _test('is refused offline without sending', (h) {
      h.onSync = () => _down;
      unawaited(h.engine.run());
      h.async.flushMicrotasks();

      expect(h.engine.submit(testCommand(0)), throwsA(isA<ConnectionNeeded>()));
      h.async.flushMicrotasks();
      expect(h.commands, isEmpty);
      expect(h.store.outbox, isEmpty);

      // Without a run nothing would notice that the server is back.
      h.settle(h.engine.stop().then((_) => 0));
      expect(h.settle(h.engine.submit(testCommand(0))).rev, 1);
    });

    _test('a lost answer is ServerUnavailable, nothing is kept', (h) {
      h.onCommand = () => throw http.ClientException('reset');

      expect(
        h.engine.submit(testCommand(0)),
        throwsA(isA<ServerUnavailable>()),
      );
      h.async.elapse(const Duration(minutes: 1));

      expect(h.commands, hasLength(1));
      expect(h.store.outbox, isEmpty);
    });
  });
}
