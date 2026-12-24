import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'commands.dart';

/// Reads the replicated row of an entity.
typedef ReadRow = Future<Map<String, Object?>?> Function(
  String entity,
  String id,
);

/// Reads every entry of the outbox in the order of creation, the failed ones
/// too.
typedef ReadOutbox = Future<List<OutboxEntry>> Function();

const _anna = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _phone = '9b2d7c1a-6e5f-4a3b-8c9d-1e2f3a4b5c6d';

/// What every [ReplicaStore] does. [open] makes an empty one.
void testReplicaStore(
  Future<(ReplicaStore, ReadRow, ReadOutbox)> Function(Clock clock) open,
) {
  late FakeClock clock;
  late ReplicaStore store;
  late ReadRow row;
  late ReadOutbox outbox;

  setUp(() async {
    clock = FakeClock(DateTime.utc(2026, 12, 24));
    (store, row, outbox) = await open(clock);
  });

  Change upsert(String entity, String id, Map<String, Object?>? row) =>
      Change(entity: entity, id: id, op: ChangeOp.upsert, row: row);

  Change user(String language) =>
      upsert('users', _anna, {'login': 'anna', 'language': language});

  Future<List<CommandId>> pendingIds() async => [
    for (final entry in await store.pending()) entry.command.id,
  ];

  test('a new store is empty', () async {
    expect(store.rev, 0);
    expect(store.lastSyncAt, isNull);
    expect(await store.pending(), isEmpty);
  });

  test('applyBatch applies the changes in their order', () async {
    final session = upsert('sessions', _phone, {'id': _phone});
    await store.applyBatch(
      SyncBatch(
        rev: 3,
        changes: [user('ru'), session, user('en')],
        hasMore: false,
      ),
    );

    expect(await row('users', _anna), containsPair('language', 'en'));
    expect(await row('sessions', _phone), isNotNull);
    expect(store.rev, 3);

    await store.applyBatch(
      const SyncBatch(
        rev: 4,
        changes: [Change(entity: 'sessions', id: _phone, op: ChangeOp.delete)],
        hasMore: false,
      ),
    );

    expect(await row('sessions', _phone), isNull);
    expect(await row('users', _anna), isNotNull);
    expect(store.rev, 4);
  });

  test('applyBatch applies all or nothing', () async {
    final start = clock.now();
    await store.applyBatch(
      SyncBatch(rev: 1, changes: [user('ru')], hasMore: false),
    );
    clock.advance(const Duration(hours: 1));

    await expectLater(
      store.applyBatch(
        SyncBatch(
          rev: 3,
          changes: [user('en'), upsert('sessions', _phone, null)],
          hasMore: false,
        ),
      ),
      throwsA(anything),
    );

    expect(await row('users', _anna), containsPair('language', 'ru'));
    expect(store.rev, 1);
    expect(store.lastSyncAt, start);
  });

  test('a batch without changes moves only lastSyncAt', () async {
    await store.applyBatch(
      SyncBatch(rev: 1, changes: [user('ru')], hasMore: false),
    );
    clock.advance(const Duration(minutes: 5));

    await store.applyBatch(
      const SyncBatch(rev: 1, changes: [], hasMore: false),
    );

    expect(store.lastSyncAt, clock.now());
    expect(store.rev, 1);
    expect(await row('users', _anna), isNotNull);
  });

  test('an entity of a newer server does not stop the others', () async {
    await store.applyBatch(
      SyncBatch(
        rev: 2,
        changes: [
          upsert('rockets', _phone, {'fuel': 1}),
          user('ru'),
        ],
        hasMore: false,
      ),
    );

    expect(await row('users', _anna), isNotNull);
    expect(store.rev, 2);
  });

  test('the outbox keeps the order of creation', () async {
    final commands = [for (var i = 0; i < 5; i++) testCommand(i)];

    for (final command in [...commands, commands.first]) {
      await store.enqueue(command);
    }

    expect(await pendingIds(), [for (final command in commands) command.id]);
    expect(
      CommandCodec.encode((await store.pending()).first.command),
      CommandCodec.encode(commands.first),
    );
  });

  test('a sent, failed or discarded command is not sent again', () async {
    final [sent, failed, discarded, waiting] = [
      for (var i = 0; i < 4; i++) testCommand(i),
    ];

    for (final command in [sent, failed, discarded, waiting]) {
      await store.enqueue(command);
    }

    await store.markSent(sent.id, 1);
    await store.markFailed(
      failed.id,
      const DomainError(DomainErrorCode.futureDate),
    );
    await store.discard(discarded.id);
    // Another flush of the same outbox has sent it too.
    await store.markSent(sent.id, 1);

    expect(await pendingIds(), [waiting.id]);
  });

  test('a failed command stays with its reason', () async {
    await store.enqueue(testCommand(0));
    await store.enqueue(testCommand(1));
    await store.markFailed(
      testCommand(0).id,
      DomainError.invalidPayload('payload.timeZone'),
    );

    // The same record again, for example a second tap.
    await store.enqueue(testCommand(0));

    final [failed, waiting] = await outbox();
    expect(
      CommandCodec.encode(failed.command),
      CommandCodec.encode(testCommand(0)),
    );
    expect(failed.failure!.code, DomainErrorCode.invalidPayload);
    expect(failed.failure!.params, {'field': 'payload.timeZone'});
    expect(waiting.failure, isNull);
    expect(await pendingIds(), [testCommand(1).id]);

    await store.discard(testCommand(0).id);
    expect((await outbox()).single.command.id, testCommand(1).id);
  });

  test('applyBatch leaves the outbox alone', () async {
    await store.enqueue(testCommand(0));

    await store.applyBatch(
      SyncBatch(rev: 1, changes: [user('ru')], hasMore: false),
    );

    expect(await pendingIds(), [testCommand(0).id]);
  });
}
