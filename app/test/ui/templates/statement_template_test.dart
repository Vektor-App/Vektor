import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/templates/statement_sample_screen.dart';
import 'package:vektor_app/src/ui/templates/statement_template_screen.dart';
import 'package:vektor_app/src/ui/templates/template_kind_screen.dart';
import 'package:vektor_app/src/ui/templates/templates_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../import/statement_support.dart' hide choose;
import 'statement_template_support.dart';
import 'templates_support.dart';

const _rows = [
  '2026-12-01;Grocery store;-23.60;976.40',
  '2026-12-02;Pharmacy;-8.10;968.30',
  '2026-12-03;Refund;54.00;1022.30',
];
const _header = 'Date;Text;Amount;Balance';

/// Of a template without a header: the number of columns is needed.
const _bare = <String, Object?>{
  'kind': 'statement',
  'fileType': 'csv',
  'fileName': 'december',
  'encoding': 'utf8',
  'separator': 'semicolon',
  'columnCount': 3,
  'decimal': 'point',
  'dateFormat': 'yyyy-MM-dd',
  'date': 1,
  'description': [2],
  'amount': 3,
  'sign': 'minusIsExpense',
};

void main() {
  /// Up to the form with [file].
  Future<void> open(
    AppHarness app,
    ({String name, List<int> bytes}) file,
  ) async {
    app.parser = const PatientRunner();
    await openTemplates(app);
    await newTemplate(app, forStatements: true);
    app.files.next = file;
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.byType(StatementTemplateScreen));
    await app.tester.pumpAndSettle();
  }

  Future<void> save(AppHarness app) async {
    await app.tap(find.text('Save the template'));
    await app.waitFor(find.text('The template is saved'));
    await app.tester.pumpAndSettle();
  }

  Map<String, Object?> saved(AppHarness app) =>
      payloadOf(app, 'saveTemplate')['template']! as Map<String, Object?>;

  /// Chooses [value] in the field [label].
  Future<void> choose(AppHarness app, String label, String value) async {
    await app.tap(choiceOf(label));
    await app.tester.pumpAndSettle();
    await app.tap(find.textContaining(value).last);
    await app.tester.pumpAndSettle();
  }

  testApp('a template is made with a statement of the user', (
    tester,
    app,
  ) async {
    await open(app, csv(_rows, header: _header));

    expect(find.text('december.csv'), findsOneWidget);
    for (final text in ['Dec 1', 'Grocery store', '-23.60', '+54.00']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('3 read, 0 not read'), findsNWidgets(2));
    expect(find.text('Balance on Dec 3'), findsOneWidget);
    expect(find.text('1,022.30, posted'), findsOneWidget);
    expect(find.text('column 3, Amount'), findsOneWidget);

    // A name says more than the header of a table.
    expect(app.canSubmit, isFalse);
    expect(find.textContaining('Fill in: Name in the list.'), findsOneWidget);
    await typeIn(app, 'Name in the list', 'My bank');
    expect(app.canSubmit, isTrue);
    expect(app.server.applied, isEmpty);
    await save(app);

    expect(saved(app), {
      'kind': 'statement',
      'fileType': 'csv',
      'name': 'My bank',
      'header': _header,
      'encoding': 'utf8',
      'separator': 'semicolon',
      'decimal': 'point',
      'dateFormat': 'yyyy-MM-dd',
      'date': 1,
      'description': [2],
      'amount': 3,
      'sign': 'minusIsExpense',
      'balance': 4,
      'balanceLine': 'last',
    });
    expect(find.byType(TemplatesScreen), findsOneWidget);
    await app.waitFor(find.text('My bank'));
    expect(find.text('Statements, CSV'), findsOneWidget);
  });

  testApp('what the file does not say is asked for', (tester, app) async {
    await open(
      app,
      csv([
        '01.02.2026;Shop;5.00;7.00',
        '03.04.2026;Cafe;6.00;8.00',
      ], header: 'Day;Narrative;Value;Total'),
    );

    expect(find.textContaining('read,'), findsNothing);
    expect(
      find.text('Fill in the marked fields to see what is read.'),
      findsOneWidget,
    );
    await typeIn(app, 'Name in the list', 'My bank');
    expect(app.canSubmit, isFalse);

    await choose(app, 'Amount', 'column 3');
    await app.tap(find.widgetWithText(Chip, 'without a minus'));
    await app.waitFor(find.text('2 read, 0 not read'));
    expect(find.text('-5.00'), findsOneWidget);
    expect(app.canSubmit, isTrue);

    await app.tap(find.widgetWithText(Chip, 'with a minus'));
    await app.waitFor(find.text('+5.00'));
    expect(find.textContaining('If something was spent here'), findsOneWidget);
  });

  testApp('the lines that are not read are shown with the reasons', (
    tester,
    app,
  ) async {
    await open(
      app,
      csv([
        '2026-12-01;Shop;-23.60',
        '2026-12-02;Pharmacy;-8.10',
        '2026-12-03;Commission;',
        '2026-12-32;Bus;-1.00',
      ]),
    );

    expect(find.text('2 read, 2 not read'), findsOneWidget);
    expect(find.text('line 4: no amount'), findsOneWidget);
    expect(find.text('2026-12-03;Commission;'), findsOneWidget);
    expect(find.text('line 5: date not recognized'), findsOneWidget);
    expect(find.text('not read'), findsOneWidget);
  });

  testApp('a balance that leaves out lines can be turned off', (
    tester,
    app,
  ) async {
    // The bank writes the balance only after the last line of a day.
    app.server.addTemplate({
      for (final MapEntry(:key, :value) in _bare.entries)
        if (key != 'columnCount') key: value,
      'name': 'My bank',
      'header': 'Date;Text;Amount;Balance',
      'balance': 4,
      'balanceLine': 'last',
    });
    app.parser = const PatientRunner();
    await openTemplates(app);
    await app.tap(find.text('My bank'));
    await app.tap(find.text('Choose a sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv([
      '2026-12-01;Shop;-1.00',
      '2026-12-01;Cafe;-9.00;90.00',
      '2026-12-02;Bus;-2.00',
      '2026-12-02;Tram;-3.00;85.00',
    ], header: 'Date;Text;Amount;Balance');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('2 read, 2 not read'));
    expect(find.text('The column of the balance may not fit'), findsOneWidget);

    await app.tap(find.text('Do not read the balance'));
    await app.waitFor(find.text('4 read, 0 not read'));
    expect(find.text('The column of the balance may not fit'), findsNothing);
  });

  testApp('the columns of a page are marked', (tester, app) async {
    await open(app, (
      name: 'december.pdf',
      bytes: File('test/fixtures/statements/plain.pdf').readAsBytesSync(),
    ));

    expect(find.text('Mark the columns'), findsOneWidget);
    await typeIn(app, 'Name in the list', 'My bank');
    await typeIn(app, 'Recognize by the text on page 1', 'Grocery store');
    await app.waitFor(find.textContaining(' read, '));
    final all = tester.widget<Text>(find.textContaining(' read, ').first).data!;

    // One column more: what the others are does not change.
    await app.tap(find.widgetWithText(Chip, 'column 1'));
    await app.tap(find.text('Split the column'));
    await app.waitFor(find.widgetWithText(Chip, 'column 4'));
    await app.waitFor(find.text(all));
    await app.tap(find.widgetWithText(Chip, 'column 2'));
    await app.tap(find.text('Join with the one before'));
    await app.waitUntil(
      () => find.widgetWithText(Chip, 'column 4').evaluate().isEmpty,
    );
    await app.waitFor(find.text(all));

    // A line that is dragged into the texts takes them apart.
    final line = find.byKey(const ValueKey(2));
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    await app.act(() => tester.drag(line, const Offset(150, 0)));
    await app.waitUntil(() => find.text(all).evaluate().isEmpty);
    await app.tap(find.widgetWithText(Chip, 'column 3'));
    for (var i = 0; i < 20 && find.text(all).evaluate().isEmpty; i++) {
      await app.tap(find.text('Line to the left'));
      await app.waitUntil(
        () => find.text('Reading the sample').evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
    }
    await app.waitFor(find.text(all));

    await save(app);
    expect(saved(app)['fileType'], 'pdf');
    expect(saved(app)['columnStarts'], hasLength(3));
    await app.waitFor(find.text('Statements, PDF'));
  });

  testApp('how many columns there are is taken only from the file', (
    tester,
    app,
  ) async {
    app.server.addTemplate(_bare);
    app.parser = const PatientRunner();
    await openTemplates(app);
    await app.tap(find.text('december'));
    await tester.pumpAndSettle();

    await openMore(app);
    await app.tap(find.widgetWithText(Chip, 'Text'));
    await typeIn(
      app,
      'Text of the template',
      jsonEncode({..._bare, 'columnCount': 5, 'name': 'My bank'}),
    );
    await save(app);
    expect(saved(app)['columnCount'], 3);
    expect(saved(app)['name'], 'My bank');

    // With a file it is counted anew, also after the text.
    await app.waitFor(find.text('My bank'));
    await app.tap(find.text('My bank'));
    await app.tap(find.text('Choose a sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv([
      '2026-12-01;Shop;-1.00;EUR',
      '2026-12-02;Cafe;-9.00;EUR',
    ], header: '');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('2 read, 0 not read'));
    await openMore(app);
    await app.tap(find.widgetWithText(Chip, 'Text'));
    await typeIn(
      app,
      'Text of the template',
      jsonEncode({..._bare, 'columnCount': 9}),
    );
    await app.waitFor(find.text('2 read, 0 not read'));
    await save(app);
    expect(saved(app)['columnCount'], 4);
  });

  testApp('another number of columns than before is said', (tester, app) async {
    app.server.addTemplate(_bare);
    app.parser = const PatientRunner();
    await openTemplates(app);
    await app.tap(find.text('december'));
    await app.tap(find.text('Choose a sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv(['2026-12-01;Shop;-1.00;x'], header: '');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('1 read, 0 not read'));
    expect(
      find.text('The file has 4 columns, the template was made for 3'),
      findsOneWidget,
    );

    await app.tap(find.text('Another sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv([
      '2026-12-01;Shop;-1.00;',
      '2026-12-02;Invoice; 12;-23.60',
    ], header: '');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('1 read, 1 not read'));
    expect(find.textContaining('the template was made for'), findsNothing);
    await save(app);
    expect(saved(app)['columnCount'], 3);
  });

  testApp('the text of a table is read in another way: a file is needed', (
    tester,
    app,
  ) async {
    app.server.addTemplate(_bare);
    await openTemplates(app);
    await app.tap(find.text('december'));
    await tester.pumpAndSettle();
    expect(app.canSubmit, isTrue);
    await openMore(app);
    await app.tap(find.widgetWithText(Chip, 'Text'));

    for (final change in [
      {'separator': 'comma'},
      {'encoding': 'windows1250'},
    ]) {
      await typeIn(
        app,
        'Text of the template',
        jsonEncode({..._bare, ...change}),
      );
      expect(app.canSubmit, isFalse, reason: '$change');
      expect(find.textContaining('Choose a sample file:'), findsOneWidget);
    }

    await typeIn(app, 'Text of the template', jsonEncode(_bare));
    expect(app.canSubmit, isTrue);

    // The names of the columns say it.
    await typeIn(
      app,
      'Text of the template',
      jsonEncode(
        {..._bare, 'header': 'Date;Text;Amount'}..remove('columnCount'),
      ),
    );
    expect(app.canSubmit, isTrue);
  });

  testApp('a template that reads nothing in the file is not saved', (
    tester,
    app,
  ) async {
    app.server.addTemplate(_bare);
    app.parser = const PatientRunner();
    await openTemplates(app);
    await app.tap(find.text('december'));
    await app.tap(find.text('Choose a sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv(['2026-12-01;Shop;none'], header: '');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('0 read, 1 not read'));

    expect(app.canSubmit, isFalse);
    expect(
      find.textContaining('Nothing is read from this file yet.'),
      findsOneWidget,
    );
  });

  testApp('what is changed while a file is read stays', (tester, app) async {
    final runner = app.parser = HeldRunner();
    await openTemplates(app);
    await newTemplate(app, forStatements: true);
    app.files.next = csv(_rows, header: _header);
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.byType(StatementTemplateScreen));
    await typeIn(app, 'Name in the list', 'My bank');

    final hold = Completer<void>();
    runner.held = hold.future;
    await app.tap(find.widgetWithText(Chip, 'without a minus'));
    await app.tap(find.widgetWithText(Chip, 'with a minus'));
    expect(app.canSubmit, isFalse);
    runner.held = null;
    hold.complete();

    await app.waitFor(find.text('3 read, 0 not read'));
    expect(find.text('-23.60'), findsOneWidget);
    await save(app);
    expect(saved(app)['sign'], 'minusIsExpense');
  });

  testApp('an answer about the file before is not taken for another one', (
    tester,
    app,
  ) async {
    final runner = app.parser = HeldRunner();
    await openTemplates(app);
    await newTemplate(app, forStatements: true);
    app.files.next = (
      name: 'december.pdf',
      bytes: File('test/fixtures/statements/plain.pdf').readAsBytesSync(),
    );
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('Mark the columns'));

    final hold = Completer<void>();
    runner.held = hold.future;
    await typeIn(app, 'Recognize by the text on page 1', 'Grocery store');
    runner.held = null;
    await app.tap(find.text('Another sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv(_rows, header: _header);
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('december.csv'));
    await tester.pumpAndSettle();

    // The answer about the first file comes before the one about the second.
    final next = Completer<void>();
    runner.held = next.future;
    hold.complete();
    await app.settle();
    expect(tester.takeException(), isNull);
    expect(find.text('Mark the columns'), findsNothing);
    next.complete();

    await app.waitFor(
      find.text('Could not read the file: the template is for another file'),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Mark the columns'), findsNothing);
  });

  testApp('a template of somebody else is tried on a file first', (
    tester,
    app,
  ) async {
    app.parser = const PatientRunner();
    await openTemplates(app);
    app.files.next = (
      name: 'template.json',
      bytes: utf8.encode(TemplateExport.toPortable(Template.fromJson(_bare))),
    );
    await app.tap(find.text('Import from a file'));
    await app.waitFor(find.byType(StatementTemplateScreen));
    await typeIn(app, 'Name in the list', 'My bank');

    expect(app.canSubmit, isFalse);
    expect(find.textContaining('Choose a sample file:'), findsOneWidget);

    // Its text does not say how many columns there are either.
    await openMore(app);
    await app.tap(find.widgetWithText(Chip, 'Text'));
    await typeIn(
      app,
      'Text of the template',
      jsonEncode({..._bare, 'columnCount': 5, 'name': 'My bank'}),
    );
    expect(app.canSubmit, isFalse);
    await app.tap(find.widgetWithText(Chip, 'Form'));

    await app.tap(find.text('Choose a sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv(['2026-12-01;Shop;-1.00'], header: '');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.text('1 read, 0 not read'));
    await save(app);

    expect(saved(app), {..._bare, 'name': 'My bank'});
    expect(find.byType(TemplatesScreen), findsOneWidget);
  });

  testApp('an exported template has nothing of the user in it', (
    tester,
    app,
  ) async {
    app.server.addTemplate({..._bare, 'name': 'My bank'});
    await openTemplates(app);
    await app.tap(find.text('My bank'));
    await openMore(app);
    await app.tap(find.text('Export to a file'));
    await tester.pumpAndSettle();
    expect(find.textContaining('My bank'), findsNothing);
    await submit(app);
    await app.settle();

    final bytes = app.files.saved['statement-template.json']!;
    expect(utf8.decode(bytes), isNot(contains('My bank')));
  });

  testApp('a template is deleted after a question', (tester, app) async {
    final id = app.server.addTemplate({..._bare, 'name': 'My bank'});
    await openTemplates(app);
    await app.tap(find.text('My bank'));
    await app.tap(find.text('Delete the template'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Recorded transactions stay'), findsOneWidget);
    await submit(app);

    await app.waitFor(find.text('No templates yet'));
    expect(payloadOf(app), {'templateId': id});
  });

  testApp('one can go back from each step', (tester, app) async {
    await openTemplates(app);
    app.parser = const PatientRunner();
    await newTemplate(app, forStatements: true);
    expect(find.byType(StatementSampleScreen), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplateKindScreen), findsOneWidget);
    await submit(app);
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplatesScreen), findsOneWidget);
  });

  testApp('a file that cannot be opened makes no template', (
    tester,
    app,
  ) async {
    app.parser = const PatientRunner();
    await openTemplates(app);
    await newTemplate(app, forStatements: true);

    for (final (bytes, text) in [
      (const [10], 'There is no text in this file'),
      ('%PDF-1.7 broken'.codeUnits, 'it is damaged'),
      (List.filled(20000001, 32), 'File too large'),
    ]) {
      app.files.next = (name: 'december.csv', bytes: bytes);
      await submit(app);
      await app.waitFor(find.textContaining(text));
    }
    expect(find.byType(StatementTemplateScreen), findsNothing);
    expect(app.files.copies, 0);

    app.files.next = (
      name: 'december.pdf',
      bytes: File('test/fixtures/statements/password_aes256.pdf')
          .readAsBytesSync(),
    );
    await submit(app);
    await app.waitFor(find.text('Open the file'));
    await typeIn(app, 'Password of the file', 'x');
    await submit(app);
    await app.waitFor(find.textContaining('Wrong password'));
    await typeIn(app, 'Password of the file', 'пароль-1');
    await submit(app);
    await app.waitFor(find.byType(StatementTemplateScreen));
  });

  testApp('first comes what the user has to say, the rest is what the file '
      'has said', (tester, app) async {
    await open(
      app,
      csv([
        '2026-12-01;Shop;Food;5.00',
        '2026-12-02;Cafe;Food;6.00',
      ], header: 'Date;Text;Kind;Amount'),
    );
    double topOf(Finder finder) => tester.getTopLeft(finder).dy;

    expect(
      find.text(
        'Fill in: Name in the list, Description, An expense is written.',
      ),
      findsOneWidget,
    );
    final tops = [
      topOf(find.text('Name in the list')),
      topOf(find.text('An expense is written')),
      topOf(find.text('What is recognized')),
      topOf(find.text('Date')),
      topOf(find.text('More settings')),
    ];
    expect(tops, [...tops]..sort());
    for (final label in ['Encoding', 'Decimal sign', 'Export to a file']) {
      expect(find.text(label), findsNothing);
    }

    // What is filled in stays where it was.
    await app.tap(find.widgetWithText(Chip, 'without a minus'));
    await app.waitUntil(
      () => find
          .text('Fill in: Name in the list, Description.')
          .evaluate()
          .isNotEmpty,
    );
    expect(
      topOf(find.text('An expense is written')),
      lessThan(topOf(find.text('What is recognized'))),
    );

    await openMore(app);
    for (final label in ['Encoding', 'Decimal sign', 'Export to a file']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testApp('a field that is wrong is not hidden', (tester, app) async {
    await open(app, csv(['01/02/2026;Shop;-5.00'], header: 'Date;Text;Amount'));

    expect(find.text('Date format'), findsOneWidget);
    expect(find.text('Encoding'), findsNothing);
  });

  testApp('at the button it says why nothing can be saved', (
    tester,
    app,
  ) async {
    await open(
      app,
      csv(['2026-12-01;Shop;-1.00 USD'], header: 'Date;Text;Amount'),
    );
    await typeIn(app, 'Name in the list', 'My bank');
    await app.tap(find.widgetWithText(Chip, 'with a minus'));
    await app.waitFor(find.textContaining('0 read'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        '0 read, 1 not read\n'
        'Every line is in another currency. The account is in EUR.',
      ),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
  });

  testApp('several currencies are a question', (tester, app) async {
    await open(
      app,
      csv([
        '2026-12-01;Shop;-4.00;PLN;-1.00;EUR',
      ], header: 'Date;Text;Amount;Currency;Charged;Account currency'),
    );
    await typeIn(app, 'Name in the list', 'My bank');

    expect(find.text('Several columns have a currency'), findsOneWidget);
    expect(app.canSubmit, isFalse);

    await choose(app, 'Amount', 'column 5');
    await app.tap(find.widgetWithText(Chip, 'with a minus'));
    await app.waitFor(find.textContaining('1 read, 0 not read'));
    await tester.pumpAndSettle();
    expect(find.text('Several columns have a currency'), findsOneWidget);
    // Zlotys would be saved as euros.
    expect(app.canSubmit, isFalse);
    expect(find.text('1 read, 0 not read\nFill in: Currency.'), findsOneWidget);
    expect(find.text('Fill in this field.'), findsOneWidget);

    await choose(app, 'Currency', 'column 6');
    await app.waitUntil(
      () =>
          find.text('Several columns have a currency').evaluate().isEmpty &&
          app.canSubmit,
    );
    await save(app);
    expect(saved(app), containsPair('amount', 5));
    expect(saved(app), containsPair('currency', 6));
  });

  testApp('several currencies in another file are a question of a saved '
      'template too', (tester, app) async {
    const header = 'Date;Text;Amount;Currency;Charged;Account currency';
    app.server.addTemplate(
      {..._bare, 'header': header, 'name': 'My bank'}..remove('columnCount'),
    );
    app.parser = const PatientRunner();
    await openTemplates(app);
    await app.tap(find.text('My bank'));
    await tester.pumpAndSettle();
    expect(app.canSubmit, isTrue);
    expect(find.textContaining('To change the columns'), findsNWidgets(3));

    // The first file has nothing in the last column.
    for (final (button, row, canSubmit) in [
      ('Choose a sample file', '2026-12-01;Shop;-4.00;PLN;-1.00;', true),
      ('Another sample file', '2026-12-05;Cafe;-4.00;PLN;-1.00;EUR', false),
    ]) {
      await app.tap(find.text(button));
      await tester.pumpAndSettle();
      app.files.next = csv([row], header: header);
      await app.tap(find.text('Choose a file'));
      await app.waitFor(find.text(row.split(';')[1]));
      await tester.pumpAndSettle();

      expect(app.canSubmit, canSubmit, reason: button);
    }
    expect(find.textContaining('Fill in: Currency.'), findsOneWidget);
    expect(find.textContaining('To change the columns'), findsNothing);

    // Nor as a text.
    await openMore(app);
    await app.tap(find.widgetWithText(Chip, 'Text'));
    await tester.pumpAndSettle();
    expect(app.canSubmit, isFalse);
  });

  testApp('a header is seen before it is saved, and only names of columns are '
      'one by themselves', (tester, app) async {
    await open(
      app,
      csv([
        'Клиент;Иванов Иван;',
        '2026-12-01;Shop;-1.00',
      ], header: 'Date;Details;Amount'),
    );
    const note = 'This text is saved on the server';
    expect(find.text('Date;Details;Amount'), findsOneWidget);
    expect(find.textContaining(note), findsOneWidget);
    expect(find.text('Encoding'), findsNothing);
    await typeIn(app, 'Name in the list', 'My bank');
    await save(app);
    expect('${app.server.applied}', isNot(contains('Иванов')));
    expect(saved(app)['header'], 'Date;Details;Amount');

    // A file without such a row does not bring one into a saved template either.
    await app.waitFor(find.text('My bank'));
    await app.tap(find.text('My bank'));
    await app.tap(find.text('Choose a sample file'));
    await tester.pumpAndSettle();
    app.files.next = csv([
      '2026-12-01;Shop;-1.00',
    ], header: 'Клиент;Иванов Иван;');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.textContaining('1 read, 1 not read'));
    await save(app);
    expect('${app.server.applied}', isNot(contains('Иванов')));
    expect(saved(app)['header'], 'Date;Details;Amount');
  });

  testApp('a header that can be of the user is warned about', (
    tester,
    app,
  ) async {
    await open(
      app,
      csv([
        'Клиент;Иванов Иван;Счёт',
        '2026-12-01;Shop;-1.00',
      ], header: 'Date;Details;Amount'),
    );
    const warning = 'Check that your name or account number is not here';
    await typeIn(app, 'Name in the list', 'My bank');
    expect(find.text(warning), findsNothing);

    await choose(app, 'Recognize by the header', 'Клиент;Иванов Иван;Счёт');
    await app.waitUntil(() => app.canSubmit);
    expect(find.text(warning), findsOneWidget);
    expect(find.textContaining('“There is no such row'), findsOneWidget);

    await choose(app, 'Recognize by the header', 'There is no such row');
    await app.waitUntil(() => find.text(warning).evaluate().isEmpty);
  });

  testApp('a column that looks like the balance is said', (tester, app) async {
    await open(app, csv(_rows, header: _header));
    expect(find.textContaining('seems to have a column'), findsNothing);

    await app.tap(find.widgetWithText(Chip, 'do not read'));
    await app.waitFor(find.textContaining('seems to have a column'));
  });

  testApp('only what the user has changed is asked about', (tester, app) async {
    await open(app, csv(_rows, header: _header));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplatesScreen), findsOneWidget);

    await newTemplate(app, forStatements: true);
    app.files.next = csv(_rows, header: _header);
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.byType(StatementTemplateScreen));
    await typeIn(app, 'Name in the list', 'My bank');
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Leave the form?'));
  });

  testApp('a table that is wider than the screen says so', (tester, app) async {
    final page = (
      name: 'december.pdf',
      bytes: File('test/fixtures/statements/plain.pdf').readAsBytesSync(),
    );
    await open(app, page);
    expect(find.textContaining('move it sideways'), findsOneWidget);
    expect(
      tester.widget<RawScrollbar>(find.byType(RawScrollbar)).thumbVisibility,
      isTrue,
    );
    final amount = find.text('-23.60');
    expect(tester.getRect(amount).left, greaterThan(376));

    await app.tap(find.widgetWithText(Chip, 'column 3'));
    await tester.pumpAndSettle();
    expect(tester.getRect(amount).right, lessThan(376));

    // Beside the form there is room for all of it.
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.textContaining('move it sideways'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Mark the columns')).dx,
      greaterThan(tester.getTopRight(find.text('Save the template')).dx),
    );
    expect(tester.getRect(find.text('Save the template')).bottom < 800, isTrue);
  });

  testApp('without a connection what is filled in stays', (tester, app) async {
    await open(app, csv(_rows, header: _header));
    await typeIn(app, 'Name in the list', 'My bank');
    await app.goOffline();
    await app.tap(find.text('Save the template'));
    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.applied, isEmpty);

    await app.goOnline();
    await save(app);
    expect(saved(app)['name'], 'My bank');
  });
}
