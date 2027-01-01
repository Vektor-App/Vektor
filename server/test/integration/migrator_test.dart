import 'dart:io';

import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/change_log.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/migrator.dart';
import 'package:vektor_server/src/store/scoped_db.dart';

import '../support/test_database.dart';

void main() {
  late Db db;
  late Directory directory;
  late StringBuffer output;

  setUp(() async {
    db = Db(testDatabaseUrl());
    addTearDown(db.close);
    await resetDatabase(db);

    output = StringBuffer();
    directory = Directory.systemTemp.createTempSync('vektor_migrations');
    addTearDown(() => directory.deleteSync(recursive: true));
  });

  void write(String name, String sql) =>
      File('${directory.path}/$name').writeAsStringSync(sql);

  Future<void> migrate([Db? other]) => Migrator(
    other ?? db,
    directory,
    Log(FakeClock(DateTime.utc(2026, 12, 24)), output),
  ).run();

  Future<List<Object?>> items() async {
    final rows = await db.transaction(
      (tx) => tx.execute('SELECT name FROM items ORDER BY name'),
    );

    return [for (final row in rows) row.single];
  }

  test('migrations are applied in order and once', () async {
    write('002_second.sql', "INSERT INTO items VALUES ('b');");
    write('001_first.sql', '''
      CREATE TABLE items (name text);
      INSERT INTO items VALUES ('a');
    ''');

    await migrate();
    await migrate();
    expect(await items(), ['a', 'b']);

    write('003_third.sql', "INSERT INTO items VALUES ('c');");
    await migrate();
    expect(await items(), ['a', 'b', 'c']);
  });

  void copy(bool Function(String name) isWanted) {
    for (final file in Directory('migrations').listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (isWanted(name)) file.copySync('${directory.path}/$name');
    }
  }

  test('014: an old difference starts from what was left of it', () async {
    copy((name) => name.compareTo('014') < 0);
    await migrate();
    const user = '00000000-0000-4000-8000-000000000001';
    await db.transaction((tx) async {
      await tx.execute('''
        INSERT INTO users (id, login, password_hash, password_temporary)
        VALUES ('$user', 'anna', '', false)
      ''');
      await tx.execute('''
        INSERT INTO accounts
          (user_id, id, name, type, currency_role, status)
        VALUES ('$user', '$user', 'Card', 'everyday', 'primary', 'active')
      ''');
      for (final (id, amount, kind, remaining) in [
        (1, -30000, 'discrepancy', '-20000'),
        (2, -40000, 'discrepancy', '0'),
        (3, -50000, 'discrepancy', '-50000'),
        (4, -10000, 'everyday', 'NULL'),
      ]) {
        await tx.execute('''
          INSERT INTO transactions (user_id, id, account_id, amount,
            occurred_on, source, status, kind, remaining)
          VALUES ('$user', '00000000-0000-4000-8000-00000000000$id', '$user',
            $amount, '2026-12-24', 'manual', 'posted', '$kind', $remaining)
        ''');
      }
    });

    copy((name) => name.startsWith('014'));
    await migrate();

    final rows = await db.transaction(
      (tx) => tx.execute(
        'SELECT amount, remaining, recorded_rev FROM transactions ORDER BY id',
      ),
    );
    expect(rows, [
      [-20000, -20000, 0],
      [0, 0, 0],
      [-50000, -50000, 0],
      [-10000, null, 0],
    ]);
  });

  test('S-23i: 021: the invitations from before are in the primary currency of '
      'their sender, and every device gets them', () async {
    String id(int n) => '00000000-0000-4000-8000-00000000000$n';
    // The primary currency of each. The third one has another one since.
    const members = [
      (1, 'EUR'),
      (2, 'EUR'),
      (3, 'CZK'),
      (4, 'USD'),
      (5, 'EUR'),
      (6, 'EUR'),
    ];
    // The first one has two invitations that wait and a declined one.
    const pairs = [
      (1, 1, 2, 'invited', 1, 'NULL'),
      (2, 3, 1, 'invited', 3, 'NULL'),
      (3, 1, 4, 'declined', 4, 'NULL'),
      (4, 5, 1, 'active', 5, "'EUR'"),
      (5, 1, 6, 'broken', 1, "'EUR'"),
      (6, 5, 6, 'invited', 6, 'NULL'),
    ];
    Future<List<List<Object?>>> rows(String sql) =>
        db.transaction((tx) => tx.execute(sql));
    Future<List<List<Object?>>> changes() => rows(
      'SELECT user_id::text, entity_id::text, rev FROM change_log '
      'ORDER BY user_id, rev',
    );
    Future<void> invite(
      int pair,
      int from,
      int to,
      String status,
      int by,
      String currency,
    ) => rows('''
      INSERT INTO pairs
        (id, user_a, user_b, status, invited_by, invited_at, currency)
      VALUES ('${id(pair)}', '${id(from)}', '${id(to)}', '$status',
        '${id(by)}', '2026-12-24', $currency)
    ''');

    copy((name) => name.compareTo('021') < 0);
    await migrate();

    for (final (n, currency) in members) {
      await rows('''
        INSERT INTO users (id, login, password_hash, password_temporary,
          primary_currency, rev)
        VALUES ('${id(n)}', 'user$n', '', false, '$currency', 10)
      ''');
    }

    for (final (pair, from, to, status, by, currency) in pairs) {
      await invite(pair, from, to, status, by, currency);

      for (final member in [from, to]) {
        await rows('''
          INSERT INTO change_log (user_id, rev, entity, entity_id, op)
          VALUES ('${id(member)}', $pair, 'pairs', '${id(pair)}', 'upsert')
        ''');
      }
    }

    copy((name) => name.startsWith('021'));
    await migrate();

    expect(
      await rows(
        'SELECT status, currency, invited_by::text FROM pairs '
        'ORDER BY id',
      ),
      [
        ['invited', 'EUR', id(1)],
        ['invited', 'CZK', id(3)],
        ['declined', 'USD', id(4)],
        ['active', 'EUR', id(5)],
        ['broken', 'EUR', id(1)],
        ['invited', 'EUR', id(6)],
      ],
    );
    expect(await changes(), [
      [id(1), id(4), 4],
      [id(1), id(5), 5],
      [id(1), id(1), 11],
      [id(1), id(2), 12],
      [id(1), id(3), 13],
      [id(2), id(1), 11],
      [id(3), id(2), 11],
      [id(4), id(3), 11],
      [id(5), id(4), 4],
      [id(5), id(6), 11],
      [id(6), id(5), 5],
      [id(6), id(6), 11],
    ]);
    expect(await rows('SELECT rev FROM users ORDER BY id'), [
      [13],
      [11],
      [11],
      [11],
      [11],
      [11],
    ]);

    // A device that had everything.
    final batch = await db.transaction(
      (tx) => ChangeLog.since(ScopedDb(tx, UserId(id(1)), ip: null), 10, 100),
    );
    expect(batch.rev, 13);
    expect(
      [for (final change in batch.changes) change.row!['currency']],
      ['EUR', 'CZK', 'USD'],
    );

    // v1.0.0 writes none into an invitation.
    await rows('DELETE FROM pairs');
    await invite(1, 1, 2, 'invited', 1, 'NULL');
    await rows('DELETE FROM pairs');

    for (final (reason, insert) in [
      ('no currency', () => invite(1, 1, 2, 'active', 1, 'NULL')),
      ('no currency', () => invite(1, 1, 2, 'broken', 1, 'NULL')),
      ('with oneself', () => invite(1, 1, 1, 'invited', 1, "'EUR'")),
      ('no such status', () => invite(1, 1, 2, 'lost', 1, "'EUR'")),
      (
        'nobody has invited',
        () => rows('''
          INSERT INTO pairs (id, user_a, user_b, status, invited_at, currency)
          VALUES ('${id(1)}', '${id(1)}', '${id(2)}', 'invited',
            '2026-12-24', 'EUR')
        '''),
      ),
    ]) {
      await expectLater(insert(), throwsA(isA<DbException>()), reason: reason);
    }

    expect(
      await rows(
        'SELECT column_default, is_nullable FROM information_schema.columns '
        "WHERE table_name = 'shared_links' "
        "AND column_name = 'is_other_currency'",
      ),
      [
        ['false', 'NO'],
      ],
    );
  });

  test('two servers that start at once apply each migration once', () async {
    final other = Db(testDatabaseUrl());
    addTearDown(other.close);
    // Both are connected, so the transactions start together.
    await Future.wait([db.ping(), other.ping()]);
    write('001_first.sql', "CREATE TABLE items AS SELECT 'a' AS name;");
    write('002_second.sql', "INSERT INTO items VALUES ('b');");

    await Future.wait([migrate(), migrate(other)]);

    expect(await items(), ['a', 'b']);
    expect('migration 001_first applied'.allMatches('$output'), hasLength(1));
    expect('migration 002_second applied'.allMatches('$output'), hasLength(1));
  });

  test('an unknown applied migration does not stop the start', () async {
    write('001_first.sql', 'CREATE TABLE items (name text);');
    write('002_newer.sql', "INSERT INTO items VALUES ('newer');");
    await migrate();

    File('${directory.path}/002_newer.sql').deleteSync();
    await migrate();

    expect(await items(), ['newer']);
  });

  test('a failed migration leaves the old schema', () async {
    write('001_first.sql', "CREATE TABLE items AS SELECT 'a' AS name;");
    await migrate();

    write('002_good.sql', "INSERT INTO items VALUES ('b');");
    write('003_bad.sql', 'SELECT * FROM missing;');
    await expectLater(migrate(), throwsA(isA<DbException>()));
    expect(await items(), ['a']);

    File('${directory.path}/003_bad.sql').deleteSync();
    await migrate();
    expect(await items(), ['a', 'b']);
  });
}
