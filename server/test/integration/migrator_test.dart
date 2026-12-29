import 'dart:io';

import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/migrator.dart';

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

  test('016: an old expense for people was covered as a whole', () async {
    copy((name) => name.compareTo('016') < 0);
    await migrate();
    const user = '00000000-0000-4000-8000-000000000001';
    String id(int n) => '00000000-0000-4000-8000-${'$n'.padLeft(12, '0')}';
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
      for (final (n, start, end) in [
        (1, '2026-11-24', "'2026-12-15'"),
        (2, '2026-12-15', "'2027-01-15'"),
        (3, '2027-01-15', null),
      ]) {
        if (n > 1) {
          await tx.execute('''
            INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
              no_payout)
            VALUES ('$user', '${id(n)}', '$start', '$start', 0, true)
          ''');
        }

        await tx.execute('''
          INSERT INTO periods (user_id, id, kind, status, start_date, end_date,
            payout_id, closed_at)
          VALUES ('$user', '${id(n)}', '${n == 1 ? 'initial' : 'regular'}',
            '${end == null ? 'open' : 'closed'}', '$start', ${end ?? 'NULL'},
            ${n == 1 ? 'NULL' : "'${id(n)}'"},
            ${end == null ? 'NULL' : 'now()'})
        ''');
      }

      const people = '{"type": "peopleUnexpected"}';
      for (final (n, amount, day, assignment, deletedAt) in [
        (1, -5000, '2026-12-14', people, 'NULL'),
        (2, -12000, '2026-12-15', people, 'NULL'),
        (3, -3000, '2027-01-14', people, 'NULL'),
        (4, -4000, '2027-01-14', '{"type": "largeOther"}', 'NULL'),
        (5, -6000, '2027-01-14', people, 'now()'),
        (6, -7000, '2027-01-15', people, 'NULL'),
      ]) {
        await tx.execute('''
          INSERT INTO transactions (user_id, id, account_id, amount,
            occurred_on, source, status, kind, assignment, deleted_at)
          VALUES ('$user', '${id(n)}', '$user', $amount, '$day', 'manual',
            'posted', 'large', '$assignment', $deletedAt)
        ''');
      }
    });

    copy((name) => name.startsWith('016'));
    await migrate();

    expect(
      await db.transaction(
        (tx) => tx.execute(
          'SELECT transaction_id::text, period_id::text, amount, covered '
          'FROM covered_expenses ORDER BY transaction_id',
        ),
      ),
      [
        [id(2), id(2), 12000, 12000],
        [id(3), id(2), 3000, 3000],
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
