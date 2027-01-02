import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        OrderingTerm,
        QueryExecutor,
        QueryInterceptor,
        TableInfo,
        Value;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../../packages/vektor_sync/test/support/commands.dart';
import '../../../packages/vektor_sync/test/support/replica_store_contract.dart';

const _anna = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _boris = '9b2d7c1a-6e5f-4a3b-8c9d-1e2f3a4b5c6d';

void main() {
  late FakeClock clock;
  late Directory directory;
  late File file;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 12, 24));
    directory = Directory.systemTemp.createTempSync('local_db_test');
    file = File(p.join(directory.path, 'vektor.sqlite'));
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Future<LocalDb> load(LocalDb db) async {
    addTearDown(db.close);
    await db.load();

    return db;
  }

  Future<LocalDb> openFile() => load(LocalDb(NativeDatabase(file), clock));

  Future<Map<String, Object?>?> readRow(
    LocalDb db,
    String entity,
    String id,
  ) async {
    final TableInfo<ReplicaTable, ReplicaRow> table = switch (entity) {
      'users' => db.users,
      'sessions' => db.sessions,
      _ => throw ArgumentError.value(entity),
    };
    final query = db.select(table)..where((row) => row.id.equals(id));

    return switch (await query.getSingleOrNull()) {
      ReplicaRow(:final json) => jsonDecode(json) as Map<String, Object?>,
      null => null,
    };
  }

  /// Every entry in the order of creation, with the failed ones.
  Future<List<OutboxEntry>> readOutbox(LocalDb db) async {
    final query = db.select(db.outbox)
      ..orderBy([(row) => OrderingTerm(expression: row.seq)]);

    return [
      for (final row in await query.get())
        OutboxEntry(
          CommandCodec.decode(jsonDecode(row.command)),
          failure: switch (row.failure) {
            null => null,
            final failure => _readFailure(jsonDecode(failure)),
          },
        ),
    ];
  }

  Future<List<CommandId>> pendingIds(LocalDb db) async => [
    for (final entry in await db.pending()) entry.command.id,
  ];

  SyncBatch users(int rev, Map<String, String> languages) => SyncBatch(
    rev: rev,
    changes: [
      for (final MapEntry(key: id, value: language) in languages.entries)
        Change(
          entity: 'users',
          id: id,
          op: ChangeOp.upsert,
          row: {'login': id, 'language': language},
        ),
    ],
    hasMore: false,
  );

  SyncBatch templates(int rev, Set<String> ids, {bool hasMore = false}) =>
      SyncBatch(
        rev: rev,
        changes: [
          for (final id in ids)
            Change(
              entity: 'templates',
              id: id,
              op: ChangeOp.upsert,
              row: {'id': id},
            ),
        ],
        hasMore: hasMore,
      );

  group('samples of a template', () {
    test('stay in their order, each once, instead of the old ones', () async {
      final db = await openFile();
      await db.saveSamples(_anna, ['old']);
      await db.saveSamples(_boris, ['other']);

      await db.saveSamples(_anna, ['second', 'first', 'second']);

      expect(await db.samplesOf(_anna), ['second', 'first']);
      expect(await db.samplesOf(_boris), ['other']);
    });

    test('go with their template', () async {
      final db = await openFile();
      await db.applyBatch(templates(7, {_anna, _boris}));
      await db.saveSamples(_anna, ['a']);
      await db.saveSamples(_boris, ['b']);

      await db.applyBatch(
        const SyncBatch(
          rev: 8,
          changes: [
            Change(entity: 'templates', id: _anna, op: ChangeOp.delete),
          ],
          hasMore: false,
        ),
      );

      expect(await db.samplesOf(_anna), isEmpty);
      expect(await db.samplesOf(_boris), ['b']);
    });

    test('wait for the end of a full load', () async {
      final db = await openFile();
      await db.applyBatch(templates(7, {_anna, _boris}));
      await db.saveSamples(_boris, ['b']);
      await db.close();
      // As after an update of the app.
      sqlite3.open(file.path)
        ..execute('UPDATE sync_state SET rev = 0')
        ..close();

      final again = await openFile();
      await again.applyBatch(templates(5, {_anna}, hasMore: true));
      expect(await again.samplesOf(_boris), ['b']);
      await again.applyBatch(templates(7, {_boris}));

      expect(await again.samplesOf(_boris), ['b']);
    });

    test('are deleted at a sign-out', () async {
      final db = await openFile();
      await db.saveSamples(_anna, ['a']);

      await db.wipe();

      expect(file.readAsStringSync(encoding: latin1), isNot(contains('_anna')));
      final rows = sqlite3.open(file.path)..select('SELECT 1');
      expect(rows.select('SELECT * FROM template_samples'), isEmpty);
      rows.close();
    });
  });

  group('contract', () {
    testReplicaStore((clock) async {
      final db = await load(LocalDb(NativeDatabase.memory(), clock));

      return (
        db,
        (String entity, String id) => readRow(db, entity, id),
        () => readOutbox(db),
      );
    });
  });

  test('keeps the rows of a shared ledger', () async {
    final db = await openFile();
    await db.applyBatch(
      SyncBatch(
        rev: 3,
        changes: [
          for (final entity in [
            'shared_expenses',
            'settlements',
            'shared_history',
          ])
            Change(
              entity: entity,
              id: _anna,
              op: ChangeOp.upsert,
              row: {'id': _anna, 'pair_id': _boris},
            ),
        ],
        hasMore: false,
      ),
    );

    final tables = <TableInfo<ReplicaTable, ReplicaRow>>[
      db.sharedExpenses,
      db.settlements,
      db.sharedHistory,
    ];

    for (final table in tables) {
      expect((await db.select(table).getSingle()).id, _anna);
    }
  });

  group('outbox', () {
    const refusal = DomainError(DomainErrorCode.invalidPayload, {
      'field': 'payload.timeZone',
    });

    test('a refused command stays with the reason after a restart', () async {
      final db = await openFile();
      await db.enqueue(testCommand(0));
      await db.markFailed(testCommand(0).id, refusal);
      await db.close();

      final entry = (await readOutbox(await openFile())).single;

      expect(
        CommandCodec.encode(entry.command),
        CommandCodec.encode(testCommand(0)),
      );
      expect(entry.failure!.code, refusal.code);
      expect(entry.failure!.params, refusal.params);
    });

    test(
      'a reason of a newer version does not hide what was refused',
      () async {
        final db = await openFile();
        for (var i = 0; i < 2; i++) {
          await db.enqueue(testCommand(i));
          await db.markFailed(testCommand(i).id, refusal);
        }
        await db.customStatement(
          "UPDATE outbox SET failure = '{\"code\": \"flewToMoon\", "
          "\"params\": {}}' WHERE seq = (SELECT min(seq) FROM outbox)",
        );

        final [unknown, known] = await db.watchRefused().first;

        expect(unknown.command.id, testCommand(0).id);
        expect(unknown.failure, isNull);
        expect(known.failure!.code, refusal.code);
      },
    );

    test('a refused command that is recorded again is not sent', () async {
      final db = await openFile();
      await db.enqueue(testCommand(0));
      await db.markFailed(testCommand(0).id, refusal);

      await db.enqueue(testCommand(0));

      expect(await db.pending(), isEmpty);
      expect((await readOutbox(db)).single.failure!.code, refusal.code);
    });

    test(
      'an entry that cannot be read stays and does not stop the others',
      () async {
        final db = await openFile();
        await db.enqueue(testCommand(0));

        for (final (id, command) in [
          ('newer', '{"id": "$_anna", "type": "flyToMoon", "payload": {}}'),
          ('broken', '{"id": '),
        ]) {
          await db
              .into(db.outbox)
              .insert(OutboxCompanion.insert(commandId: id, command: command));
        }

        await db.enqueue(testCommand(1));

        expect(await pendingIds(db), [testCommand(0).id, testCommand(1).id]);
        expect(await db.select(db.outbox).get(), hasLength(4));
      },
    );
  });

  group('feed', () {
    FeedView feed(int rev) => FeedView(
      rev: rev,
      computedFor: LocalDate(2026, 12, 24),
      current: const CurrentPeriodView(),
      canSpend: CanSpendView(untilPayout: Money(0, currencies['EUR']!)),
    );
    SyncBatch batch(int rev, FeedView? feed) =>
        SyncBatch(rev: rev, changes: const [], hasMore: false, feed: feed);

    test('is the one of the last batch, also after a restart', () async {
      final db = await openFile();
      await db.applyBatch(batch(1, feed(1)));
      await db.applyBatch(batch(2, feed(2)));
      // Asked for before another tab has moved on.
      await db.applyBatch(batch(1, feed(1)));
      expect((await db.watchFeed().first).feed!['rev'], 2);
      await db.close();

      final again = await openFile();
      expect((await again.watchFeed().first).feed!['rev'], 2);
    });

    test('700, then none, and never the one of an old batch', () async {
      final eur = currencies['EUR']!;
      SyncBatch of700(int rev) => batch(
        rev,
        FeedView(
          rev: rev,
          computedFor: LocalDate(2026, 12, 24),
          current: const CurrentPeriodView(),
          canSpend: CanSpendView(untilPayout: Money(70000, eur)),
        ),
      );
      Object? amountIn(Map<String, Object?>? feed) =>
          feed == null ? null : FeedView.fromJson(feed).canSpend.untilPayout;
      final db = await openFile();
      final other = await openFile();

      await db.applyBatch(of700(3));
      expect(amountIn((await db.watchFeed().first).feed), Money(70000, eur));
      await db.applyBatch(batch(4, null));
      expect((await db.watchFeed().first).feed, isNull);
      expect(db.rev, 4);

      // Another tab has asked for it before.
      await other.applyBatch(of700(3));
      expect((await other.watchFeed().first).feed, isNull);
      expect(other.rev, 4);
      await db.applyBatch(of700(5));
      await other.applyBatch(batch(4, null));
      expect(
        amountIn((await (await openFile()).watchFeed().first).feed),
        Money(70000, eur),
      );
      await db.applyBatch(batch(6, null));
      await db.close();
      expect((await (await openFile()).watchFeed().first).feed, isNull);
    });

    test('is gone when the server has none', () async {
      final db = await openFile();
      await db.applyBatch(batch(1, feed(1)));

      await db.applyBatch(batch(2, null));

      expect((await db.watchFeed().first).feed, isNull);
    });
  });

  group('unsent records', () {
    final eur = currencies['EUR']!;
    SyncBatch batch(int rev) => SyncBatch(
      rev: rev,
      changes: const [],
      hasMore: false,
      feed: FeedView(
        rev: rev,
        computedFor: LocalDate(2026, 12, 24),
        current: const CurrentPeriodView(),
        canSpend: CanSpendView(untilPayout: Money(70000, eur)),
      ),
    );
    // The rev of the feed, then the ids of the records.
    List<Object?> read(CachedFeed shown) => [
      shown.feed?['rev'],
      for (final command in shown.unsent) command.id,
    ];
    final first = testCommand(0).id;
    final second = testCommand(1).id;

    test('come with the feed until it has them', () async {
      final db = await openFile();
      await db.applyBatch(batch(3));
      final seen = <List<Object?>>[];
      final subscription = db.watchFeed().map(read).listen(seen.add);
      await db.enqueue(testCommand(0));
      await db.enqueue(testCommand(1));
      expect(read(await db.watchFeed().first), [3, first, second]);

      await db.markSent(first, 5);
      expect(await pendingIds(db), [second]);
      expect(await db.countUnsent(), 1);
      // Something else has changed on the server before it.
      await db.applyBatch(batch(4));
      expect(read(await db.watchFeed().first), [4, first, second]);
      await db.applyBatch(batch(6));
      expect(read(await db.watchFeed().first), [6, second]);

      await pumpEventQueue();
      await subscription.cancel();
      // Never twice and never missing in between.
      for (final shown in seen.skipWhile((shown) => !shown.contains(first))) {
        final rev = shown.first! as int;
        expect(shown.contains(first), rev < 5, reason: '$seen');
      }
    });

    test('are gone at once when the replica was faster', () async {
      final db = await openFile();
      await db.enqueue(testCommand(0));
      await db.applyBatch(batch(5));

      await db.markSent(first, 5);

      expect((await db.watchFeed().first).unsent, isEmpty);
      expect(await db.select(db.outbox).get(), isEmpty);
    });

    test('are there after a restart, a refused one is not', () async {
      final db = await openFile();
      await db.applyBatch(batch(1));
      await db.enqueue(testCommand(0));
      await db.enqueue(testCommand(1));
      await db.markSent(first, 5);
      await db.markFailed(
        second,
        const DomainError(DomainErrorCode.futureDate),
      );
      await db.close();

      final again = await openFile();
      expect(read(await again.watchFeed().first), [1, first]);
      expect(await again.pending(), isEmpty);
    });
  });

  group('a caught notification', () {
    test('is saved with its command, or neither is', () async {
      final db = await openFile();
      await db.saveOriginal(original('a', clock.now()), testCommand(0));

      // The same one again, with another id.
      await expectLater(
        db.saveOriginal(
          original('a', clock.now(), ref: _boris),
          testCommand(1),
        ),
        throwsA(anything),
      );

      expect(await pendingIds(db), [testCommand(0).id]);
      expect(await db.watchOriginals(from: clock.now()).first, hasLength(1));
    });

    test('leaves nothing on the disk when it is too old', () async {
      final db = await openFile();
      final now = clock.now();
      final day = now.subtract(const Duration(days: 90));
      await db.saveOriginal(original('fresh', day), testCommand(0));
      await db.saveOriginal(
        original(
          'secret text',
          day.subtract(const Duration(milliseconds: 1)),
          ref: _boris,
        ),
        testCommand(1),
      );

      await db.purgeOriginals(from: day, until: now);

      final kept = await db.watchOriginals(from: DateTime.utc(2000)).first;
      expect([for (final one in kept) one.text], ['fresh']);
      expect(
        latin1.decode(file.readAsBytesSync()),
        isNot(contains('secret text')),
      );
    });

    test(
      'that is not kept is only counted, for as long as the others',
      () async {
        final db = await openFile();
        final today = LocalDate(2026, 12, 24);
        for (final (key, day, package) in [
          ('a', today, 'com.bank'),
          ('b', today, 'com.bank'),
          // Comes again.
          ('b', today, 'com.bank'),
          ('c', LocalDate(2026, 9, 24), 'com.bank'),
          ('a', today, 'com.shop'),
        ]) {
          await db.saveDropped(
            original('secret text', clock.now(), package: package, key: key),
            day,
          );
        }

        await db.purgeOriginals(
          from: DateTime.utc(2026, 9, 25),
          until: DateTime.utc(2027),
        );

        final counts = db.watchDroppedCounts();
        expect(await counts.first, {'com.bank': 2, 'com.shop': 1});
        expect(
          latin1.decode(file.readAsBytesSync()),
          isNot(contains('secret text')),
        );
      },
    );

    test('goes with a sign-out', () async {
      final db = await openFile();
      await db.saveOriginal(original('a', clock.now()), testCommand(0));

      await db.wipe();

      final rows = sqlite3.open(file.path)..select('SELECT 1');
      expect(rows.select('SELECT * FROM original_notifications'), isEmpty);
      rows.close();
    });
  });

  test('the account of the last entry is kept', () async {
    final db = await openFile();
    expect(await db.watchLastAccount().first, isNull);

    await db.saveLastAccount(_boris);
    await db.saveLastAccount(_anna);
    await db.close();

    expect(await (await openFile()).watchLastAccount().first, _anna);
  });

  group('upgrade', () {
    Future<void> fill() async {
      final db = await openFile();
      await db.applyBatch(users(7, {_anna: 'ru'}));
      await db
          .into(db.feedCache)
          .insert(FeedCacheCompanion.insert(json: '{"rev": 7}'));
      await db.enqueue(testCommand(0));
      await db.enqueue(testCommand(1));
      await db.markFailed(
        testCommand(1).id,
        const DomainError(DomainErrorCode.futureDate),
      );
      await db.close();
    }

    Future<void> expectUpgraded(LocalDb db) async {
      expect(db.rev, 0);
      // To be seen and used also before the first connection.
      expect(await readRow(db, 'users', _anna), containsPair('language', 'ru'));
      expect((await db.watchFeed().first).feed, {'rev': 7});
      expect(await pendingIds(db), [testCommand(0).id]);
      expect(await db.select(db.outbox).get(), hasLength(2));
      expect(db.lastSyncAt, clock.now());
    }

    test('keeps the outbox and loads the replica again', () async {
      await fill();

      final db = await load(_NextVersion(NativeDatabase(file), clock));

      await expectUpgraded(db);
      // All that the server has: the others were deleted meanwhile.
      await db.applyBatch(users(8, {_boris: 'en'}));
      expect(await readRow(db, 'users', _anna), isNull);
      expect(await readRow(db, 'users', _boris), isNotNull);
      expect(db.rev, 8);
      await db.applyBatch(users(9, {_anna: 'en'}));
      expect(await readRow(db, 'users', _boris), isNotNull);
    });

    test('from the version without the owner', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE data_owner')
        ..execute('PRAGMA user_version = 17')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      // The replica still has the row of its user.
      expect(await db.claim('somebody else'), isFalse);
      expect(await pendingIds(db), [testCommand(0).id]);
      expect(await db.claim(_anna), isTrue);
    });

    for (final version in [3, 4, 5]) {
      test(
        'from $version keeps what is sent and not in the feed yet',
        () async {
          await fill();
          sqlite3.open(file.path)
            ..execute('UPDATE outbox SET sent_rev = 9 WHERE failure IS NULL')
            ..execute('PRAGMA user_version = $version')
            ..close();

          final db = await openFile();

          // It is counted once: in the outbox until the feed has it.
          expect(await pendingIds(db), isEmpty);
          expect((await db.watchFeed().first).unsent, hasLength(1));
          await db.applyBatch(users(9, {_anna: 'ru'}));
          expect((await db.watchFeed().first).unsent, isEmpty);
        },
      );
    }

    test('from the first version adds the accounts', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE accounts')
        ..execute('ALTER TABLE outbox DROP COLUMN sent_rev')
        ..execute('PRAGMA user_version = 1')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      expect(await db.select(db.accounts).get(), isEmpty);
      await db.markSent(testCommand(0).id, 9);
      expect(await pendingIds(db), isEmpty);
    });

    test('after an older version that has kept the new columns', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('PRAGMA user_version = 2')
        ..close();

      await expectUpgraded(await openFile());
    });

    test('from the version without the plan', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE plan_versions')
        ..execute('PRAGMA user_version = 3')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      final [refused] = await db.watchRefused().first;
      expect(refused.command.id, testCommand(1).id);
      expect(refused.failure!.code, DomainErrorCode.futureDate);
      expect(await db.select(db.planVersions).get(), isEmpty);
    });

    test('from the version without the reserve and the periods', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE IF EXISTS reserve_entries')
        ..execute('DROP TABLE IF EXISTS periods')
        ..execute('PRAGMA user_version = 5')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      final [refused] = await db.watchRefused().first;
      expect(refused.command.id, testCommand(1).id);
      expect(await db.select(db.reserveEntries).get(), isEmpty);
      await db.applyBatch(
        const SyncBatch(
          rev: 7,
          changes: [
            Change(
              entity: 'reserve_entries',
              id: _anna,
              op: ChangeOp.upsert,
              row: {'id': _anna},
            ),
            Change(
              entity: 'periods',
              id: _boris,
              op: ChangeOp.upsert,
              row: {'id': _boris},
            ),
          ],
          hasMore: false,
        ),
      );
      expect(await db.select(db.reserveEntries).get(), hasLength(1));
      expect(await db.select(db.periods).get(), hasLength(1));
    });

    test('from the version without the payouts and the marks', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE IF EXISTS payouts')
        ..execute('DROP TABLE IF EXISTS item_marks')
        ..execute('PRAGMA user_version = 9')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      await db.applyBatch(
        const SyncBatch(
          rev: 7,
          changes: [
            Change(
              entity: 'payouts',
              id: _anna,
              op: ChangeOp.upsert,
              row: {'id': _anna},
            ),
            Change(
              entity: 'item_marks',
              id: _boris,
              op: ChangeOp.upsert,
              row: {'id': _boris},
            ),
          ],
          hasMore: false,
        ),
      );
      expect(await db.select(db.payouts).get(), hasLength(1));
      expect(await db.select(db.itemMarks).get(), hasLength(1));
    });

    test('from the version without the transfer rules', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE IF EXISTS transfer_rules')
        ..execute('PRAGMA user_version = 8')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      await db.applyBatch(
        const SyncBatch(
          rev: 7,
          changes: [
            Change(
              entity: 'transfer_rules',
              id: _anna,
              op: ChangeOp.upsert,
              row: {'id': _anna},
            ),
          ],
          hasMore: false,
        ),
      );
      expect(await db.select(db.transferRules).get(), hasLength(1));
    });

    // 7 is v0.6.0, 10 is v0.7.0.
    const paidOut = ['payouts', 'item_marks'];
    const ofTemplates = [
      'templates',
      'notification_sources',
      'template_samples',
    ];
    for (final (version, missing) in [
      (
        7,
        [
          'transfers',
          'savings_events',
          'transfer_rules',
          ...paidOut,
          ...ofTemplates,
        ],
      ),
      (9, [...paidOut, ...ofTemplates]),
      (10, ofTemplates),
      (11, <String>[]),
    ]) {
      test('from version $version, without the deviations', () async {
        await fill();
        final old = sqlite3.open(file.path);
        for (final table in [...missing, 'deviations']) {
          old.execute('DROP TABLE $table');
        }
        old
          ..execute('PRAGMA user_version = $version')
          ..close();

        final db = await openFile();

        await expectUpgraded(db);
        await db.applyBatch(templates(7, {_anna}));
        expect(await db.select(db.templates).get(), hasLength(1));
        await db.saveSamples(_anna, ['Purchase 5.00']);
        expect(await db.samplesOf(_anna), ['Purchase 5.00']);
        await db.applyBatch(
          const SyncBatch(
            rev: 8,
            changes: [
              Change(
                entity: 'deviations',
                id: _boris,
                op: ChangeOp.upsert,
                row: {'id': _boris},
              ),
            ],
            hasMore: false,
          ),
        );
        expect(await db.select(db.deviations).get(), hasLength(1));
        for (final table in db.allTables) {
          await db.customSelect('SELECT * FROM ${table.actualTableName}').get();
        }
      });
    }

    test('from v0.9.0, whose transactions do not say whose record it is, all '
        'of them are read again', () async {
      await fill();
      final old = sqlite3.open(file.path)
        ..execute("INSERT INTO transactions VALUES ('$_boris', '{}')");
      for (final table in [
        'counterparties',
        'debt_records',
        'exchanges',
        'pairs',
        'shared_expenses',
        'settlements',
        'shared_history',
        'data_owner',
      ]) {
        old.execute('DROP TABLE $table');
      }
      old
        ..execute('PRAGMA user_version = 16')
        ..close();

      final upgraded = await openFile();

      await expectUpgraded(upgraded);
      await upgraded.applyBatch(
        const SyncBatch(
          rev: 7,
          changes: [
            Change(
              entity: 'transactions',
              id: _boris,
              op: ChangeOp.upsert,
              row: {'id': _boris, 'is_record_author': true},
            ),
          ],
          hasMore: false,
        ),
      );
      final [row] = await upgraded.select(upgraded.transactions).get();
      expect(jsonDecode(row.json), containsPair('is_record_author', true));
      for (final table in upgraded.allTables) {
        await upgraded
            .customSelect('SELECT * FROM ${table.actualTableName}')
            .get();
      }
    });

    test('from the version without the exchanges', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE exchanges')
        ..execute('PRAGMA user_version = 19')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      expect(await db.select(db.exchanges).get(), isEmpty);
    });

    test('from the version without the pairs', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE pairs')
        ..execute('PRAGMA user_version = 20')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      expect(await db.select(db.pairs).get(), isEmpty);
    });

    test('from the version without the shared ledgers', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE shared_expenses')
        ..execute('DROP TABLE settlements')
        ..execute('DROP TABLE shared_history')
        ..execute('PRAGMA user_version = 21')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      expect(await db.select(db.sharedExpenses).get(), isEmpty);
      expect(await db.select(db.settlements).get(), isEmpty);
      expect(await db.select(db.sharedHistory).get(), isEmpty);
    });

    test('from the version without the scenarios', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE scenarios')
        ..execute('PRAGMA user_version = 22')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      await db.applyBatch(
        const SyncBatch(
          rev: 7,
          changes: [
            Change(
              entity: 'scenarios',
              id: _anna,
              op: ChangeOp.upsert,
              row: {'id': _anna},
            ),
          ],
          hasMore: false,
        ),
      );
      expect((await db.select(db.scenarios).getSingle()).id, _anna);
    });

    test('from the version without the transactions', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE IF EXISTS transactions')
        ..execute('DROP TABLE IF EXISTS transaction_history')
        ..execute('PRAGMA user_version = 4')
        ..close();

      final db = await openFile();

      // At rev 0 the next sync brings every row, also one from long ago.
      await expectUpgraded(db);
      final [refused] = await db.watchRefused().first;
      expect(refused.command.id, testCommand(1).id);
      await db.applyBatch(
        const SyncBatch(
          rev: 7,
          changes: [
            Change(
              entity: 'transactions',
              id: _anna,
              op: ChangeOp.upsert,
              row: {'id': _anna},
            ),
            Change(
              entity: 'transaction_history',
              id: _boris,
              op: ChangeOp.upsert,
              row: {'id': _boris},
            ),
          ],
          hasMore: false,
        ),
      );
      expect(await db.select(db.transactions).get(), hasLength(1));
      expect(await db.select(db.transactionHistory).get(), hasLength(1));
    });

    for (final (name, isReadable) in [
      ('a feed that the old version could not read', false),
      ('a feed that the old version has read', true),
    ]) {
      test('shows $name, before the first connection', () async {
        final feed = FeedView(
          rev: 7,
          computedFor: LocalDate(2026, 12, 24),
          current: const CurrentPeriodView(),
          canSpend: CanSpendView(untilPayout: Money(70000, currencies['EUR']!)),
        );
        final old = await openFile();
        await old.applyBatch(
          SyncBatch(
            rev: 7,
            changes: const [],
            hasMore: false,
            feed: isReadable ? feed : null,
            // The versions before it have saved only what they have read.
            feedJson: isReadable ? null : {...feed.toJson(), 'news': 1},
          ),
        );
        await old.close();

        final db = await load(_NextVersion(NativeDatabase(file), clock));

        final saved = (await db.watchFeed().first).feed;
        expect(db.rev, 0);
        expect(FeedView.fromJson(saved).canSpend.untilPayout.minor, 70000);
      });
    }

    for (final (version, tables) in [
      (5, ['review_items', 'reserve_entries', 'periods']),
      (6, ['review_items']),
    ]) {
      test('from version $version, without the review queue', () async {
        await fill();
        final raw = sqlite3.open(file.path);

        for (final table in tables) {
          raw.execute('DROP TABLE IF EXISTS $table');
        }

        raw
          ..execute('PRAGMA user_version = $version')
          ..close();

        final db = await openFile();

        // At rev 0 the next sync brings the queue.
        await expectUpgraded(db);
        final [refused] = await db.watchRefused().first;
        expect(refused.command.id, testCommand(1).id);
        expect(
          await db.customSelect('SELECT * FROM review_items').get(),
          isEmpty,
        );
      });
    }

    test('adds a replica table that was not there', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE sessions')
        ..close();

      final db = await load(_NextVersion(NativeDatabase(file), clock));

      await expectUpgraded(db);
      expect(await db.select(db.sessions).get(), isEmpty);
    });

    /// A text that waits on the device, the server does not have it.
    Future<void> catchText() async {
      final db = await openFile();
      await db.saveOriginal(original('a', clock.now()), testCommand(0));
      await db.close();
    }

    test('from the version without the debts', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE counterparties')
        ..execute('DROP TABLE debt_records')
        ..execute('PRAGMA user_version = 18')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      expect(await db.select(db.counterparties).get(), isEmpty);
      expect(await db.select(db.debtRecords).get(), isEmpty);
    });

    test('from the version without the imports', () async {
      await fill();
      await catchText();
      sqlite3.open(file.path)
        ..execute('DROP TABLE imports')
        ..execute('PRAGMA user_version = 14')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      expect(await db.select(db.imports).get(), isEmpty);
      expect(await db.watchOriginals(from: clock.now()).first, hasLength(1));
    });

    test('from the version without the notifications', () async {
      await fill();
      sqlite3.open(file.path)
        ..execute('DROP TABLE original_notifications')
        ..execute('DROP TABLE dropped_notifications')
        ..execute('PRAGMA user_version = 12')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      await db.saveOriginal(original('a', clock.now()), testCommand(2));
      expect(await db.watchOriginals(from: clock.now()).first, hasLength(1));
      expect(await pendingIds(db), [testCommand(0).id, testCommand(2).id]);
    });

    for (final (version, hasColumn) in [
      (13, false),
      (14, false),
      (15, false),
      (15, true),
    ]) {
      test('from version $version without the summaries of groups '
          '(the column is there: $hasColumn)', () async {
        await fill();
        final before = await openFile();
        await before.saveOriginal(original('a', clock.now()), testCommand(2));
        await before.close();
        final raw = sqlite3.open(file.path)
          ..execute('PRAGMA user_version = $version');
        if (!hasColumn) {
          raw.execute('ALTER TABLE original_notifications DROP is_summary');
        }
        raw.close();

        final db = await openFile();

        final [old] = await db.watchOriginals(from: clock.now()).first;
        expect((old.text, old.isSummary), ('a', null));
        await db.saveOriginal(
          original(
            'b',
            clock.now(),
            ref: testCommand(3).id.value,
            isSummary: true,
          ),
          testCommand(3),
        );
        expect(
          (await db.watchOriginals(from: clock.now()).first).map(
            (original) => (original.text, original.isSummary),
          ),
          unorderedEquals([('a', null), ('b', true)]),
        );
      });
    }

    test('from the version that only counted the dropped texts', () async {
      await fill();
      await catchText();
      sqlite3.open(file.path)
        ..execute('DROP TABLE imports')
        ..execute('DROP TABLE dropped_notifications')
        ..execute(
          'CREATE TABLE dropped_texts (package TEXT, day TEXT, count INTEGER)',
        )
        ..execute('PRAGMA user_version = 13')
        ..close();

      final db = await openFile();

      await expectUpgraded(db);
      expect(await db.select(db.imports).get(), isEmpty);
      expect(await db.watchOriginals(from: clock.now()).first, hasLength(1));
      await db.saveDropped(original('a', clock.now()), LocalDate(2026, 12, 24));
      expect(await db.watchDroppedCounts().first, hasLength(1));
      expect(
        await db
            .customSelect(
              "SELECT 1 FROM sqlite_master WHERE name LIKE 'dropped_t%'",
            )
            .get(),
        isEmpty,
      );
    });

    test('that fails in the middle loses nothing and is repeated', () async {
      await fill();
      // Something the migration trips over after it has dropped tables.
      sqlite3.open(file.path)
        ..execute('ALTER TABLE sync_state RENAME TO hidden')
        ..execute('CREATE VIEW sync_state AS SELECT * FROM hidden')
        ..close();
      final broken = _NextVersion(NativeDatabase(file), clock);
      await expectLater(broken.load(), throwsA(anything));
      await broken.close();

      final raw = sqlite3.open(file.path);
      expect(raw.select('SELECT * FROM users'), hasLength(1));
      expect(raw.select('SELECT * FROM feed_cache'), hasLength(1));
      expect(raw.select('SELECT * FROM outbox'), hasLength(2));
      raw
        ..execute('DROP VIEW sync_state')
        ..execute('ALTER TABLE hidden RENAME TO sync_state')
        ..close();

      await expectUpgraded(
        await load(_NextVersion(NativeDatabase(file), clock)),
      );
    });

    test('back to an older version keeps the outbox too', () async {
      await fill();
      await (await load(_NextVersion(NativeDatabase(file), clock))).close();

      await expectUpgraded(await openFile());
    });
  });

  test('every user on every server has an own file', () async {
    PathProviderPlatform.instance = _SupportDirectory(directory.path);
    final server = ServerUrl.parse('https://vektor.example.org');

    for (final (serverUrl, login) in [
      (server, 'anna'),
      (server, 'Anna'),
      (ServerUrl.parse('https://vektor.example.com'), 'anna'),
    ]) {
      final db = await LocalDb.open(serverUrl, login, clock);
      expect(db.rev, 0);
      await db.applyBatch(users(1, {_anna: 'ru'}));
      await db.close();
    }

    final names = [for (final f in directory.listSync()) p.basename(f.path)];
    expect(names, hasLength(3));
    expect(names, everyElement(matches(r'^[0-9a-f]{64}\.sqlite$')));

    final db = await LocalDb.open(server, 'anna', clock);
    expect(db.rev, 1);
    await db.wipe();
    expect(directory.listSync(), hasLength(2));
  });

  test('test_token_not_in_localdb', () async {
    PathProviderPlatform.instance = _SupportDirectory(directory.path);
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      {},
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final prefs = await SessionPrefs.open(SeededRandomSource(1));
    final server = ServerUrl.parse('https://vektor.example.org');
    await prefs.saveSession(
      serverUrl: server,
      userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
      login: 'anna',
      token: 'secret-token',
    );

    final db = await LocalDb.open(prefs.serverUrl!, prefs.login!, clock);
    await db.applyBatch(users(1, {_anna: 'ru'}));
    await db.enqueue(testCommand(0));
    await db.close();

    final content = [
      for (final file in directory.listSync().cast<File>())
        latin1.decode(file.readAsBytesSync()),
    ].join();
    expect(content, contains(testCommand(0).id.value));
    expect(content, isNot(contains('secret-token')));
  });

  test('a row with an unknown value stays and is not shown', () async {
    final db = await openFile();
    final languages = db.watchRows(
      db.users,
      (row) => Language.values.firstWhere(
        (language) => language.name == row['language'],
        orElse: () => throw DomainError.invalidPayload('language'),
      ),
    );

    await db.applyBatch(users(1, {_anna: 'ru', _boris: 'pl'}));
    // The type of a newer server.
    await db.applyBatch(
      const SyncBatch(
        rev: 2,
        changes: [
          Change(
            entity: 'sessions',
            id: _anna,
            op: ChangeOp.upsert,
            row: {'type': 'rocket', 'fuel': 1},
          ),
          Change(
            entity: 'sessions',
            id: _boris,
            op: ChangeOp.upsert,
            row: {
              'type': 'peopleLine',
              'amount': {'minor': 100, 'currency': 'EUR'},
            },
          ),
        ],
        hasMore: false,
      ),
    );
    final items = db.watchRows(db.sessions, PlanItemData.fromJson);

    expect(await languages.first, [Language.ru]);
    expect(await readRow(db, 'users', _boris), containsPair('language', 'pl'));
    expect(await items.first, [isA<PeopleLine>()]);
    expect(await readRow(db, 'sessions', _anna), {'type': 'rocket', 'fuel': 1});
  });

  test('watchFeed is one stream with the cached feed', () async {
    final db = await openFile();
    expect(db.watchFeed(), same(db.watchFeed()));
    expect((await db.watchFeed().first).feed, isNull);

    final feeds = expectLater(
      db.watchFeed().map((shown) => shown.feed),
      emitsInOrder([
        null,
        {'rev': 1},
        null,
      ]),
    );
    await pumpEventQueue();
    final cache = db.into(db.feedCache);
    await cache.insert(FeedCacheCompanion.insert(json: '{"rev": 1}'));
    expect((await db.watchFeed().first).feed, {'rev': 1});
    await cache.insertOnConflictUpdate(
      FeedCacheCompanion.insert(id: const Value(1), json: '{"rev"'),
    );
    await feeds;
  });

  group('two tabs', () {
    late LocalDb first;
    late LocalDb second;

    setUp(() async {
      first = await openFile();
      second = await openFile();
      await first.applyBatch(users(5, {_anna: 'ru'}));
      // The first request of the second tab started at 0.
      await second.applyBatch(users(5, {_anna: 'ru'}));
    });

    test('an old batch does not move the database back', () async {
      await first.applyBatch(users(7, {_anna: 'en'}));

      await second.applyBatch(users(6, {_anna: 'ru'}));

      expect(second.rev, 7);
      expect(
        await readRow(second, 'users', _anna),
        containsPair('language', 'en'),
      );
      expect((await openFile()).rev, 7);
    });

    test(
      'a database emptied by the other tab is loaded from the start',
      () async {
        await load(_NextVersion(NativeDatabase(file), clock));

        // Holds only what has changed after 5.
        await second.applyBatch(users(6, {_boris: 'ru'}));

        expect(second.rev, 0);
        expect(await readRow(second, 'users', _boris), isNull);

        await second.applyBatch(users(6, {_anna: 'ru', _boris: 'ru'}));
        expect(second.rev, 6);
        expect(await readRow(second, 'users', _anna), isNotNull);
      },
    );
  });

  group('wipe', () {
    test('leaves nothing on the disk', () async {
      final db = await load(
        LocalDb(NativeDatabase(file), clock, deleteFile: file.delete),
      );
      await db.applyBatch(users(1, {_anna: 'ru'}));
      await db.enqueue(testCommand(0));

      await db.wipe();

      expect(directory.listSync(), isEmpty);
      expect(db.rev, 0);
      expect(db.lastSyncAt, isNull);
      await db.wipe();
    });

    test('after going back to an older version leaves nothing too', () async {
      await (await openFile()).close();
      sqlite3.open(file.path)
        ..execute('PRAGMA user_version = 2')
        ..execute('CREATE TABLE "original ""notes" (text TEXT)')
        ..execute("""INSERT INTO "original ""notes" VALUES ('paid 30')""")
        ..close();

      await (await openFile()).wipe();

      expect(latin1.decode(file.readAsBytesSync()), isNot(contains('paid 30')));
    });

    // VACUUM needs free space on the disk.
    test('deletes the file also when it cannot be compacted', () async {
      final db = await load(
        LocalDb(
          NativeDatabase(file).interceptWith(_NoVacuum()),
          clock,
          deleteFile: file.delete,
        ),
      );
      await db.applyBatch(users(1, {_anna: 'ru'}));

      await db.wipe();

      expect(directory.listSync(), isEmpty);
    });

    test(
      'fails when the file cannot be compacted, and is repeatable',
      () async {
        final vacuum = _NoVacuum();
        final database = NativeDatabase(file).interceptWith(vacuum);
        final db = await load(LocalDb(database, clock));
        await db.applyBatch(users(1, {_anna: 'ru'}));
        await expectLater(db.wipe(), throwsA(isA<FileSystemException>()));

        vacuum.isFull = false;
        await db.wipe();

        expect(latin1.decode(file.readAsBytesSync()), isNot(contains(_anna)));
      },
    );

    test(
      'that can neither compact nor delete the file is repeatable',
      () async {
        var isLocked = true;
        final db = await load(
          LocalDb(
            NativeDatabase(file).interceptWith(_NoVacuum()),
            clock,
            deleteFile: () async {
              if (isLocked) throw const FileSystemException('locked');
              await file.delete();
            },
          ),
        );
        await db.applyBatch(users(1, {_anna: 'ru'}));
        await expectLater(db.wipe(), throwsA(isA<FileSystemException>()));

        isLocked = false;
        await db.wipe();

        expect(directory.listSync(), isEmpty);
      },
    );

    test('that cannot delete the file has emptied it', () async {
      final db = await load(
        LocalDb(
          NativeDatabase(file),
          clock,
          deleteFile: () => throw const FileSystemException('locked'),
        ),
      );
      await db.applyBatch(users(1, {_anna: 'ru'}));
      await db.enqueue(testCommand(0));

      await db.wipe();

      final content = latin1.decode(file.readAsBytesSync());
      expect(content, isNot(contains(_anna)));
      expect(content, isNot(contains(testCommand(0).id.value)));
      final next = await openFile();
      expect(next.rev, 0);
      expect(await next.pending(), isEmpty);
    });

    test('all or nothing', () async {
      final db = await openFile();
      await db.applyBatch(users(1, {_anna: 'ru'}));
      await db.enqueue(testCommand(0));
      await db.customStatement(
        'CREATE TRIGGER refuse BEFORE DELETE ON outbox '
        "BEGIN SELECT RAISE(ABORT, 'refused'); END",
      );

      await expectLater(db.wipe(), throwsA(anything));

      expect(db.rev, 1);
      expect(await readRow(db, 'users', _anna), isNotNull);
      expect(await pendingIds(db), [testCommand(0).id]);

      await db.customStatement('DROP TRIGGER refuse');
      await db.wipe();
      expect(await openFile().then(pendingIds), isEmpty);
    });
  });
}

OriginalNotification original(
  String text,
  DateTime postedAt, {
  String ref = _anna,
  String package = 'com.bank',
  String key = 'key',
  bool? isSummary,
}) => OriginalNotification(
  sourceRef: ref,
  package: package,
  key: key,
  text: text,
  postedAt: postedAt,
  isRecognized: false,
  isSummary: isSummary,
);

DomainError _readFailure(Object? json) => switch (json) {
  {'code': final String code, 'params': final Map<String, Object?> params} =>
    DomainError(DomainErrorCode.values.byName(code), params),
  _ => throw FormatException('$json'),
};

class _NextVersion extends LocalDb {
  _NextVersion(super.e, super._clock);

  @override
  int get schemaVersion => super.schemaVersion + 1;
}

/// A disk that is too full for `VACUUM`.
class _NoVacuum extends QueryInterceptor {
  var isFull = true;

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    final fails = isFull && statement == 'VACUUM';

    return fails
        ? throw const FileSystemException('full')
        : super.runCustom(executor, statement, args);
  }
}

class _SupportDirectory extends PathProviderPlatform {
  _SupportDirectory(this._path);

  final String _path;

  @override
  Future<String?> getApplicationSupportPath() async => _path;
}
