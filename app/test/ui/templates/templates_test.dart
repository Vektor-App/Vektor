import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/parse/bank_text.dart';
import 'package:vektor_app/src/parse/own_words.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/templates/import_screen.dart';
import 'package:vektor_app/src/ui/templates/sample_card.dart';
import 'package:vektor_app/src/ui/templates/template_screen.dart';
import 'package:vektor_app/src/ui/templates/templates_screen.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';
import '../../support/fake_server.dart';
import 'templates_support.dart';

const _transfer = 'Bizum 40.00 EUR';

void main() {
  Future<List<String>> samplesOf(AppHarness app, String id) async =>
      (await app.tester.runAsync(() => app.session.data.samplesOf(id)))!;

  testApp('without templates it says what one is for', (tester, app) async {
    await openTemplates(app);

    expect(find.text('No templates yet'), findsOneWidget);
  });

  testApp('S-18 a pasted text shows at once what is recognized, and only the '
      'rules are saved', (tester, app) async {
    await openTemplates(app);
    await startFrom(app, purchase);

    await app.waitFor(find.text('-23.60'));
    expect(find.text('Grocery Store'), findsOneWidget);
    expect(find.text('1,684.20, available'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(find.text('Say which app sends the notifications.'), findsOneWidget);

    await typeIn(app, 'App', 'com.bank');
    await submit(app);
    await app.waitFor(find.text('The template is saved'));

    expect(find.byType(TemplatesScreen), findsOneWidget);
    await app.waitFor(find.text('com.bank'));
    expect(payloadOf(app), {'template': templateOf(purchase)});
    final sent = jsonEncode(app.server.applied);
    for (final word in ['Grocery', '23.60', '1,684']) {
      expect(sent, isNot(contains(word)));
    }
    expect(await samplesOf(app, app.server.templates.keys.single), [purchase]);
  });

  testApp('S-18 a change of a field changes the preview at once', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, purchase);
    await app.waitFor(find.text('-23.60'));

    await typeIn(app, 'Right after an amount', 'PLN');
    await app.waitFor(find.text('Not recognized'));
    expect(find.text('-23.60'), findsNothing);
    expect(find.textContaining('There is no clear amount.'), findsOneWidget);

    await typeIn(app, 'Right after an amount', 'EUR');
    await app.waitFor(find.text('-23.60'));

    await app.tap(find.text('Posted'));
    await app.waitFor(find.text('1,684.20, posted'));

    await typeIn(app, 'It is a hold if the text has', 'foo, purchase');
    await app.waitFor(find.text('On hold: the bank has not posted it yet'));

    await typeIn(app, 'Skip if the text has', 'grocery');
    await app.waitFor(find.textContaining('so it is not a transaction'));
  });

  testApp('what stands around an amount also stands around the balance', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, purchase);
    await typeIn(app, 'App', 'com.bank');
    await typeIn(app, 'Right after an amount', 'zł');
    await app.waitFor(find.text('Not recognized'));
    await submit(app);
    await app.tap(find.text('Save anyway'));
    await app.waitFor(find.text('The template is saved'));

    final body = payloadOf(app)['template']! as Map;
    for (final rule in ['amount', 'balance']) {
      expect(body[rule], endsWith(r'\s*zł'));
    }
  });

  testApp('a text without a clear amount gives a form that can be corrected', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, 'Purchase 5.00 EUR or 6.00 EUR');

    await app.waitFor(find.text('Not recognized'));
    expect(app.field('Right before an amount'), findsOneWidget);
  });

  testApp('a word that is explained is at once in the text of the template', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, _transfer);
    await app.tap(find.widgetWithText(Chip, 'Text'));
    await app.tap(find.widgetWithText(Chip, 'Bizum'));
    await app.tap(find.text('Money was spent'));
    await app.waitFor(find.text('-40.00'));

    expect(
      tester
          .widget<TextField>(app.field('Text of the template'))
          .controller!
          .text,
      contains('Bizum'),
    );
  });

  testApp('a saved template is opened with its samples', (tester, app) async {
    final id = app.server.addTemplate(templateOf(purchase));
    final card = app.server.addAccount('Card');
    app.server.addSource(
      'com.bank',
      deviceId: annaDevice,
      appLabel: 'My bank',
      templateId: id,
      accountId: card,
    );
    await openTemplates(app);
    await app.waitFor(find.text('My bank'));
    expect(find.text('Card'), findsOneWidget);
    expect(find.text('No templates yet'), findsNothing);

    await app.tap(find.text('My bank'));
    await app.tap(find.text('Paste a notification'));
    await typeIn(app, 'Text of the notification', purchase);
    await submit(app);
    await app.waitFor(find.text('-23.60'));
    await submit(app);
    await app.waitFor(find.text('The template is saved'));
    expect(payloadOf(app)['templateId'], id);

    await app.tap(find.text('My bank'));
    await app.waitFor(find.text('-23.60'));
    expect(app.field('App'), findsOneWidget);
  });

  testApp('one template is tried on several texts', (tester, app) async {
    await openTemplates(app);
    await startFrom(app, purchase);
    expect(find.text('Remove this sample'), findsNothing);

    Future<void> add(String text) async {
      await app.tap(find.text('Another sample'));
      await app.waitFor(find.text('Paste a text.'));
      await typeIn(app, 'Text of the notification', text);
    }

    await add(purchase);
    expect(find.text('This text is there already.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await typeIn(
      app,
      'Text of the notification',
      'a' * (maxBankTextLength + 1),
    );
    expect(
      find.text('This is longer than a notification. Paste only its text.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
    await typeIn(app, 'Text of the notification', 'Refund 7.00 EUR');
    await submit(app);
    await app.waitFor(find.text('7.00'));
    expect(find.text('-23.60'), findsOneWidget);

    await app.tap(find.text('Remove this sample').first);
    await app.waitUntil(() => find.text('-23.60').evaluate().isEmpty);
    expect(find.text('7.00'), findsOneWidget);
    await typeIn(app, 'App', 'com.bank');
    await submit(app);
    await app.waitFor(find.text('The template is saved'));

    expect(await samplesOf(app, app.server.templates.keys.single), [
      'Refund 7.00 EUR',
    ]);
  });

  testApp('a word is allowed only by the user, who is told of names', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, _transfer);
    await app.waitFor(find.widgetWithText(Chip, 'Bizum'));
    expect(
      find.textContaining('Vektor does not know these words'),
      findsOneWidget,
    );

    await app.tap(find.widgetWithText(Chip, 'Bizum'));
    await app.waitFor(find.text('What does “Bizum” mean?'));
    expect(find.text('Not for names'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.widgetWithText(Chip, 'Bizum'));

    await app.tap(find.widgetWithText(Chip, 'Bizum'));
    await app.tap(find.text('Money was spent'));
    await app.waitFor(find.text('-40.00'));
    expect(find.widgetWithText(Chip, 'Bizum'), findsNothing);

    await app.tap(find.byTooltip('Remove “Bizum”'));
    await app.waitFor(find.text('Not recognized'));
    expect(find.byTooltip('Remove “Bizum”'), findsNothing);

    await app.tap(find.widgetWithText(Chip, 'Bizum'));
    await app.tap(find.text('Money came in'));
    await app.waitFor(find.text('40.00'));
    await typeIn(app, 'App', 'com.bank');
    await submit(app);
    await app.waitFor(find.text('The template is saved'));

    expect((payloadOf(app)['template']! as Map)['knownWords'], ['Bizum']);
  });

  testApp('a word that says nothing of the money still needs a sign', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, _transfer);
    await app.tap(find.widgetWithText(Chip, 'Bizum'));
    await app.tap(find.text('Nothing about the money'));

    await app.waitFor(
      find.textContaining('It is not clear whether money was spent'),
    );
    expect(find.text('-40.00'), findsNothing);
    expect(find.text('40.00'), findsNothing);
  });

  testApp('where only the sign is missing, a word can only give it', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, 'Transfer 40.00 EUR');
    await app.tap(find.widgetWithText(Chip, 'Transfer'));
    await app.waitFor(find.text('Money was spent'));
    expect(find.text('Nothing about the money'), findsNothing);

    await app.tap(find.text('Money was spent'));
    await app.waitFor(find.text('-40.00'));
  });

  testApp('the place of a shop is read only after a warning', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, 'Purchase 5.00 EUR\ngrocery store');
    await app.tap(find.text('“grocery store” is the name of a shop'));
    await app.waitFor(find.text('A refusal can be taken for a purchase'));
    await app.tap(find.text('Do not read'));
    await app.waitFor(find.text('Not recognized'));

    await app.tap(find.widgetWithText(Chip, 'grocery'));
    await app.waitFor(find.text('Not for names'));
    await app.tap(find.text('The name of a shop or a person'));
    await app.waitFor(find.text('grocery store'));
    await app.tap(find.text('Read it as a shop'));
    await app.waitFor(find.text('-5.00'));
    expect(find.text('grocery store'), findsOneWidget);

    await app.tap(find.text('Read only clear names'));
    await app.waitFor(find.text('Not recognized'));
    expect(find.text('Any name is read as a shop'), findsNothing);
  });

  testApp('S-18a the text of a template is the same template, and nothing '
      'wrong is saved', (tester, app) async {
    final body = templateOf(purchase);
    app.server.addTemplate(body);
    await openTemplates(app);
    await app.tap(find.text('com.bank'));
    await app.waitFor(find.widgetWithText(Chip, 'Text'));
    await app.tap(find.widgetWithText(Chip, 'Text'));

    String shown() => tester
        .widget<TextField>(app.field('Text of the template'))
        .controller!
        .text;
    expect(jsonDecode(shown()), body);

    for (final (text, error) in [
      (
        '{',
        'This is not a template: check the brackets, the quotes and the '
            'commas.',
      ),
      (
        '[1]',
        'This is not a template: check the brackets, the quotes and the '
            'commas.',
      ),
      (jsonEncode({...body, 'amount': 5}), 'Correct this: amount.'),
      (jsonEncode({...body, 'account': 'x'}), 'Correct this: account.'),
      (jsonEncode(statementTemplate.toJson()), 'Correct this: kind.'),
      (jsonEncode({...body, 'amount': '(?<amount>'}), 'Correct this: amount.'),
      (
        '{"a": "${'x' * maxTemplateBytes}"}',
        'This is not a template: check '
            'the brackets, the quotes and the commas.',
      ),
    ]) {
      await typeIn(app, 'Text of the template', text);

      expect(find.text(error), findsWidgets, reason: error);
      expect(app.canSubmit, isFalse);
    }

    await typeIn(
      app,
      'Text of the template',
      jsonEncode({...body, 'amount': r'(?<amount>\d+)', 'holdIf': 'a.*b'}),
    );
    expect(app.canSubmit, isTrue);
    await app.tap(find.widgetWithText(Chip, 'Form'));
    // The amount and the hold.
    await app.waitFor(find.text('Written by hand. Change it in “Text”.'));
    expect(
      find.text('Written by hand. Change it in “Text”.'),
      findsNWidgets(2),
    );
    expect(app.field('Right before an amount'), findsNothing);
    expect(app.field('Skip if the text has'), findsOneWidget);
    await submit(app);
    await app.waitFor(find.text('The template is saved'));

    expect((payloadOf(app)['template']! as Map)['holdIf'], 'a.*b');
  });

  testApp('a word does not take the place of a text that is not finished', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, _transfer);
    await app.tap(find.widgetWithText(Chip, 'Text'));
    await typeIn(app, 'Text of the template', '{');

    bool isEnabled(String label) =>
        tester.widget<Chip>(find.widgetWithText(Chip, label)).onTap != null;
    expect(isEnabled('Bizum'), isFalse);
    expect(isEnabled('Form'), isFalse);
  });

  testApp('on a phone the app is chosen from the list', (tester, app) async {
    app.notifications = FakeNotificationChannel(
      apps: const [
        AppInfo(package: 'com.bank', appLabel: 'My bank'),
        AppInfo(package: 'com.chat', appLabel: 'Chat'),
      ],
    );
    await openTemplates(app);
    await startFrom(app, purchase);
    await app.tap(find.text('Choose'));
    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(TemplateScreen));

    expect(find.text('My bank'), findsOneWidget);
    await submit(app);
    await app.waitFor(find.text('The template is saved'));
    expect((payloadOf(app)['template']! as Map)['package'], 'com.bank');
  });

  testApp('S-18 all of the file is shown before it is saved', (
    tester,
    app,
  ) async {
    final template = OwnWords.add(
      TemplateDraft.fromText(purchase, package: 'com.bank'),
      'Anna',
      WordMeaning.expense,
    );
    app.server.addTemplate(template.toJson());
    await openTemplates(app);
    await app.tap(find.text('com.bank'));
    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('Save the file'));

    app.files.isCancelling = true;
    await submit(app);
    expect(find.text('Save the file'), findsOneWidget);
    app.files
      ..isCancelling = false
      ..error = const FormatException();
    await submit(app);
    await app.waitFor(find.text('The file is not saved'));
    app.files.error = null;
    await submit(app);
    await app.waitFor(find.text('The file is saved'));

    final content = utf8.decode(app.files.saved['com.bank.json']!);
    expect(content, isNot(contains('Anna')));
    expect(TemplateExport.fromPortable(content).toJson(), templateOf(purchase));
    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text(content));
  });

  void chooseFile(AppHarness app, String content) =>
      app.files.next = (name: 'bank.json', bytes: utf8.encode(content));

  final portable = TemplateExport.toPortable(
    TemplateDraft.fromText(purchase, package: 'com.bank'),
  );

  testApp('S-18 a template from a file asks for an account', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    final pillow = app.server.addAccount('Pillow', type: 'savings');
    chooseFile(app, portable);
    await openTemplates(app);
    await app.tap(find.text('Import from a file'));
    await app.waitFor(find.text('Choose an account.'));
    expect(app.canSubmit, isFalse);
    expect(app.server.applied, isEmpty);

    await app.tap(find.text('Choose'));
    await app.tap(find.text('Pillow'));
    await app.waitFor(find.text('Add the template'));
    await submit(app);
    await app.waitFor(find.text('The template is added'));

    expect(payloadOf(app, 'saveTemplate')['template'], templateOf(purchase));
    expect(payloadOf(app, 'saveNotificationSource'), {
      'package': 'com.bank',
      'appLabel': 'com.bank',
      'templateId': app.server.templates.keys.single,
      'accountId': pillow,
      'silenceDays': 3,
      'warningHidden': false,
    });
    await app.waitFor(find.text('Pillow'));
  });

  testApp('the only account is chosen, a second template says so', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(templateOf(purchase));
    app.notifications = FakeNotificationChannel(
      apps: const [AppInfo(package: 'com.bank', appLabel: 'My bank')],
    );
    chooseFile(app, portable);
    await openTemplates(app);
    await app.tap(find.text('Import from a file'));
    await app.waitFor(find.text('There is a template for this app already'));
    expect(find.text('Card'), findsOneWidget);
    await expectTogether(
      tester,
      'Card',
      'There is a template for this app already',
    );
    await submit(app);
    await app.waitFor(find.text('The template is added'));

    await app.waitFor(find.text('My bank'));
    expect(app.server.templates, hasLength(2));
  });

  testApp('without an account there is nothing to use it for', (
    tester,
    app,
  ) async {
    chooseFile(app, portable);
    await openTemplates(app);
    await app.tap(find.text('Import from a file'));

    await app.waitFor(find.text('Add an account first.'));
    expect(app.canSubmit, isFalse);
  });

  testApp('S-18b a file that is not a template changes nothing', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openTemplates(app);
    chooseFile(app, '{"vektorTemplate": 2}');
    await app.tap(find.text('Import from a file'));
    await app.waitFor(find.text('Template not read'));

    for (final content in [
      'x' * (maxTemplateBytes + 1),
      portable.replaceFirst('"amount"', '"amounts"'),
    ]) {
      chooseFile(app, content);
      await submit(app);
      await app.settle();
      expect(find.text('Template not read'), findsOneWidget);
    }
    app.files.next = null;
    await submit(app);
    expect(find.text('Template not read'), findsOneWidget);
    expect(app.server.applied, isEmpty);

    chooseFile(app, portable);
    await submit(app);
    await app.waitFor(find.text('Add the template'));
  });

  testApp('nothing happens when no file is chosen', (tester, app) async {
    await openTemplates(app);
    await app.tap(find.text('Import from a file'));
    await app.settle();

    expect(find.byType(TemplatesScreen), findsOneWidget);
    expect(find.text('No templates yet'), findsOneWidget);
  });

  testApp('S-18c a template is deleted after a question', (tester, app) async {
    final id = app.server.addTemplate(templateOf(purchase));
    await openTemplates(app);
    await app.tap(find.text('com.bank'));
    await app.tap(find.text('Paste a notification'));
    await typeIn(app, 'Text of the notification', purchase);
    await submit(app);
    await app.waitFor(find.text('-23.60'));
    await submit(app);
    await app.waitFor(find.text('The template is saved'));
    await app.tap(find.text('com.bank'));
    await app.tap(find.text('Delete the template'));
    await app.waitFor(find.text('Delete the template?'));
    expect(find.textContaining('Recorded transactions stay.'), findsOneWidget);
    await submit(app);

    await app.waitFor(find.text('No templates yet'));
    expect(find.text('The template is deleted'), findsOneWidget);
    expect(payloadOf(app), {'templateId': id});
    expect(await samplesOf(app, id), isEmpty);
  });

  testApp('a new template whose answer is lost is not added twice', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, purchase);
    await typeIn(app, 'App', 'com.bank');
    app.server.losesAnswerTo = 'POST /v1/commands';
    await submit(app);
    await app.waitFor(find.textContaining('It may have been saved already.'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The template may have been saved already'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Try again'));
    await submit(app);
    await app.waitFor(find.text('The template is saved'));

    expect(app.server.templates, hasLength(1));
    expect(await samplesOf(app, app.server.templates.keys.single), [purchase]);
  });

  testApp('one that another device has deleted cannot be saved', (
    tester,
    app,
  ) async {
    app.server.addTemplate(templateOf(purchase));
    await openTemplates(app);
    await app.tap(find.text('com.bank'));
    await app.tap(find.text('Posted'));
    app.server.commandRefusal = ('notFound', const {});
    await submit(app);

    await app.waitFor(find.text('This template was deleted on another device'));
    expect(app.canSubmit, isFalse);
  });

  testApp('without a connection the templates are only read', (
    tester,
    app,
  ) async {
    app.server.addTemplate(templateOf(purchase));
    await openTemplates(app);
    await app.goOffline();
    await app.waitFor(
      find.text('Templates can be changed only with a connection.'),
    );

    expect(app.canSubmit, isFalse);
    expect(find.text('com.bank'), findsOneWidget);
  });

  const hidden = 'Purchase 5.00 EUR card *1234 grocery balance 95.00 EUR';

  testApp('S-18 the name of a shop that cannot be found is not saved, and the '
      'app says so', (tester, app) async {
    await openTemplates(app);
    await startFrom(app, hidden);
    await app.tap(find.widgetWithText(Chip, 'grocery'));
    await app.tap(find.text('The name of a shop or a person'));
    await app.waitFor(find.text('Vektor cannot find the shop here'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Not for names'));

    await app.tap(find.text('The name of a shop or a person'));
    await app.tap(find.text('Back to the template'));
    await app.waitFor(
      find.text(
        '“grocery” is a name: enter such transactions by hand, or paste '
        'another sample.',
      ),
    );
    expect(find.byType(TemplateScreen), findsOneWidget);
    // It is not asked about again.
    expect(find.widgetWithText(Chip, 'grocery'), findsNothing);
    expect(find.textContaining('Tap a word'), findsNothing);
    expect(find.text('Your words'), findsNothing);
    await typeIn(app, 'App', 'com.bank');
    await app.tap(find.text('Save the template'));
    await app.tap(find.text('Save anyway'));
    await app.waitFor(find.text('The template is saved'));

    expect(jsonEncode(app.server.applied), isNot(contains('grocery')));
  });

  testApp('a word is not in the place of a shop that is somewhere else', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, 'Purchase 5.00 EUR\ngrocery store. Bizum');
    await app.waitFor(find.text('“grocery store” is the name of a shop'));
    await app.tap(find.widgetWithText(Chip, 'Bizum'));
    await app.tap(find.text('The name of a shop or a person'));

    await app.waitFor(find.text('Vektor cannot find the shop here'));
  });

  testApp('S-18 a wrong answer about a word is named, and is taken back at the '
      'sample', (tester, app) async {
    await openTemplates(app);
    await startFrom(app, hidden);
    await app.tap(find.widgetWithText(Chip, 'grocery'));
    await app.tap(find.text('Money came in'));

    await app.waitFor(
      find.textContaining(
        '“Purchase” means an expense, and you have marked “grocery” as an '
        'income.',
      ),
    );
    // No other word would help.
    expect(find.widgetWithText(Chip, 'card'), findsNothing);
    final sample = find.ancestor(
      of: find.byTooltip('Remove “grocery”'),
      matching: find.byType(SampleCard),
    );
    expect(sample, findsOneWidget);
    expect(find.text('Your words'), findsNothing);

    await app.tap(find.byTooltip('Remove “grocery”'));
    await app.waitFor(find.widgetWithText(Chip, 'grocery'));
  });

  testApp('a word that no sample has is in the form', (tester, app) async {
    final id = app.server.addTemplate(
      OwnWords.add(
        TemplateDraft.fromText(purchase, package: 'com.bank'),
        'Bizum',
        WordMeaning.expense,
      ).toJson(),
    );
    await openTemplates(app);
    await tester.runAsync(() => app.session.db.saveSamples(id, [purchase]));
    await app.tap(find.text('com.bank'));
    await app.waitFor(find.text('-23.60'));

    expect(find.text('Your words'), findsOneWidget);
    expect(find.byTooltip('Remove “Bizum”'), findsOneWidget);
  });

  testApp('S-18 a template that does not read its sample is saved only after a '
      'warning', (tester, app) async {
    await openTemplates(app);
    await startFrom(app, _transfer);
    await typeIn(app, 'App', 'com.bank');

    await app.tap(find.text('Save the template'));
    await app.waitFor(find.text('This sample is not recognized'));
    await tester.pumpAndSettle();
    expect(find.text(_transfer), findsOneWidget);
    expect(app.server.applied, isEmpty);
    await app.tap(find.text('Correct the template'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplateScreen), findsOneWidget);
    expect(find.text('Not recognized').hitTestable(), findsOneWidget);

    await app.tap(find.text('Save the template'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Save anyway'));
    await app.waitFor(find.text('Try again'));
    await submit(app);
    await app.waitFor(find.text('The template is saved'));
    expect(app.server.templates, hasLength(1));
  });

  testApp('a sample that is not about money needs no question', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, purchase);
    await typeIn(app, 'App', 'com.bank');
    await app.tap(find.text('Another sample'));
    await typeIn(app, 'Text of the notification', 'Payment 5.00 EUR declined');
    await submit(app);
    await app.waitFor(find.textContaining('says that no money has moved'));
    await app.tap(find.text('Save the template'));
    await app.waitFor(find.text('The template is saved'));
  });

  testApp('changes are not lost without a question', (tester, app) async {
    app.server.addTemplate(templateOf(purchase));
    await openTemplates(app);
    await app.tap(find.text('com.bank'));
    await app.waitFor(find.byType(TemplateScreen));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplateScreen), findsNothing);
    expect(find.text('Leave the form?'), findsNothing);

    Future<void> leave() async {
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('The template is not saved'));
    }

    await app.tap(find.text('com.bank'));
    await app.tap(find.text('Posted'));
    await leave();
    await app.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    await app.tap(find.widgetWithText(Chip, 'Available'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplateScreen), findsNothing);

    await app.tap(find.text('com.bank'));
    await app.tap(find.text('Paste a notification'));
    await typeIn(app, 'Text of the notification', purchase);
    await submit(app);
    await app.waitFor(find.text('-23.60'));
    await leave();
    await app.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplatesScreen), findsOneWidget);

    await app.tap(find.text('com.bank'));
    await app.tap(find.widgetWithText(Chip, 'Text'));
    await typeIn(app, 'Text of the template', '{');
    expect(
      find.text('Correct the text to go back to the form.'),
      findsOneWidget,
    );
    await leave();
    await app.tap(find.text('Leave'));
    await tester.pumpAndSettle();

    await startFrom(app, purchase);
    await leave();
  });

  testApp('the list has the name of the app that was chosen', (
    tester,
    app,
  ) async {
    app.notifications = FakeNotificationChannel(
      apps: const [AppInfo(package: 'com.bank', appLabel: 'My bank')],
    );
    app.server.addTemplate(templateOf(purchase));
    await openTemplates(app);

    await app.waitFor(find.text('My bank'));
    expect(find.text('com.bank'), findsNothing);
    expect(
      find.text('The account is chosen in “Bank notifications”'),
      findsOneWidget,
    );
  });

  testApp('the list has the name that the app has on this device', (
    tester,
    app,
  ) async {
    final id = app.server.addTemplate(templateOf(purchase));
    app.server.addSource(
      'com.bank',
      deviceId: '11111111-1111-4111-8111-111111111111',
      appLabel: 'Bank of the tablet',
      templateId: id,
    );
    await openTemplates(app);
    await app.waitFor(find.text('Bank of the tablet'));
    app.server
      ..addSource(
        'com.bank',
        deviceId: app.session.deviceId.value,
        appLabel: 'My bank',
        templateId: id,
      )
      ..change();

    await app.waitFor(find.text('My bank'));
    expect(find.text('Bank of the tablet'), findsNothing);
  });

  testApp('what is not the package of an app is not saved', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, purchase);
    await typeIn(app, 'App', '../com.bank');

    expect(
      find.textContaining('It must look like com.example.bank.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
  });

  testApp('a sample is removed at once, the rest is not saved', (
    tester,
    app,
  ) async {
    final id = app.server.addTemplate(templateOf(purchase));
    await openTemplates(app);
    await tester.runAsync(
      () => app.session.db.saveSamples(id, [purchase, 'Refund 7.00 EUR']),
    );
    await app.tap(find.text('com.bank'));
    await app.waitFor(find.text('7.00'));
    await app.tap(find.text('Posted'));
    await app.tap(find.text('Remove this sample').first);
    await app.waitUntil(() => find.text('-23.60').evaluate().isEmpty);

    expect(await samplesOf(app, id), ['Refund 7.00 EUR']);
    expect(app.server.applied, isEmpty);
  });

  testApp(
    'S-18 a template with an own word in a rule by hand is not exported',
    (tester, app) async {
      app.server.addTemplate({
        ...OwnWords.add(
          TemplateDraft.fromText(purchase, package: 'com.bank'),
          'Anna',
          WordMeaning.expense,
        ).toJson(),
        'merchant': r'\bAnna (?<merchant>.+)',
      });
      await openTemplates(app);
      await app.tap(find.text('com.bank'));
      await app.tap(find.text('Export to a file'));

      await app.waitFor(find.text('The template cannot be shared yet'));
      expect(find.textContaining('“Anna”'), findsOneWidget);
      expect(find.text('Save the file'), findsNothing);
    },
  );

  testApp('a file of another app than a package can be is not read', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    chooseFile(app, portable.replaceFirst('com.bank', r'../\u202Ebank'));
    await openTemplates(app);
    await app.tap(find.text('Import from a file'));

    await app.waitFor(find.text('Template not read'));
  });

  testApp('until the data is read nothing is said about an import', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addAccount('Cash')
      ..addTemplate(templateOf(purchase));
    await openTemplates(app);
    await app.waitFor(find.text('com.bank'));

    await tester.pumpWidget(
      VektorApp(
        locale: const Locale('en'),
        themeMode: ThemeMode.light,
        home: ImportScreen(
          data: app.session.data,
          device: app.session.deviceId,
          file: (
            name: 'bank.json',
            template: Template.fromJson(templateOf(purchase)),
            appLabel: null,
          ),
          formOf: (_) => const SizedBox(),
        ),
      ),
    );
    // The first frame.
    expect(find.text('Loading your data'), findsOneWidget);
    expect(find.text('Choose an account.'), findsNothing);
    expect(app.canSubmit, isFalse);

    await app.waitFor(find.text('Choose an account.'));
    expect(
      find.text('There is a template for this app already'),
      findsOneWidget,
    );
  });

  testApp('a lost import is repeated for the same account', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card');
    chooseFile(app, portable);
    await openTemplates(app);
    await app.tap(find.text('Import from a file'));
    await app.waitFor(find.text('Add the template'));
    await app.waitFor(find.text('Card'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await submit(app);
    await app.waitFor(find.text('Try again'));
    app.server
      ..addAccount('Cash')
      ..change();
    await app.goOnline();
    await app.settle();
    // The new one is in the list: this is no second template.
    expect(find.text('There is a template for this app already'), findsNothing);
    await submit(app);
    await app.waitFor(find.text('The template is added'));

    expect(payloadOf(app, 'saveNotificationSource')['accountId'], card);
    expect(app.server.templates, hasLength(1));
  });

  testApp('an import keeps what is set for the app', (tester, app) async {
    final card = app.server.addAccount('Card');
    chooseFile(app, portable);
    await openTemplates(app);
    app.server.addSource(
      'com.bank',
      deviceId: app.session.deviceId.value,
      accountId: card,
      silenceDays: 7,
      warningHidden: true,
    );
    // The device has not heard of it yet.
    await app.tap(find.text('Import from a file'));
    await app.waitFor(find.text('Card'));
    await submit(app);
    await app.waitFor(find.text('The template is added'));

    final source = payloadOf(app, 'saveNotificationSource');
    expect((source['silenceDays'], source['warningHidden']), (7, true));
  });

  testApp('a word of an answer that is out of date is not asked about', (
    tester,
    app,
  ) async {
    await openTemplates(app);
    await startFrom(app, _transfer);
    await app.waitFor(find.widgetWithText(Chip, 'Bizum'));
    await tester.ensureVisible(find.widgetWithText(Chip, 'Bizum'));
    await tester.pumpAndSettle();

    // No time for the next answer.
    await tester.enterText(app.field('App'), 'com.bank');
    await tester.pump();
    tester.widget<Chip>(find.widgetWithText(Chip, 'Bizum')).onTap!();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('What does “Bizum” mean?'), findsNothing);

    // The answer comes before the test ends.
    await app.waitUntil(
      () =>
          tester
              .widget<SampleCard>(find.byType(SampleCard))
              .sample
              .template
              .package ==
          'com.bank',
    );
  });
}
