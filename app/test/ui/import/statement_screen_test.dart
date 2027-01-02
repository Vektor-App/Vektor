import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/local/account.dart';
import 'package:vektor_app/src/local/local_db.dart' show SyncStateCompanion;
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/import/statement_choice.dart';
import 'package:vektor_app/src/ui/import/statement_screen.dart';
import 'package:vektor_app/src/ui/templates/statement_template_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../templates/templates_support.dart' show submit, typeIn;
import '../templates/statement_template_support.dart' show choiceOf;
import 'statement_support.dart';

const _preview = 'POST /v1/import/preview';
const _commands = 'POST /v1/commands';

void main() {
  Finder check() => find.text('Check the statement');

  testApp('S-17 the preview says what each line will become, and the rest is '
      'imported', (tester, app) async {
    final card = app.server.addAccount('Card', minor: 100000);
    app.server
      ..addTemplate(table)
      ..lineStatuses.addAll({
        2: (status: ImportLineStatus.known, isForReview: false),
        3: (status: ImportLineStatus.duplicate, isForReview: false),
        4: (status: ImportLineStatus.added, isForReview: true),
      });
    await openStatement(app);
    await choose(app, csv([...rows, 'Closing balance 1612.40']), check());

    expect(find.text('4'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Card, Dec 30, 2025 to Dec 5'), findsOneWidget);
    // Only of those that are new.
    expect(find.text('New ones add up to -256.00'), findsOneWidget);
    expect(find.text('line 6: no amount'), findsOneWidget);
    expect(find.text('2026-12-05;Commission;'), findsOneWidget);
    expect(find.textContaining('enter them by hand'), findsOneWidget);
    expect(find.text('line 7: date not recognized'), findsOneWidget);
    expect(find.text('Balance at the end of Dec 5: 1,612.40'), findsOneWidget);
    expect(find.textContaining('the file name “december.csv”'), findsOneWidget);

    expect(find.text('Electronics store'), findsOneWidget);
    expect(find.text('Dec 30, 2025'), findsOneWidget);
    expect(find.text('to review'), findsOneWidget);
    expect(find.textContaining('1 of them will wait'), findsOneWidget);
    expect(find.text('Grocery store'), findsNothing);

    await app.tap(find.widgetWithText(Chip, 'Known 1'));
    expect(find.text('Grocery store'), findsOneWidget);
    expect(find.textContaining('will not be added again'), findsOneWidget);
    await app.tap(find.widgetWithText(Chip, 'Same? 1'));
    expect(find.text('Pharmacy'), findsOneWidget);

    expect(app.server.imports, isEmpty);
    await app.tap(find.text('Import the rest'));
    await app.waitFor(find.text('2 transactions recorded'));

    expect(app.server.statements.last.accountId, card);
    expect(app.server.statements.last.lines, hasLength(4));
    expect(find.text('1 was known already.'), findsOneWidget);
    expect(find.text('1 transaction to review'), findsOneWidget);
    expect(find.text('1 possible duplicate to review'), findsOneWidget);
    expect(find.text('1,612.40'), findsOneWidget);

    await app.tap(find.text('Lines not read'));
    await tester.pumpAndSettle();
    expect(find.text('Not read and not imported'), findsOneWidget);
    expect(find.text('line 6: no amount'), findsOneWidget);
    expect(find.text('2026-12-05;Commission;'), findsOneWidget);
    expect(find.textContaining('enter them by hand'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.tap(find.text('Go to review'));
    await tester.pumpAndSettle();
    expect(find.byType(StatementScreen), findsNothing);
    await app.waitFor(find.text('Nothing to review'));
  });

  testApp('a file with nothing new says so', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table)
      ..lineStatuses.addAll({
        for (var i = 2; i <= 5; i++)
          i: (status: ImportLineStatus.known, isForReview: false),
      });
    await openStatement(app);
    await choose(app, csv(rows), check());

    expect(find.text('There is nothing new in the file.'), findsOneWidget);
    expect(find.textContaining('add up to'), findsNothing);
    expect(find.text('Import the rest'), findsNothing);
    expect(find.text('Import'), findsOneWidget);
  });

  testApp('the preview says what becomes of the balance', (tester, app) async {
    app.server
      ..addAccount('Card', minor: 100000)
      ..addTemplate(table);
    await openStatement(app);

    // The balance of the account is of December 24.
    for (final (lines, text) in [
      ([rows.first, 'Closing balance 1612.40'], 'does not change it: 1,000.00'),
      (
        ['2026-12-24;Shop;-23.60', 'Closing balance 1612.40'],
        'Now the account has 1,000.00. After the import the app counts from '
            '1,612.40',
      ),
      ([rows.first], 'does not change the balance of the account: 1,000.00'),
    ]) {
      await choose(app, csv(lines), find.textContaining(text));
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('Choose the file from your bank'));
    }
  });

  testApp('an abbreviated month in the text of the balance has one full stop', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app, locale: const Locale('ru'));

    for (final (lines, text) in [
      (['2026-12-24;Shop;-23.60', 'Closing balance 1612.40'], 'После импорта'),
      (['2026-12-25;Shop;-23.60'], 'новые операции после'),
    ]) {
      app.files.next = csv(lines);
      await app.waitUntil(() => app.canSubmit);
      await app.tap(find.text('Выбрать файл'));
      await app.waitFor(find.textContaining(text));
      expect(find.textContaining('дек.'), findsWidgets);
      expect(find.textContaining('..'), findsNothing);
      app.clock.advance(const Duration(days: 1));
      await app.tap(find.byTooltip('Назад'));
      await app.waitFor(find.text('Выберите файл из банка'));
    }
  });

  testApp('after an import with nothing to review the feed is opened', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(app, csv([rows.first]), check());
    expect(find.text('There is no balance in the file'), findsOneWidget);

    await app.tap(find.text('Import'));
    await app.waitFor(find.text('1 transaction recorded'));
    expect(find.text('Go to review'), findsNothing);

    await app.tap(find.text('To the feed'));
    await tester.pumpAndSettle();
    expect(find.byType(StatementScreen), findsNothing);
    await app.waitFor(find.text('In everyday accounts'));
  });

  testApp('the same file is refused with the day of its import', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(app, csv([rows.first]), check());
    await app.tap(find.text('Import'));
    await app.waitFor(find.text('1 transaction recorded'));
    await app.tap(find.text('Import another file'));
    await app.waitFor(find.text('Dec 24, 1 line'));

    await choose(
      app,
      csv([rows.first]),
      find.text('This file was already imported on Dec 24'),
    );

    expect(find.text('Import'), findsNothing);
    expect(app.server.transactions, hasLength(1));
  });

  testApp('a file that another device has imported meanwhile', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(app, csv([rows.first]), check());
    app.server.imports[app.server.statements.last.fileHash] = DateTime.utc(
      2026,
      12,
      24,
    );

    await app.tap(find.text('Import'));

    await app.waitFor(find.text('This file was already imported on Dec 24'));
    expect(find.text('Choose another file'), findsOneWidget);
  });

  testApp('a password is asked for until it opens the file, and is not kept', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(page);
    await openStatement(app);
    Finder password() => find.text('Password of the file');
    await choose(app, fixture('password_aes256.pdf'), password());
    expect(app.canSubmit, isFalse);

    Future<void> type(String text) async {
      await app.act(
        () => tester.enterText(app.field('Password of the file'), text),
      );
      await app.tap(find.text('Open the file'));
    }

    await type('wrong');
    await app.waitFor(find.text('Wrong password. Nothing was recorded.'));
    expect(app.server.statements, isEmpty);

    await type('пароль-1');
    await app.waitFor(check());

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Choose the file from your bank'));
    await choose(app, fixture('password_aes256.pdf'), password());
    expect(
      tester
          .widget<TextField>(app.field('Password of the file'))
          .controller!
          .text,
      isEmpty,
    );
  });

  testApp('S-17c with an invalid signature nothing is sent before “import '
      'anyway”', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(page);
    await openStatement(app);
    await choose(app, changed('rsa.p7s'), find.text('Signature invalid'));

    expect(app.server.statements, isEmpty);
    expect(find.text('Import'), findsNothing);

    await app.tap(find.text('Read it anyway'));
    await app.waitFor(check());
    expect(find.text('Signature invalid'), findsOneWidget);
    expect(app.server.statements.single.signatureInvalidAccepted, isTrue);
    expect(app.server.imports, isEmpty);
  });

  testApp('a signature that cannot be checked says why', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(page);
    await openStatement(app);

    await choose(
      app,
      fixture('sha1.p7s'),
      find.text('The signature cannot be checked'),
    );

    expect(find.textContaining('can be forged'), findsOneWidget);
    expect(app.server.statements, isEmpty);
  });

  testApp('a file that no template fits is read with the chosen one', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(page)
      ..addTemplate({...table, 'fileName': 'november'});
    await openStatement(app);
    await choose(
      app,
      csv([rows.first]),
      find.text('No template fits this file'),
    );

    await app.tap(find.text('Grocery store'));
    await app.waitFor(
      find.text('Could not read the file: the template is for another file'),
    );
    await app.tap(find.text('november'));

    await app.waitFor(check());
  });

  testApp('a chosen template that does not fit is corrected', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate({...page, 'name': 'My bank'});
    await openStatement(app);
    await choose(
      app,
      csv([rows.first]),
      find.text('No template fits this file'),
    );
    await app.tap(find.text('My bank'));
    await app.waitFor(
      find.text('Could not read the file: the template is for another file'),
    );

    await app.tap(find.text('Fix the template'));
    await app.waitFor(find.byType(StatementTemplateScreen));
    await app.tap(choiceOf('File type'));
    await app.tap(find.text('CSV'));
    await app.waitFor(find.text('1 read, 0 not read'));
    await app.tap(find.text('Save the template'));

    await app.waitFor(check());
    expect(app.server.templates, hasLength(1));
  });

  testApp('until the templates are read nothing is said about them', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openStatement(app);
    // As after an update of the app.
    final db = app.session.db;
    await app.act(() async {
      await db
          .update(db.syncState)
          .write(const SyncStateCompanion(rev: Value(0)));
      await db.load();
    });

    await choose(
      app,
      csv([rows.first]),
      find.text('No template fits this file'),
    );
    expect(find.textContaining('You have none for statements'), findsNothing);

    expect(find.byType(StatementTemplateScreen), findsNothing);

    app.server.change();
    await app.waitFor(find.textContaining('You have none for statements'));
  });

  testApp('an account that is gone is said at the choice of a template', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card');
    app.server.addTemplate(page);
    await openStatement(app);
    await choose(
      app,
      csv([rows.first]),
      find.text('No template fits this file'),
    );
    app.server.accounts[card]!['status'] = 'archived';
    app.server.change();
    await waitForData(
      app,
      app.session.data.accounts,
      (accounts) => accounts.isEmpty,
    );

    await app.tap(find.text('Grocery store'));

    await app.waitFor(find.text('This account is not here any more'));
  });

  testApp('without a template it says what one is for', (tester, app) async {
    app.server.addAccount('Card');
    await openStatement(app);

    // The way to go on is open at once.
    await choose(app, csv([rows.first]), find.text('What is recognized'));
    // Nothing is filled in yet.
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.waitFor(find.text('No template fits this file'));
    expect(find.textContaining('You have none for statements'), findsOneWidget);

    await app.tap(find.text('Create a template'));
    await app.waitFor(find.text('What is recognized'));
    await typeIn(app, 'Name in the list', 'My bank');
    await app.tap(find.text('Save the template'));

    await app.waitFor(check());
    expect(find.text('New 1'), findsOneWidget);
    await submit(app);
    await app.waitFor(find.text('1 transaction recorded'));
    expect(app.server.statements.last.lines.single.amount.minor, -2360);
  });

  testApp('a file without a text has no template, and it says so', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openStatement(app);

    await choose(app, (
      name: 'empty.csv',
      bytes: const [10],
    ), find.text('There is no text in this file'));

    expect(find.byType(StatementTemplateScreen), findsNothing);
    expect(find.text('No template fits this file'), findsNothing);
    expect(find.text('Create a template'), findsNothing);
    expect(app.server.statements, isEmpty);

    app.files.next = csv([rows.first]);
    await app.tap(find.widgetWithText(FilledButton, 'Choose another file'));
    await app.waitFor(find.text('What is recognized'));
  });

  testApp('a template that reads wrongly is corrected in the import', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate({...table, 'sign': 'plusIsExpense', 'name': 'My bank'});
    await openStatement(app);
    await choose(app, csv([rows.first]), check());
    expect(find.text('+23.60'), findsOneWidget);

    await app.tap(find.text('Fix the template'));
    await app.waitFor(find.text('What is recognized'));
    expect(find.text('+23.60'), findsOneWidget);
    await app.tap(find.text('with a minus'));
    await app.waitFor(find.text('-23.60'));
    await app.tap(find.text('Save the template'));

    await app.waitFor(check());
    await app.waitFor(find.text('-23.60'));
    expect(app.server.templates, hasLength(1));
    expect(app.server.statements.last.lines.single.amount.minor, -2360);
  });

  testApp('while the answer to an import is lost the template stays', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(app, csv([rows.first]), check());
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Import'));
    await app.waitFor(find.text('Server unavailable'));

    final fix = tester.widget<SecondaryButton>(
      find.widgetWithText(SecondaryButton, 'Fix the template'),
    );
    expect(fix.onPressed, isNull);
  });

  for (final (name, bytes, title) in [
    ('too large', List.filled(20000001, 32), 'File too large'),
    ('damaged', '%PDF-1.7 broken'.codeUnits, 'Could not read the file: it is'),
  ]) {
    testApp('a file that is $name', (tester, app) async {
      app.server
        ..addAccount('Card')
        ..addTemplate(table);
      await openStatement(app);

      await choose(app, (
        name: 'december.pdf',
        bytes: bytes,
      ), find.textContaining(title));

      expect(find.text('Nothing was recorded.'), findsOneWidget);
      expect(find.text('Choose another file'), findsOneWidget);
      expect(app.server.statements, isEmpty);
    });
  }

  testApp('a file that the system does not give', (tester, app) async {
    app.server.addAccount('Card');
    app.files.error = const FormatException();
    await openStatement(app);
    await app.waitUntil(() => app.canSubmit);

    await app.tap(find.text('Choose a file'));

    await app.waitFor(
      find.text('Could not read the file: the app could not open it'),
    );
  });

  testApp('what a template can read wrongly is said', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate({
        ...table,
        'header': 'Date;Text;Amount;Status',
        'dateFormat': 'dd.MM',
      });
    await openStatement(app);

    await choose(
      app,
      csv([
        '01.12;Shop;5.00;declined',
        '02.12;Shop;6.00;done',
      ], header: 'Date;Text;Amount;Status'),
      check(),
    );

    expect(find.text('Every amount is an income'), findsOneWidget);
    expect(find.text('The file has the column “Status”'), findsOneWidget);
    expect(find.text('The dates in the file have no year'), findsOneWidget);
  });

  testApp('a usual statement has no such warnings', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);

    await choose(app, csv(rows), check());

    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
  });

  testApp('the lines that were not read are all there is', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);

    await choose(app, csv([rows[4]]), find.text('line 2: no amount'));

    expect(find.text('Nothing to import'), findsWidgets);
    expect(find.text('Choose another file'), findsOneWidget);
    expect(app.server.statements, isEmpty);
  });

  testApp('a long list is shown in parts', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(
      app,
      csv([for (var i = 1; i <= 20; i++) '2026-12-01;Shop $i;-1.00']),
      check(),
    );
    expect(find.text('Shop 8'), findsOneWidget);
    expect(find.text('Shop 9'), findsNothing);

    await app.tap(find.text('Show 12 more'));

    expect(find.text('Shop 20'), findsOneWidget);
    expect(find.textContaining(' more'), findsNothing);
  });

  testApp('the account is that of the last entry, and another can be chosen', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    final cash = app.server.addAccount('Cash');
    app.server.addTemplate(table);
    await openStatement(app);
    await app.waitFor(find.text('Card'));

    await app.tap(find.text('Card'));
    await app.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    await choose(app, csv([rows.first]), check());

    expect(app.server.statements.single.accountId, cash);
    expect(find.text('Cash, Dec 1 to Dec 1'), findsOneWidget);
  });

  testApp('until the accounts are read nothing is said about them', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openStatement(app, isRead: false);

    // The first frame.
    expect(find.text('Choose the file from your bank'), findsOneWidget);
    expect(find.text('Add an account first.'), findsNothing);
    expect(find.text('Choose an account.'), findsNothing);
    expect(find.text('Transactions go to the account'), findsNothing);
    expect(app.canSubmit, isFalse);

    await app.waitFor(find.text('Card'));
    expect(app.canSubmit, isTrue);
  });

  testApp('accounts that are read after the last one are waited for', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openStatement(app);
    final data = app.session.data;
    final Account card = (await tester.runAsync(
      () => data.accounts.firstWhere((accounts) => accounts.isNotEmpty),
    ))!.single;
    final usual = SynchronousFuture(card);

    Future<void> show(List<Account>? accounts) async {
      await tester.pumpWidget(
        VektorApp(
          locale: const Locale('en'),
          themeMode: ThemeMode.light,
          home: StatementChoice(
            data: data,
            timeZone: 'Europe/Berlin',
            accounts: accounts,
            usualAccount: usual,
            accountId: null,
            refusal: null,
            isOffline: false,
            onAccount: (_) {},
            onChoose: (_) {},
          ),
        ),
      );
      await tester.pump();
    }

    await show(null);
    expect(find.byType(ButtonNote), findsNothing);
    expect(app.canSubmit, isFalse);

    await show(const []);
    expect(find.text('Add an account first.'), findsOneWidget);

    await show([card]);
    expect(find.byType(ButtonNote), findsNothing);
    expect(app.canSubmit, isTrue);
  });

  testApp('the last 5 imported files are shown, the last one first', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..importRows.addAll([
        for (final day in [3, 9, 5, 4, 8, 7])
          {
            'id': '00000000-0000-4000-9100-00000000000$day',
            'file_name': 'file-$day.csv',
            'line_count': day,
            'imported_at': '2025-12-0${day}T12:00:00.000Z',
          },
      ]);
    await openStatement(app);
    await app.waitFor(find.text('Imported before'));

    expect(
      tester
          .widgetList<Text>(find.textContaining('.csv'))
          .map((text) => text.data),
      ['file-9.csv', 'file-8.csv', 'file-7.csv', 'file-5.csv', 'file-4.csv'],
    );
  });

  testApp('without accounts a file cannot be chosen', (tester, app) async {
    await openStatement(app);

    await app.waitFor(find.text('Add an account first.'));
    expect(app.canSubmit, isFalse);
  });

  testApp('without a connection a file cannot be chosen, with one again', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));
    expect(
      find.text('Import works when the connection is back.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);

    await app.goOnline();
    await app.settle();
    expect(app.canSubmit, isTrue);
  });

  testApp('the connection is lost while the file is read', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    final hold = Completer<void>();
    (app.parser as HeldRunner).held = hold.future;
    await choose(app, csv([rows.first]), find.text('Reading the file'));
    await app.goOffline();
    hold.complete();

    await app.waitFor(find.text('Server connection needed'));
    expect(app.canSubmit, isFalse);

    await app.goOnline();
    await app.waitFor(find.text('The statement is not checked yet'));
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Import'));
    expect(find.text('The statement is not checked yet'), findsNothing);
  });

  testApp('a cancelled reading sends nothing, and another file can be chosen '
      'at once', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    final hold = Completer<void>();
    final runner = app.parser as HeldRunner..held = hold.future;
    await choose(app, csv([rows.first]), find.text('Reading the file'));

    await app.tap(find.text('Cancel'));
    await app.waitFor(find.text('Choose the file from your bank'));
    runner.held = null;
    await choose(app, csv([rows[1]]), check());
    hold.complete();
    await app.settle();

    expect(app.server.statements.single.lines.single.merchant, 'Pharmacy');
    expect(find.text('Pharmacy'), findsOneWidget);
  });

  testApp('nothing is sent after the import is left', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    final hold = Completer<void>();
    (app.parser as HeldRunner).held = hold.future;
    await choose(app, csv([rows.first]), find.text('Reading the file'));

    // As at the end of the session: the screen is closed without "back".
    Navigator.of(tester.element(find.byType(StatementScreen)))
        .popUntil((route) => route.isFirst);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(StatementScreen), findsNothing);
    hold.complete();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await app.settle();

    expect(app.server.statements, isEmpty);
  });

  testApp('S-28h offline: how old the data is, the expense is in the feed, an '
      'import needs the server', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(app, csv(rows), check());
    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));
    expect(app.canSubmit, isFalse);

    await app.act(tester.binding.handlePopRoute);
    await app.waitFor(find.text('Import works when the connection is back.'));
    expect(app.canSubmit, isFalse);
    expect(app.server.applied.whereType<ImportStatement>(), isEmpty);

    await app.act(tester.binding.handlePopRoute);
    await tester.pumpAndSettle();
    await app.tap(find.text('Feed'));
    await app.waitFor(find.text('Data as of today 13:00'));
    await app.tap(find.byTooltip('Add an expense or income'));
    await app.waitFor(find.text('Amount'));
    await app.act(() => tester.enterText(find.byType(TextField).first, '30'));
    await app.tap(find.text('Save'));
    await app.waitFor(find.textContaining('-30.00'));
  });

  testApp('a sign-out ends the import', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    final hold = Completer<void>();
    (app.parser as HeldRunner).held = hold.future;
    await choose(app, csv([rows.first]), find.text('Reading the file'));

    await tester.runAsync(() => app.auth.signOut(confirmedUnsent: true));
    await app.waitUntil(() => find.text('Login').evaluate().isNotEmpty);
    expect(find.byType(StatementScreen), findsNothing);
    app.server.requests.clear();
    hold.complete();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await app.settle();

    expect(app.server.requests, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testApp('a line whose cells have moved, or whose balance does not match', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(
        {
          ...table,
          'header': 'Date;Text;Amount;Balance',
          'balance': 4,
          'balanceLine': 'last',
        }..remove('balanceAfter'),
      );
    await openStatement(app);
    await choose(
      app,
      csv([
        '2026-12-01;Shop;-1.00;99.00',
        '2026-12-02;Rent;-5.00;94.00',
        '2026-12-03;Invoice; 12;-23.60',
        '2026-12-04;Card;1234;-7.00;57.00',
      ], header: 'Date;Text;Amount;Balance'),
      check(),
    );

    expect(
      find.text(
        'line 4: the balance after it does not match, the amount can be wrong',
      ),
      findsOneWidget,
    );
    expect(
      find.text('line 5: the columns have moved, so the amount is not clear'),
      findsOneWidget,
    );
  });

  testApp('a busy server and a lost answer have words of the import', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table)
      ..busy = ('loginBusy', const {});
    await openStatement(app);
    await choose(
      app,
      csv([rows.first, rows[4]]),
      find.text('Server busy, try again later'),
    );
    expect(find.text('Nothing was recorded.'), findsOneWidget);
    // At the top: below the lines nobody would look for it.
    expect(
      tester.getTopLeft(find.text('Try again')).dy,
      lessThan(tester.getTopLeft(find.text('Not read, will be left out')).dy),
    );
    app.server.busy = null;
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Import the rest'));

    app.server.losesAnswerTo = _commands;
    await app.tap(find.text('Import the rest'));
    await app.waitFor(find.textContaining('may have been imported already'));

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Leave the import?'));
    await app.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Import the rest'));
    await app.waitFor(find.text('1 transaction recorded'));
    expect(app.server.transactions, hasLength(1));
  });

  testApp('a lost answer to the check says that nothing was recorded', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table)
      ..losesAnswerTo = _preview;
    await openStatement(app);

    await choose(app, csv([rows.first]), find.text('Server unavailable'));

    expect(find.text('Nothing was recorded.'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Choose the file from your bank'));
  });

  testApp('a long statement does not forget which lines are shown', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(
      app,
      csv([
        for (var i = 1; i <= 150; i++) '2026-12-01;Shop $i;-$i.00',
        for (var i = 1; i <= 20; i++) '2026-12-32;Bus $i;-1.00',
      ]),
      check(),
    );
    await app.tap(find.text('Show 100 more'));
    await tester.scrollUntilVisible(find.text('Show 12 more'), 1000);
    await app.tap(find.text('Show 12 more'));
    expect(find.textContaining('Bus 20;'), findsOneWidget);

    final list = find.byType(Scrollable);
    await tester.drag(list, const Offset(0, 20000));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bus 20;'), findsNothing);
    await tester.scrollUntilVisible(find.text('Import the rest'), 1000);

    expect(find.textContaining('Bus 20;'), findsOneWidget);
  });

  testApp('the button for more lines keeps the focus', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app);
    await choose(
      app,
      csv([for (var i = 1; i <= 250; i++) '2026-12-01;Shop $i;-$i.00']),
      check(),
    );
    Focus.of(tester.element(find.text('Show 100 more'))).requestFocus();
    await tester.pump();

    for (final next in ['Show 100 more', 'Show 42 more']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      // It is far below the window now.
      final label = find.text(next, skipOffstage: false);
      expect(label, findsOneWidget);
      expect(Focus.of(tester.element(label)).hasPrimaryFocus, isTrue);
    }
  });

  testApp('the name of a file is one line of plain text', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table)
      ..importRows.add({
        'id': '00000000-0000-4000-9100-000000000001',
        'file_name': 'nov\u202Efdp\n.csv',
        'line_count': 1,
        'imported_at': '2025-11-30T12:00:00.000Z',
      });
    await openStatement(app);
    await app.waitFor(find.text('novfdp .csv'));

    await choose(
      app,
      csv([rows.first], name: 'dec\u202Efdp\n.csv'),
      find.text('decfdp .csv'),
    );
    await app.waitFor(check());

    expect(app.server.statements.single.fileName, 'decfdp .csv');
  });

  testApp('a file that is chosen after the screen has gone leaves no copy', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openStatement(app);
    await app.waitUntil(() => app.canSubmit);
    final dialog = Completer<void>();
    app.files
      ..held = dialog.future
      ..next = csv([rows.first]);
    await app.tap(find.text('Choose a file'));

    Navigator.of(tester.element(find.byType(StatementScreen)))
        .popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
    dialog.complete();
    await app.settle();

    expect(app.files.copies, 0);
  });

  testApp('on a wide window the lines are beside the rest', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app, size: const Size(1440, 900));
    await choose(app, csv(rows), check());

    expect(
      tester.getTopLeft(find.text('Not read, will be left out')).dx,
      greaterThan(tester.getTopRight(find.text('Pharmacy')).dx),
    );
    // It scrolls as a whole, the button is after all cards.
    expect(tester.getSize(find.byType(Scrollable)), const Size(1440, 900));
    expect(
      tester.getTopLeft(find.byType(FilledButton)).dy,
      greaterThan(tester.getBottomLeft(find.text('Refund')).dy),
    );
  });
}
