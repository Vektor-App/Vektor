import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../code_rules.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('code_rules_test'));
  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, String content) {
    File(p.join(root.path, path))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  Future<List<String>> check() async => [
    for (final v in await checkCodeRules(root.path)) '${v.path}:${v.rule}',
  ];

  group('flutter_hooks', () {
    for (final section in [
      'dependencies',
      'dev_dependencies',
      'dependency_overrides',
    ]) {
      test('fails on flutter_hooks in $section', () async {
        write('app/pubspec.yaml', '$section:\n  flutter_hooks: 1.0.0\n');

        expect(await check(), ['app/pubspec.yaml:flutter_hooks']);
      });
    }

    test('passes on other dependencies', () async {
      write('app/pubspec.yaml', 'name: app\ndependencies:\n  path: 1.9.1\n');

      expect(await check(), isEmpty);
    });
  });

  group('lifecycle_side_effect', () {
    String state(String member) =>
        '''
import 'dart:async';
class Controller {
  Controller([Object? argument]);
  const Controller.named(int value);
  static Controller create() => load();
  void addListener(void Function() f) {}
}
Controller load() => Controller();
class Holder {
  Holder(Future<int> future);
}
class Box {
  Box(Controller controller);
}
class State {
  void initState() {}
  void didChangeDependencies() {}
}
class Sample extends State {
  Controller? c;
  int n = 0;
  $member
}
''';

    final violating = {
      'a function call': 'void initState() { super.initState(); load(); }',
      'an assignment of a function result':
          'void initState() { super.initState(); c = load(); }',
      'an assignment of a plain value': 'void initState() { n = 1; }',
      'a cascade on a constructor call':
          'void initState() { c = Controller()..addListener(() {}); }',
      'a condition': 'void initState() { if (n == 0) super.initState(); }',
      'an expression body': 'void initState() => load();',
      'didChangeDependencies': 'void didChangeDependencies() { load(); }',
      'another super method':
          'void initState() { super.didChangeDependencies(); }',
      'a Future constructor':
          'late Object f; void initState() { f = Future(() => load()); }',
      'a Timer constructor':
          'late Object f; void initState() { f = Timer(Duration.zero, load); }',
      'a Stream constructor':
          'late Object f; void initState() { f = Stream.value(1); }',
      'a Future constructor in an argument':
          'void initState() { c = Controller(Future(() => 1)); }',
      'a function call in an argument':
          'void initState() { c = Controller(load()); }',
      'a function call in a nested argument':
          'void initState() { c = Controller(Controller([load()])); }',
      'a Future constructor as a dot shorthand':
          'late Future<void> f; '
          'void initState() { f = .delayed(Duration.zero); }',
      'a Future constructor as a dot shorthand in an argument':
          'late Holder h; void initState() { h = Holder(.value(1)); }',
      'a function call in an argument of a dot shorthand':
          'void initState() { c = .new(load()); }',
      'a static method as a dot shorthand':
          'void initState() { c = .create(); }',
      'a static method as a dot shorthand in an argument':
          'late Box b; void initState() { b = Box(.create()); }',
      'a function call on the left side':
          'Object? x; State me() => this; '
          'void initState() { (me() as Sample).c = Controller(); }',
    };
    violating.forEach((name, member) {
      test('fails on $name', () async {
        write('app/lib/a.dart', state(member));

        expect(await check(), ['app/lib/a.dart:lifecycle_side_effect']);
      });
    });

    final clean = {
      'super calls and constructor assignments':
          'void initState() { super.initState(); c = Controller(); '
          'c = Controller.named(1); }',
      'didChangeDependencies with a lazy constructor assignment':
          'void didChangeDependencies() { super.didChangeDependencies(); '
          'c ??= Controller(); }',
      'an expression body with a super call':
          'void initState() => super.initState();',
      'nested constructors and callbacks in arguments':
          'void initState() { c = Controller(Controller(() => load())); }',
      'a dot shorthand constructor':
          'void initState() { c = .new(); c = .named(1); }',
      'dot shorthand constructors in arguments':
          'late Box b; '
          'void initState() { b = Box(.new()); b = Box(const .named(1)); }',
      'side effects in other methods': 'void onPressed() { c = load(); }',
    };
    clean.forEach((name, member) {
      test('passes on $name', () async {
        write('app/lib/a.dart', state(member));

        expect(await check(), isEmpty);
      });
    });
  });

  group('scoped_db_query_outside_store', () {
    setUp(() {
      write('server/lib/src/store/scoped_db.dart', '''
class ScopedDb {
  List<Object?> query(String sql, List<Object?> params) => [];
}
''');
      write('server/lib/src/store/db.dart', 'class Db {}');
    });

    final violating = {
      'a query call': '''
import '../store/scoped_db.dart';
void f(ScopedDb db) => db.query('select 1', []);
''',
      'a query call in a cascade': '''
import '../store/scoped_db.dart';
void f(ScopedDb db) => db..query('select 1', []);
''',
      'a relative import of db.dart': "import '../store/db.dart';",
      'a package import of db.dart':
          "import 'package:vektor_server/src/store/db.dart';",
      'an export of db.dart': "export '../store/db.dart';",
      'a tear-off of query': '''
import '../store/scoped_db.dart';
Object f(ScopedDb db) => db.query;
''',
      'a destructured query': '''
import '../store/scoped_db.dart';
void f(ScopedDb db) {
  final ScopedDb(:query) = db;
  query('select 1', []);
}
''',
      'a renamed destructured query': '''
import '../store/scoped_db.dart';
Object f(ScopedDb db) => switch (db) {
  ScopedDb(query: final q) => q,
};
''',
    };
    violating.forEach((name, source) {
      test('fails on $name outside store/', () async {
        write('server/lib/src/engine/a.dart', source);

        expect(await check(), [
          'server/lib/src/engine/a.dart:scoped_db_query_outside_store',
        ]);
      });
    });

    for (final path in [
      'server/lib/src/store/a.dart',
      'server/bin/a.dart',
      'server/test/a.dart',
    ]) {
      test('fails on an export of db.dart in $path', () async {
        write(path, "export 'package:vektor_server/src/store/db.dart';");

        expect(await check(), ['$path:scoped_db_query_outside_store']);
      });
    }

    test('passes on the same code inside store/', () async {
      write('server/lib/src/store/ledger/a.dart', '''
import '../db.dart';
import '../scoped_db.dart';
void f(ScopedDb db) => db.query('select 1', []);
''');

      expect(await check(), isEmpty);
    });

    for (final path in [
      'server/bin/server.dart',
      'server/test/integration/a_test.dart',
    ]) {
      test('passes on an import of db.dart in $path', () async {
        write(path, "import 'package:vektor_server/src/store/db.dart';");

        expect(await check(), isEmpty);
      });

      test('fails on a query call in $path', () async {
        write(path, '''
import '${p.posix.relative('server/lib/src/store', from: p.posix.dirname(path))}/scoped_db.dart';
void f(ScopedDb db) => db.query('select 1', []);
''');

        expect(await check(), ['$path:scoped_db_query_outside_store']);
      });
    }

    test('passes on query of another class and an import of '
        'scoped_db.dart', () async {
      write('server/lib/src/engine/a.dart', '''
import '../store/scoped_db.dart';
class Other {
  void query(ScopedDb db) {}
}

/// Not [ScopedDb.query].
void f(Other other, ScopedDb db) => other.query(db);
''');

      expect(await check(), isEmpty);
    });
  });

  group('sql_not_constant', () {
    setUp(
      () => write('server/lib/src/store/scoped_db.dart', '''
class ScopedDb {
  List<Object?> query(String sql, List<Object?> params) => [];
}
'''),
    );

    void writeStore(String body) => write('server/lib/src/store/a.dart', '''
import 'scoped_db.dart';
const table = 'accounts';
const select = 'select * from \$table';
class Sql {
  static const one = 'select 1';
}
String build() => '';
void f(ScopedDb db, String id) {
  $body
}
''');

    final violating = {
      'an interpolated literal': r"db.query('select $id', []);",
      'an interpolated variable': r"final s = 'select $id'; db.query(s, []);",
      'a concatenation': "db.query('select ' + id, []);",
      'interpolation in adjacent strings': r"db.query('select ' '$id', []);",
      'a function result': 'db.query(build(), []);',
      'a parameter': 'db.query(id, []);',
      'a cascade': 'db..query(id, []);',
      'a dot shorthand': 'db.query(.fromCharCode(1), []);',
      'a tear-off': 'final q = db.query; q(id, []);',
      'a destructured method': 'final ScopedDb(:query) = db; query(id, []);',
    };
    violating.forEach((name, body) {
      test('fails on $name', () async {
        writeStore(body);

        expect(await check(), ['server/lib/src/store/a.dart:sql_not_constant']);
      });
    });

    final clean = {
      'a literal': r"db.query('select \$1', [id]);",
      'a raw literal': r"db.query(r'select $1', ['$id']);",
      'adjacent literals': "db.query('select ' '1', []);",
      'a const variable': 'db.query(select, []);',
      'a static const field': 'db.query(Sql.one, []);',
      'a local const': "const s = 'select 1'; db.query(s, []);",
    };
    clean.forEach((name, body) {
      test('passes on $name', () async {
        writeStore(body);

        expect(await check(), isEmpty);
      });
    });
  });

  group('system_clock_or_random', () {
    final violating = {
      'DateTime.now()': 'final x = DateTime.now();',
      'DateTime.timestamp()': 'final x = DateTime.timestamp();',
      'a tear-off of DateTime.now': 'final x = DateTime.now;',
      'a dot shorthand': 'DateTime x = .now();',
      'Random()': "import 'dart:math'; final x = Random();",
      'a prefixed Random()': "import 'dart:math' as m; final x = m.Random(1);",
      'a prefixed Random.secure()':
          "import 'dart:math' as m; final x = m.Random.secure();",
      'a tear-off of Random.new': "import 'dart:math'; final x = Random.new;",
      'a dot shorthand Random': "import 'dart:math'; Random x = .new();",
      'a dot shorthand Random.secure()':
          "import 'dart:math'; Random x = .secure();",
      'an alias': "import 'dart:math'; typedef R = Random; final x = R();",
    };
    violating.forEach((name, source) {
      test('fails on $name in server/lib', () async {
        write('server/lib/a.dart', source);

        expect(await check(), ['server/lib/a.dart:system_clock_or_random']);
      });
    });

    test('passes on other constructors and a class of its own', () async {
      write('server/lib/a.dart', '''
class Random {}
final a = DateTime(2026);
final b = DateTime.parse('2026-01-01');
final c = Random();
''');

      expect(await check(), isEmpty);
    });

    test('passes outside server/lib', () async {
      write('server/test/a.dart', 'final x = DateTime.now();');

      expect(await check(), isEmpty);
    });
  });

  group('testing_import', () {
    for (final path in [
      'server/lib/a.dart',
      'server/bin/a.dart',
      'app/lib/src/a.dart',
      'packages/vektor_core/lib/a.dart',
    ]) {
      test('fails in $path', () async {
        write(path, "import 'package:vektor_core/testing.dart';");

        expect(await check(), ['$path:testing_import']);
      });
    }

    test('fails on an export and on a conditional import', () async {
      write('app/lib/a.dart', "export 'testing.dart';");
      write(
        'app/lib/b.dart',
        "import 'c.dart' if (dart.library.io) 'testing.dart';",
      );

      expect(await check(), [
        'app/lib/a.dart:testing_import',
        'app/lib/b.dart:testing_import',
      ]);
    });

    test('passes in a testing.dart file and in tests', () async {
      write(
        'packages/vektor_sync/lib/testing.dart',
        "import 'package:vektor_core/testing.dart';",
      );
      write(
        'server/test/engine/a_test.dart',
        "import 'package:vektor_core/testing.dart';",
      );

      expect(await check(), isEmpty);
    });
  });

  test('command line: reports the place and exits with 1, '
      '0 when clean', () async {
    ProcessResult run() => Process.runSync(Platform.resolvedExecutable, [
      'run',
      'tool/code_rules.dart',
      root.path,
    ]);

    write('app/lib/a.dart', "\nimport 'testing.dart';");
    final violating = run();
    write('app/lib/a.dart', '');
    final clean = run();

    expect(violating.exitCode, 1);
    expect(violating.stderr, contains('app/lib/a.dart:2: testing_import: '));
    expect(clean.exitCode, 0);
  });
}
