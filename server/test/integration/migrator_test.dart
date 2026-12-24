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
