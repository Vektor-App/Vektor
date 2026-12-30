@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';
import 'package:vektor_app/src/import/signed_file.dart';
import 'package:vektor_app/src/import/statement_import.dart';
import 'package:vektor_app/src/import/unpack_task.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/fake_server.dart';
import '../support/test_storage.dart';

const _header = 'Date;Text;Amount';
const _line = '2026-12-01;Grocery store;-23.60';

const _table = <String, Object?>{
  'kind': 'statement',
  'fileType': 'csv',
  'header': _header,
  'encoding': 'utf8',
  'separator': 'semicolon',
  'decimal': 'point',
  'dateFormat': 'yyyy-MM-dd',
  'date': 1,
  'description': [2],
  'amount': 3,
  'sign': 'minusIsExpense',
  'balanceAfter': 'Closing balance',
};

/// Of the table in the made-up PDF files.
const _page = <String, Object?>{
  'kind': 'statement',
  'fileType': 'pdf',
  'header': 'Grocery store',
  'columnStarts': [40, 140, 380],
  'decimal': 'point',
  'dateFormat': 'yyyy-MM-dd',
  'date': 1,
  'description': [2],
  'amount': 3,
  'sign': 'minusIsExpense',
};

Uint8List _fixture(String name) =>
    File('test/fixtures/statements/$name').readAsBytesSync();

/// In a comment of the PDF in it: the file itself still opens.
Uint8List _changed(String name) {
  final bytes = _fixture(name);
  bytes[latin1.decode(bytes).indexOf('%âãÏÓ') + 1] ^= 1;

  return bytes;
}

/// The copy on Android is gone after the first reading.
class _OnceReadFile implements PickedFile {
  _OnceReadFile(this.name, this._bytes);

  @override
  final String name;
  final List<int> _bytes;
  var _isRead = false;

  @override
  Future<Uint8List> read({required int maxBytes}) async {
    if (_isRead) throw const FileSystemException('No such file');
    _isRead = true;

    return _bytes.length > maxBytes
        ? throw const FileTooLarge()
        : Uint8List.fromList(_bytes);
  }

  @override
  Future<void> discard() async => _isRead = true;
}

/// The real one, which a test can hold or hurry.
class _Runner implements ParseRunner {
  Future<void> Function()? before;
  Future<void> Function()? loading;
  Duration? shorter;
  final timeouts = <Duration>[];

  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) async {
    timeouts.add(timeout);
    await loading?.call();
    onStart?.call();
    await before?.call();

    return const IsolateParseRunner().run(task, shorter ?? timeout);
  }
}

void main() {
  late FakeServer server;
  late TestStorage storage;
  late Auth auth;
  late _Runner runner;
  late StatementImport import;
  late FakeClock clock;
  late String card;
  late String table;

  setUpAll(loadTimeZones);

  Session session() => (auth.state as SignedIn).session;

  T now<T extends ImportState>() {
    expect(import.state.value, isA<T>());

    return import.state.value as T;
  }

  Future<void> until(bool Function() isTrue) async {
    final watch = Stopwatch()..start();
    while (!isTrue()) {
      if (watch.elapsed > const Duration(seconds: 20)) fail('Waited too long');
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() async {
    storage = TestStorage();
    server = FakeServer()
      ..users['alex'] = (password: 'secret-1', isTemporary: false);
    card = server.addAccount('Card', minor: 100000);
    table = server.addTemplate(_table);
    runner = _Runner();
    auth = Auth(
      server.client,
      clock = FakeClock(DateTime.utc(2026, 12, 24, 12)),
      SecureRandomSource(),
      () async {},
    );
    await auth.open();
    await auth.signIn(
      serverUrl: ServerUrl.parse('https://vektor.example.org'),
      login: 'alex',
      password: 'secret-1',
      deviceName: 'Phone',
    );
    import = StatementImport(session(), runner);
    // The replica is there.
    await session().data.accounts.firstWhere((accounts) => accounts.isNotEmpty);
  });

  tearDown(() async {
    await auth.close();
    storage.delete();
  });

  /// Waits until the change is in the replica.
  Future<String> addTemplate(Map<String, Object?> body) async {
    final id = server.addTemplate(body);
    server.change();
    await session().data.statementTemplates.firstWhere(
      (templates) => templates.any((saved) => saved.id == id),
    );

    return id;
  }

  Future<void> preview(
    List<int> bytes, {
    String name = 'december.csv',
    String? password,
  }) => import.preview(
    _OnceReadFile(name, bytes),
    accountId: card,
    password: password,
  );

  Future<void> previewText(String text) => preview(utf8.encode(text));

  void expectNothingSent() {
    expect(
      server.requests.where(
        (request) =>
            request == 'POST /v1/import/preview' ||
            request == 'POST /v1/commands',
      ),
      isEmpty,
    );
  }

  /// Every import: two would have another id.
  Iterable<Object?> importIds() => [
    for (final command in server.applied)
      if (command['type'] == 'importStatement') command['id'],
  ];

  test('a table is read, checked and imported', () async {
    const text =
        '$_header\n$_line\n2026-12-02;Salary;1500.00\n2026-12-02;Fee;\n'
        'Closing balance 2026-12-03;;1476.40';
    final states = <Type>[];
    import.state.addListener(() => states.add(import.state.value.runtimeType));
    await previewText(text);
    // The second one knows the size.
    expect(states, [ReadingStatement, ReadingStatement, StatementPreview]);

    final shown = now<StatementPreview>();
    expect(shown.file, (
      name: 'december.csv',
      size: utf8.encode(text).length,
      accountId: card,
    ));
    expect(shown.templateId, table);
    expect(shown.signature.state, SignatureState.none);
    expect(shown.needsConsent, isFalse);
    expect(shown.statement.unparsed.single.lineNo, 4);
    expect(shown.result!.total, Money(147640, currencies['EUR']!));
    expect(shown.canImport, isTrue);
    expect(server.applied, isEmpty);

    await import.confirm(shown);

    expect(now<StatementImported>().preview, shown);
    expect(server.statements, hasLength(2));
    for (final request in server.statements) {
      expect(request.accountId, card);
      expect(request.fileName, 'december.csv');
      expect(request.fileHash, '${sha256.convert(utf8.encode(text))}');
      expect(request.templateId, table);
      expect(request.period, (
        from: LocalDate(2026, 12, 1),
        to: LocalDate(2026, 12, 2),
      ));
      expect(request.lines.map((line) => line.amount.minor), [-2360, 150000]);
      expect(request.balance?.date, LocalDate(2026, 12, 3));
      expect(request.signatureInvalidAccepted, isFalse);
    }
    // It is on the screens already.
    expect(await session().data.transactions.first, hasLength(2));
  });

  test('a file that was imported before cannot be confirmed', () async {
    await previewText('$_header\n$_line');
    await import.confirm(now<StatementPreview>());
    await previewText('$_header\n$_line');

    final shown = now<StatementPreview>();
    expect(shown.result!.alreadyImportedAt, DateTime.utc(2026, 12, 24, 12));
    expect(shown.canImport, isFalse);
    await expectLater(import.confirm(shown), throwsStateError);
    expect(importIds(), hasLength(1));
  });

  group('S-17a a password:', () {
    late Uint8List bytes;

    setUp(() => bytes = _fixture('password_aes256.pdf'));

    test('is asked for, a wrong one sends nothing, the right one opens the '
        'file', () async {
      await addTemplate(_page);
      await preview(bytes, name: 'december.pdf');
      expect(now<PasswordNeeded>().isWrong, isFalse);
      expect(now<PasswordNeeded>().file.size, bytes.length);

      await import.retry(password: 'пароль-2');
      expect(now<PasswordNeeded>().isWrong, isTrue);
      expectNothingSent();

      await import.retry(password: 'пароль-1');
      final shown = now<StatementPreview>();
      expect(shown.statement.lines.first.amount.minor, -2360);
      expect(shown.canImport, isTrue);
    });

    test('is not kept for the next call, nor on the disk', () async {
      await addTemplate(_page);
      await preview(bytes, name: 'december.pdf', password: 'пароль-1');
      await import.confirm(now<StatementPreview>());

      await preview(bytes, name: 'december.pdf');
      expect(now<PasswordNeeded>().isWrong, isFalse);

      await preview(bytes, name: 'december.pdf', password: 'пароль-1');
      await import.retry();
      expect(now<PasswordNeeded>().isWrong, isFalse);

      await auth.close();
      final secret = latin1.decode(utf8.encode('пароль-1'));
      for (final file in storage.directory.listSync().whereType<File>()) {
        expect(
          latin1.decode(file.readAsBytesSync()),
          isNot(contains(secret)),
          reason: file.path,
        );
      }
    });

    test('is needed again for a template that the user chooses', () async {
      final other = await addTemplate({..._page, 'header': 'Another bank'});
      await preview(bytes, name: 'december.pdf', password: 'пароль-1');
      expect(now<TemplateNeeded>().isProtected, isTrue);

      await import.retry(templateId: other);
      expect(now<PasswordNeeded>().isWrong, isFalse);
      expectNothingSent();

      await import.retry(password: 'пароль-1');
      expect(now<StatementPreview>().templateId, other);
    });
  });

  test('S-17b what is signed is imported', () async {
    await addTemplate(_page);
    await preview(_fixture('rsa.p7s'), name: 'december.p7s');

    final shown = now<StatementPreview>();
    expect(shown.signature.state, SignatureState.valid);
    expect(shown.canImport, isTrue);
    await import.confirm(shown);
    expect(server.statements.last.signatureInvalidAccepted, isFalse);
    expect(importIds(), hasLength(1));
  });

  for (final (name, bytes, state) in [
    ('that is wrong', _changed('rsa.p7s'), SignatureState.invalid),
    ('that cannot be checked', _fixture('sha1.p7s'), SignatureState.unverified),
  ]) {
    test('S-17c with a signature $name nothing is sent without "import '
        'anyway"', () async {
      await addTemplate(_page);
      await preview(bytes, name: 'december.p7s');

      final shown = now<StatementPreview>();
      expect(shown.signature.state, state);
      expect(shown.needsConsent, isTrue);
      expect(shown.statement.lines, isNotEmpty);
      expect(shown.canImport, isFalse);
      await expectLater(
        import.check(shown),
        throwsA(_hasCode(DomainErrorCode.signatureInvalid)),
      );
      await expectLater(import.confirm(shown), throwsStateError);
      expectNothingSent();

      await import.check(shown, importAnyway: true);
      final checked = now<StatementPreview>();
      expect(checked.needsConsent, isFalse);
      expect(checked.canImport, isTrue);
      await import.confirm(checked);

      expect(server.statements, hasLength(2));
      expect(
        server.statements.map((request) => request.signatureInvalidAccepted),
        everyElement(isTrue),
      );
    });
  }

  group('S-17d test_oversized_file_rejected:', () {
    Uint8List rows(int count) =>
        utf8.encode([_header, ...List.filled(count, _line)].join('\n'));

    void expectTooLarge() {
      expect(now<StatementRefused>().error.code, DomainErrorCode.fileTooLarge);
      expectNothingSent();
    }

    test('25 MB and a byte more than 20 MB are refused unread', () async {
      for (final size in [25000000, 20000001]) {
        await preview(Uint8List(size));

        expectTooLarge();
        expect(runner.timeouts, isEmpty);
      }
    });

    test('12,000 lines and a line more than 10,000 are refused', () async {
      for (final count in [12000, 10001]) {
        await preview(rows(count));

        expectTooLarge();
      }
    });

    test('exactly 20,000,000 bytes and 10,000 lines are accepted', () async {
      final each = (maxStatementBytes - rows(10000).length) ~/ 10000;
      final text = utf8
          .decode(rows(10000))
          .replaceAll('store', 'store ${'x' * (each - 1)}');
      await preview(utf8.encode(text.padRight(maxStatementBytes)));

      expect(now<StatementPreview>().result!.lines, hasLength(10000));
      expect(now<StatementPreview>().file.size, 20000000);
    });

    test('what the server would not take is not sent', () async {
      // Two bytes a letter on the way, one in the file.
      Uint8List cyrillic(int letters) => latin1.encode(
        [
          _header,
          ...List.filled(9000, '2026-12-01;${'\u00e0' * letters};-1.00'),
        ].join('\n'),
      );
      await addTemplate({..._table, 'encoding': 'windows1251'});
      server.deleteTemplate(table);
      await session().data.statementTemplates.firstWhere(
        (templates) => templates.every((saved) => saved.id != table),
      );

      await preview(cyrillic(600));
      now<StatementPreview>();
      final sent = server.statements.length;

      await preview(cyrillic(950));
      expect(now<StatementRefused>().error.code, DomainErrorCode.fileTooLarge);
      expect(server.statements, hasLength(sent));
    });
  });

  group('S-17e what cannot be read is not sent:', () {
    Object? reason() {
      final error = now<StatementRefused>().error;
      expect(error.code, DomainErrorCode.couldNotReadFile);

      return error.params['reason'];
    }

    test('a damaged file', () async {
      await preview(utf8.encode('%PDF-1.7\nsecret'), name: 'december.pdf');

      expect(reason(), 'damaged');
      expectNothingSent();
    });

    test('a file that is not there any more', () async {
      final file = _OnceReadFile('december.csv', utf8.encode(_line));
      await file.read(maxBytes: 1000);
      await import.preview(file, accountId: card);

      expect(reason(), 'failed');
      expectNothingSent();
    });

    test('no template fits, and the chosen one is of another type', () async {
      final page = await addTemplate(_page);
      await previewText('Day;What\n01.12.2026;Shop');
      expect(now<TemplateNeeded>().isProtected, isFalse);

      await import.retry(templateId: page);
      expect(reason(), 'wrongTemplate');
      expectNothingSent();
    });

    test('several templates fit: the user chooses', () async {
      final other = await addTemplate({..._table, 'balanceAfter': 'Total'});
      await previewText('$_header\n$_line');
      now<TemplateNeeded>();
      expectNothingSent();

      await import.retry(templateId: other);
      expect(now<StatementPreview>().templateId, other);
    });

    test('nothing to import, only lines that were not read', () async {
      await previewText('$_header\n2026-12-01;Fee;');

      final shown = now<StatementPreview>();
      expect(shown.isEmpty, isTrue);
      expect(shown.needsConsent, isFalse);
      expect(shown.canImport, isFalse);
      expect(shown.statement.unparsed, hasLength(1));
      expectNothingSent();
    });
  });

  test('S-17k a file that takes longer than 30 s is given up', () async {
    runner.shorter = const Duration(milliseconds: 200);
    await preview(_fixture('slow.pdf'), name: 'december.pdf');

    final error = now<StatementRefused>().error;
    expect(error.code, DomainErrorCode.couldNotReadFile);
    expect(error.params, {'reason': 'timeout'});
    expect(runner.timeouts, [const Duration(seconds: 30)]);
    expectNothingSent();
  });

  test('S-17k the 30 s are for all of the reading together', () async {
    await previewText('$_header\n$_line');

    expect(runner.timeouts, hasLength(3));
    expect(runner.timeouts.first, const Duration(seconds: 30));
    expect(runner.timeouts[1], lessThan(runner.timeouts[0]));
    expect(runner.timeouts[2], lessThan(runner.timeouts[1]));
  });

  test('S-17k the loading of what reads is not in the 30 s', () async {
    import = StatementImport(
      session(),
      runner,
      readTimeout: const Duration(milliseconds: 100),
    );
    runner
      ..shorter = const Duration(seconds: 30)
      ..loading = () async {
        final watch = Stopwatch()..start();
        await until(() => watch.elapsed.inMilliseconds > 100);
      };
    await previewText('$_header\n$_line');

    expect(now<StatementPreview>().statement.lines, hasLength(1));
  });

  test('S-17k no time is left for the choice of a template', () async {
    import = StatementImport(
      session(),
      runner,
      readTimeout: const Duration(milliseconds: 100),
    );
    runner
      ..shorter = const Duration(seconds: 30)
      ..before = () async {
        final watch = Stopwatch()..start();
        await until(() => watch.elapsed.inMilliseconds > 100);
      };
    await previewText('$_header\n$_line');

    expect(now<StatementRefused>().error.params, {'reason': 'timeout'});
    expect(runner.timeouts, hasLength(1));
    expectNothingSent();
  });

  test(
    'S-17k a choice of a template that takes too long is no answer',
    () async {
      runner.before = () async {
        if (runner.timeouts.length == 2) throw const ParseTimeout();
      };
      await previewText('$_header\n$_line');

      expect(now<StatementRefused>().error.params, {'reason': 'timeout'});
    },
  );

  test('S-17l what comes out of a file is limited too', () async {
    await preview(_fixture('bomb.pdf'), name: 'december.pdf');

    final error = now<StatementRefused>().error;
    expect(error.code, DomainErrorCode.couldNotReadFile);
    expect(error.params, {'reason': 'tooLarge'});
    expectNothingSent();
  });

  test('a statement with only a balance is of the day of that', () async {
    await previewText('$_header\nClosing balance 2026-12-03;;1476.40');
    await import.confirm(now<StatementPreview>());

    expect(server.statements.last.lines, isEmpty);
    expect(server.statements.last.period, (
      from: LocalDate(2026, 12, 3),
      to: LocalDate(2026, 12, 3),
    ));
  });

  test('the name of the file is cut to what the server takes', () async {
    final name = '${'a\u0000' * 300}.csv';
    await preview(utf8.encode('$_header\n$_line'), name: name);

    expect(now<StatementPreview>().file.name, '${'a' * 300}.csv');
    expect(server.statements.single.fileName, 'a' * 200);
  });

  test(
    'after the template was corrected the same file is read again',
    () async {
      await previewText('$_header\n2026-12-01;Fee;-1.00\n2026-12-01;Shop;x');
      expect(now<StatementPreview>().statement.lines.single.amount.minor, -100);

      server.addTemplate({..._table, 'sign': 'plusIsExpense'}, id: table);
      server.change();
      await session().data.statementTemplates.firstWhere(
        (templates) =>
            templates.single.template.sign == AmountSign.plusIsExpense,
      );
      await import.retry();

      expect(now<StatementPreview>().statement.lines.single.amount.minor, 100);
    },
  );

  test(
    'without an answer the preview stays, and can be checked again',
    () async {
      server.isOnline = false;
      await expectLater(
        previewText('$_header\n$_line'),
        throwsA(
          anyOf(
            _hasCode(DomainErrorCode.serverUnavailable),
            _hasCode(DomainErrorCode.connectionNeeded),
          ),
        ),
      );
      final shown = now<StatementPreview>();
      expect(shown.statement.lines, hasLength(1));
      expect(shown.result, isNull);
      expect(shown.canImport, isFalse);

      server.isOnline = true;
      await session().engine.status.firstWhere((status) => status.online);
      await import.check(shown);
      expect(now<StatementPreview>().canImport, isTrue);
    },
  );

  test('offline nothing is tried, a connection is needed', () async {
    server
      ..isOnline = false
      ..change();
    await session().engine.status.firstWhere((status) => !status.online);
    final before = server.requests.length;

    await expectLater(
      previewText('$_header\n$_line'),
      throwsA(_hasCode(DomainErrorCode.connectionNeeded)),
    );
    expect(
      server.requests.skip(before),
      isNot(contains('POST /v1/import/preview')),
    );
    now<StatementPreview>();
  });

  test(
    'a lost answer: the same import is sent again, not another one',
    () async {
      await previewText('$_header\n$_line');
      final shown = now<StatementPreview>();
      final ids = <String>[];
      server
        ..onCommand = ids.add
        ..losesAnswerTo = 'POST /v1/commands';

      await expectLater(
        import.confirm(shown),
        throwsA(_hasCode(DomainErrorCode.serverUnavailable)),
      );
      expect(now<StatementPreview>(), shown);
      expect(importIds(), hasLength(1));

      await import.confirm(shown);
      now<StatementImported>();
      expect(ids, hasLength(2));
      expect(ids.toSet(), hasLength(1));
      expect(importIds(), hasLength(1));
    },
  );

  test(
    'while the server is busy with another import nothing is lost',
    () async {
      server.busy = ('loginBusy', const {});
      await expectLater(
        previewText('$_header\n$_line'),
        throwsA(isA<DomainError>()),
      );
      final read = now<StatementPreview>();
      expect(read.statement.lines, hasLength(1));

      server.busy = null;
      await import.check(read);
      final shown = now<StatementPreview>();
      final ids = <String>[];
      server
        ..onCommand = ids.add
        ..busy = ('loginBusy', const {});
      await expectLater(import.confirm(shown), throwsA(isA<DomainError>()));
      expect(now<StatementPreview>(), shown);

      server.busy = null;
      await import.confirm(shown);
      now<StatementImported>();
      expect(ids, hasLength(2));
      expect(ids.toSet(), hasLength(1));
    },
  );

  test('imported on another device meanwhile, it says when', () async {
    await previewText('$_header\n$_line');
    final shown = now<StatementPreview>();
    server.imports[server.statements.single.fileHash] = DateTime.utc(2026);

    await expectLater(
      import.confirm(shown),
      throwsA(
        _hasCode(DomainErrorCode.fileAlreadyImported)
            .having((error) => error.params['date'], 'date', '2026-12-24'),
      ),
    );
    now<StatementPreview>();
  });

  test(
    'an account that is not there any more is said before the file is read',
    () async {
      server.deleteAccount(card);
      await session().data.accounts.firstWhere((accounts) => accounts.isEmpty);

      await expectLater(
        previewText('$_header\n$_line'),
        throwsA(_hasCode(DomainErrorCode.notFound)),
      );
      now<NoStatement>();
      expect(runner.timeouts, isEmpty);

      // Nothing of it stays on the device either.
      final file = _OnceReadFile('december.csv', utf8.encode(_line));
      await expectLater(
        import.preview(file, accountId: card),
        throwsA(_hasCode(DomainErrorCode.notFound)),
      );
      await expectLater(
        file.read(maxBytes: 1000),
        throwsA(isA<FileSystemException>()),
      );
    },
  );

  test('a file that is forgotten before the reading leaves no copy', () async {
    final file = _OnceReadFile('december.csv', utf8.encode(_line));
    final reading = import.preview(file, accountId: card);
    import.clear();
    await reading;

    expect(runner.timeouts, isEmpty);
    await expectLater(
      file.read(maxBytes: 1000),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('another file takes the place of one that is being read', () async {
    final held = Completer<void>();
    runner.before = () => held.future;
    final first = previewText('$_header\n$_line');
    await until(() => runner.timeouts.isNotEmpty);
    expect(now<ReadingStatement>().file.name, 'december.csv');

    runner.before = null;
    await preview(
      utf8.encode('$_header\n2026-12-05;Other;-5.00'),
      name: 'second.csv',
    );
    final shown = now<StatementPreview>();
    held.complete();
    await first;

    expect(now<StatementPreview>(), shown);
    expect(shown.file.name, 'second.csv');
    expect(server.statements.single.fileName, 'second.csv');
  });

  /// Runs [change] during the reader's call number [count].
  void duringCall(int count, void Function() change) =>
      runner.before = () async {
        if (runner.timeouts.length == count) change();
      };

  test('forgotten while it is read, it does not come back and nothing is '
      'sent', () async {
    await addTemplate(_page);
    final signed = _changed('rsa.p7s');
    final cases = <(String, int, List<int>)>[
      for (final call in [1, 2, 3])
        ('call $call', call, utf8.encode('$_header\n$_line')),
      ('no template', 2, utf8.encode('Day;What')),
      ('no consent', 3, signed),
      ('a password', 1, _fixture('password_aes256.pdf')),
      ('damaged', 1, utf8.encode('%PDF-1.7\nsecret')),
    ];

    for (final (name, call, bytes) in cases) {
      runner.timeouts.clear();
      duringCall(call, import.clear);
      await preview(bytes);
      await import.retry();

      expect(runner.timeouts.length, greaterThanOrEqualTo(call), reason: name);
      expect(import.state.value, isA<NoStatement>(), reason: name);
      expectNothingSent();
    }
  });

  test('forgotten before it is read, it is not read', () async {
    final reading = previewText('$_header\n$_line');
    import.clear();
    await reading;

    now<NoStatement>();
    expect(runner.timeouts, isEmpty);
  });

  test('forgotten while it is unpacked, nothing more is read', () async {
    runner.before = () async => import.clear();
    await previewText('$_header\n$_line');

    now<NoStatement>();
    expect(runner.timeouts, hasLength(1));
  });

  test('forgotten while the server answers, it does not come back', () async {
    for (final isOnline in [true, false]) {
      server.beforeAnswer = (request) async {
        if (request == 'POST /v1/import/preview') import.clear();
      };
      if (!isOnline) server.losesAnswerTo = 'POST /v1/import/preview';
      await previewText('$_header\n$_line');

      now<NoStatement>();
    }
  });

  test('forgotten while it is imported, another file stays', () async {
    await previewText('$_header\n$_line');
    final shown = now<StatementPreview>();
    server.beforeAnswer = (request) async {
      if (request == 'POST /v1/commands') {
        await previewText('$_header\n2026-12-05;Other;-5.00');
      }
    };
    await import.confirm(shown);

    expect(now<StatementPreview>().statement.lines.single.merchant, 'Other');
    await import.retry();
    now<StatementPreview>();
  });

  test('while it is read again, that is what is shown', () async {
    await previewText('Day;What');
    now<TemplateNeeded>();
    runner.timeouts.clear();
    late ImportState during;
    duringCall(1, () => during = import.state.value);
    await import.retry(templateId: table);

    expect(during, isA<ReadingStatement>());
  });

  group('the account is archived meanwhile:', () {
    Future<void> archive() async {
      server.accounts[card]!['status'] = 'archived';
      server.change();
      await session().data.accounts.firstWhere((accounts) => accounts.isEmpty);
    }

    final refused = throwsA(
      isA<DomainError>().having(
        (error) => error.code,
        'code',
        DomainErrorCode.notFound,
      ),
    );

    test('the file that is being read is shown', () async {
      final held = Completer<void>();
      runner.before = () => held.future;
      final first = previewText('$_header\n$_line');
      await until(() => runner.timeouts.isNotEmpty);
      await archive();

      await expectLater(
        preview(utf8.encode('$_header\n$_line'), name: 'second.csv'),
        refused,
      );
      held.complete();
      await first;

      expect(now<StatementPreview>().file.name, 'december.csv');
    });

    for (final (name, text, bytes) in [
      ('a template', 'Day;What', null),
      ('a password', null, 'password_aes256.pdf'),
    ]) {
      test('a file that needs $name can be tried again', () async {
        await preview(bytes == null ? utf8.encode(text!) : _fixture(bytes));
        final shown = import.state.value;
        await archive();

        await expectLater(previewText('$_header\n$_line'), refused);
        await expectLater(import.retry(password: 'x'), refused);
        expect(import.state.value, same(shown));

        server.accounts[card]!['status'] = 'active';
        server.change();
        await session().data.accounts.firstWhere(
          (accounts) => accounts.isNotEmpty,
        );
        await import.retry(templateId: table);
        expect(import.state.value, isNot(same(shown)));
      });
    }
  });

  test('a preview that is not shown any more is not sent', () async {
    await previewText('$_header\n$_line');
    final old = now<StatementPreview>();

    Future<void> tryOld() async {
      final sent = server.statements.length;
      final shown = import.state.value;
      await import.check(old);
      await import.confirm(old);

      expect(server.statements, hasLength(sent));
      expect(importIds(), isEmpty);
      expect(import.state.value, same(shown));
    }

    import.clear();
    await tryOld();
    await previewText('$_header\n2026-12-05;Other;-5.00');
    await tryOld();
    await import.confirm(now<StatementPreview>());
    expect(importIds(), hasLength(1));
  });

  test('nothing to import is not sent in spite of a signature', () async {
    await addTemplate({..._page, 'dateFormat': 'dd/MM/yyyy'});
    await preview(_changed('rsa.p7s'), name: 'december.p7s');
    final shown = now<StatementPreview>();
    expect(shown.isEmpty, isTrue);

    await import.check(shown, importAnyway: true);

    expectNothingSent();
    expect(import.state.value, same(shown));
  });

  test('what is imported is not read again', () async {
    await previewText('$_header\n$_line');
    await import.confirm(now<StatementPreview>());
    await import.retry();

    now<StatementImported>();
  });

  test(
    'a day that has begun only where the user is, is not in the future',
    () async {
      clock.advance(const Duration(hours: 11, minutes: 30));
      await previewText('$_header\n2026-12-25;Shop;-1.00');

      expect(now<StatementPreview>().statement.lines, hasLength(1));
    },
  );

  test('the amounts are in the currency of the account', () async {
    server
      ..settings['second_currency'] = 'UAH'
      ..settings['modules'] = [Module.secondCurrency.name]
      ..accounts[card]!['currency_role'] = CurrencyRole.second.name
      ..change();
    await session().data.accounts.firstWhere(
      (accounts) => accounts.any((account) => !account.isPrimary),
    );
    await previewText('$_header\n$_line');

    expect(
      now<StatementPreview>().statement.lines.single.amount,
      Money(-2360, currencies['UAH']!),
    );
  });

  test('a template can be found by the name of the file', () async {
    final named = await addTemplate(
      {..._table, 'columnCount': 3, 'fileName': 'my-bank'}..remove('header'),
    );
    await preview(utf8.encode(_line), name: 'My-Bank-12.csv');

    expect(now<StatementPreview>().templateId, named);
  });
}

TypeMatcher<DomainError> _hasCode(DomainErrorCode code) =>
    isA<DomainError>().having((error) => error.code, 'code', code);
