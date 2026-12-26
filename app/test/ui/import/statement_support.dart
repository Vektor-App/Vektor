import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';

const header = 'Date;Text;Amount';

const table = <String, Object?>{
  'kind': 'statement',
  'fileType': 'csv',
  'header': header,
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
const page = <String, Object?>{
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

/// Lines 2 to 5 are read, 6 and 7 are not.
const rows = [
  '2026-12-01;Grocery store;-23.60',
  '2026-12-02;Pharmacy;-8.10',
  '2026-12-03;Electronics store;-310.00',
  '2025-12-30;Refund;+54.00',
  '2026-12-05;Commission;',
  '2026-12-32;Bus tickets;-18.00',
];

/// The clock of a widget test does not wait for the isolate. A test can hold it.
class HeldRunner implements ParseRunner {
  Future<void>? held;

  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) async {
    await held;

    return const IsolateParseRunner().run(
      task,
      const Duration(hours: 1),
      onStart: onStart,
    );
  }
}

({String name, List<int> bytes}) csv(
  List<String> rows, {
  String name = 'december.csv',
  String header = header,
}) => (name: name, bytes: utf8.encode([header, ...rows].join('\n')));

({String name, List<int> bytes}) fixture(String name) => (
  name: name,
  bytes: File('test/fixtures/statements/$name').readAsBytesSync(),
);

/// In a comment of the PDF in it: the file itself still opens.
({String name, List<int> bytes}) changed(String name) {
  final bytes = File('test/fixtures/statements/$name').readAsBytesSync();
  bytes[latin1.decode(bytes).indexOf('%âãÏÓ') + 1] ^= 1;

  return (name: name, bytes: bytes);
}

/// The first step of the import.
Future<void> openStatement(
  AppHarness app, {
  Locale locale = const Locale('en'),
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool isRead = true,
}) async {
  final texts = lookupAppLocalizations(locale);
  app.parser = HeldRunner();
  await app.show(
    locale: locale,
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  app.server.settings['language'] = locale.languageCode;
  await app.signIn();
  await app.waitFor(find.text(texts.more));
  await app.tap(find.text(texts.more));
  final entry = find.text(texts.statementTitle);
  if (!isRead) {
    // Only the frame: nothing is read from the database in it.
    await app.waitUntil(() => entry.evaluate().isNotEmpty);
    await app.tester.pumpAndSettle();
    await app.tester.tap(entry);
    await app.tester.pump();
    await app.tester.pump();

    return;
  }

  await app.tap(entry);
  await app.waitFor(find.text(texts.statementChoose));
}

/// Chooses [file] and waits for [shown].
Future<void> choose(
  AppHarness app,
  ({String name, List<int> bytes}) file,
  Finder shown,
) async {
  app.files.next = file;
  // The account is read first.
  await app.waitUntil(() => app.canSubmit);
  await app.tap(find.text('Choose a file'));
  await app.waitFor(shown);
}

/// Waits until a change of the server is on the device, where no screen shows it.
Future<void> waitForData<T>(
  AppHarness app,
  Stream<T> data,
  bool Function(T) isThere,
) async {
  var isDone = false;
  final reading = data.listen((next) => isDone = isThere(next));
  await app.waitUntil(() => isDone, reason: 'the change of the server');
  unawaited(reading.cancel());
}

/// Every state of the import with long texts. Calls [check] on each.
Future<void> walkStatement(
  AppHarness app,
  Future<void> Function(String screen) check, {
  required String language,
  required Size size,
  required double textScale,
  required Brightness brightness,
}) async {
  final texts = lookupAppLocalizations(Locale(language));
  final server = app.server;

  Future<void> tap(String text) async {
    await app.tap(find.text(text));
    await app.settle();
  }

  Future<void> pick(({String name, List<int> bytes}) file, Finder shown) async {
    app.files.next = file;
    await app.waitUntil(() => app.canSubmit);
    await tap(texts.statementChooseFile);
    await app.waitFor(shown);
  }

  Future<void> back() async {
    await app.tap(find.byTooltip(texts.back));
    await app.waitFor(find.text(texts.statementChoose));
  }

  server
    ..addAccount('Повседневная карта с длинным названием')
    ..addAccount('Card')
    ..addTemplate(page)
    ..importRows.add({
      'id': '00000000-0000-4000-9100-000000000001',
      'file_name': 'statement-november-2025-long-name.csv',
      'line_count': 1088,
      'imported_at': '2025-11-30T12:00:00.000Z',
    });
  await openStatement(
    app,
    locale: Locale(language),
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await app.waitFor(find.text(texts.statementBefore));
  await check('choice');

  await pick(
    fixture('password_aes256.pdf'),
    find.text(texts.statementPassword),
  );
  await check('password');
  await app.act(
    () => app.tester.enterText(app.field(texts.statementPassword), 'x'),
  );
  await tap(texts.statementPasswordOpen);
  await app.waitFor(find.text(texts.statementPasswordWrong));
  await check('wrong password');
  await back();

  await pick(csv(rows), find.text(texts.statementNoTemplate));
  await check('template');
  await app.tap(find.text('Grocery store'));
  await app.waitFor(
    find.text(texts.statementUnreadable(texts.statementReasonTemplate)),
  );
  await check('unreadable');
  await back();

  await pick(changed('rsa.p7s'), find.text(texts.statementSignature));
  await check('signature');
  await tap(texts.statementAnyway);
  await app.waitFor(find.text(texts.statementCheck));
  await check('preview without a signature');
  await back();

  server
    ..addTemplate({
      ...table,
      'header': 'Date;Text;Amount;Status',
      'dateFormat': 'dd.MM',
    })
    ..lineStatuses.addAll({
      2: (status: ImportLineStatus.known, isForReview: false),
      3: (status: ImportLineStatus.duplicate, isForReview: false),
      4: (status: ImportLineStatus.hold, isForReview: false),
      6: (status: ImportLineStatus.added, isForReview: true),
    });
  server.change();
  await waitForData(
    app,
    app.session.data.statementTemplates,
    (templates) => templates.length == 2,
  );
  server.busy = ('loginBusy', const {});
  await pick(
    csv([
      '01.12;Grocery store;-23.60;done',
      '05.12;Commission;;done',
    ], header: 'Date;Text;Amount;Status'),
    find.text(texts.serverBusy),
  );
  await check('busy preview');
  server.busy = null;
  await back();

  // The connection is lost before the check, and comes back.
  final hold = Completer<void>();
  final runner = app.parser as HeldRunner..held = hold.future;
  await pick(
    csv(['01.12;Grocery store;-23.60;done'], header: 'Date;Text;Amount;Status'),
    find.text(texts.statementReading),
  );
  await app.goOffline();
  hold.complete();
  runner.held = null;
  await app.waitFor(find.text(texts.connectionNeeded));
  await app.goOnline();
  await app.waitFor(find.text(texts.statementUnchecked));
  await app.tester.pumpAndSettle();
  await check('unchecked');
  await back();

  await pick(
    csv([
      '01.12;Grocery store;-23.60;done',
      '02.12;Pharmacy;-8.10;done',
      '03.12;Electronics store;-310.00;done',
      '30.12;Refund;54.00;done',
      '05.12;ООО «Объединённые электротехнические предприятия», счёт '
          '40702810000000000001;-1234567.89;done',
      '05.12;Commission;;done',
      'Closing balance 1612.40',
    ], header: 'Date;Text;Amount;Status'),
    find.text(texts.statementCheck),
  );
  for (final (screen, label) in [
    ('new', texts.statementNew(2)),
    ('known', texts.statementKnown(1)),
    ('same', texts.statementSame(1)),
    ('hold', texts.statementHold(1)),
  ]) {
    await app.tap(find.widgetWithText(Chip, label));
    await app.tester.pumpAndSettle();
    await check('preview, $screen');
  }

  server.busy = ('loginBusy', const {});
  await tap(texts.statementImportRest);
  await app.waitFor(find.text(texts.serverBusy));
  await check('busy');
  server
    ..busy = null
    ..losesAnswerTo = 'POST /v1/commands';
  await tap(texts.statementImportRest);
  await app.waitFor(find.text(texts.statementMaybe));
  await check('lost answer');
  await app.tap(find.byTooltip(texts.back));
  await app.waitFor(find.text(texts.statementLeave));
  await check('leave');
  await tap(texts.accountLeaveStay);
  await app.tester.pumpAndSettle();
  await tap(texts.statementImportRest);
  await app.waitFor(find.text(texts.statementDone));
  await check('done');
  await app.tap(find.text(texts.statementUnreadLines));
  await app.waitFor(find.text(texts.statementWasLeftOut));
  await app.tester.pumpAndSettle();
  await check('not read');
  await app.tap(find.byTooltip(texts.back));
  await app.tester.pumpAndSettle();

  await tap(texts.statementAgain);
  await tap(texts.statementChooseFile);
  await app.waitFor(find.text(texts.statementAlreadyText));
  await check('already');
}

/// Leaves the form of a template without saving it.
Future<void> leaveForm(AppHarness app) async {
  await app.tester.pumpAndSettle();
  await app.tap(find.byTooltip('Back'));
  await app.waitFor(find.text('Leave the form?'));
  await app.tester.pumpAndSettle();
  await app.tap(find.text('Leave'));
  await app.tester.pumpAndSettle();
}
