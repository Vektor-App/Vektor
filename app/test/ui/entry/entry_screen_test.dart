import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/entry/balance_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';
import '../../support/broken_words.dart';
import '../../support/fake_server.dart';
import 'entry_support.dart';

const _missing = 'Enter an amount above zero.';
const _provisional = 'Provisional: not everything is sent yet';

void main() {
  Future<Map<String, Object?>> save(
    AppHarness app, {
    String label = 'Save',
  }) async {
    await app.tap(find.text(label));
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    await app.waitUntil(() => find.byType(EntryScreen).evaluate().isEmpty);
    await app.tester.pumpAndSettle();

    return app.server.applied.last;
  }

  testApp('S-16: an expense in 3 taps, "can spend" is lower', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    expect(find.text('1,200.00 until payout'), findsOneWidget);
    var taps = 0;

    await openEntry(app);
    taps++;
    await type(tester, '30');
    final command = await save(app);
    taps++;

    expect(taps, lessThanOrEqualTo(3));
    expect(command['type'], 'recordTransaction');
    expect(command['payload'], {
      'accountId': card,
      'amount': {'minor': -3000, 'currency': 'EUR'},
      'occurredAt': '2026-12-24T12:00:00.000Z',
      'intent': 'everyday',
    });
    await app.waitFor(find.text('1,170.00 until payout'));
    await app.waitUntil(() => find.text(_provisional).evaluate().isEmpty);
    expect(find.text('970.00'), findsOneWidget);
  });

  testApp('S-1a: without a connection the numbers change at once, marked', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await app.goOffline();
    await openEntry(app);
    await app.waitFor(find.text('Saved on this device, sent later'));
    await type(tester, '30');
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('1,170.00 until payout'));

    expect(find.text(_provisional), findsOneWidget);
    expect(find.text('offline'), findsOneWidget);
    expect(app.server.applied, isEmpty);
    await app.tap(find.text('What it is made of'));
    await app.waitFor(find.text('970.00'));
    expect(find.text(_provisional), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.act(() async => app.server.isOnline = true);
    await app.waitUntil(() {
      // Neither missing nor counted twice.
      expect(find.text('1,170.00 until payout'), findsOneWidget);

      return find.text(_provisional).evaluate().isEmpty;
    });
    expect(app.server.applied, hasLength(1));
  });

  testApp('the sign, the account and "review later" are chosen', (
    tester,
    app,
  ) async {
    final ids = await openFeed(app);
    await openEntry(app);
    await type(tester, '12.5');
    await app.tap(find.text('Income'));
    await app.tap(find.text('Review later'));
    await choose(app, 'Card', 'Pillow');
    expect(find.text('Pillow'), findsOneWidget);
    // It is still there after the list.
    expect(find.text('12.5'), findsOneWidget);

    final command = await save(app);

    expect(command['payload'], {
      'accountId': ids.savings,
      'amount': {'minor': 1250, 'currency': 'EUR'},
      'occurredAt': '2026-12-24T12:00:00.000Z',
      'intent': 'review',
    });
  });

  testApp('the last account is the next default while it is there', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await openEntry(app);
    expect(find.text('Card'), findsOneWidget);
    await type(tester, '5');
    await choose(app, 'Card', 'Cash');
    await save(app);

    await openEntry(app);
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('Card'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // It was deleted on another device.
    app.server.accounts.values.firstWhere(
      (row) => row['name'] == 'Cash',
    )['status'] = 'archived';
    app.server.change();
    await app.waitUntil(() => find.byType(AccountRow).evaluate().length == 2);
    await openEntry(app);
    expect(find.text('Card'), findsOneWidget);
  });

  testApp('AC-97: zero or nothing cannot be saved', (tester, app) async {
    await openFeed(app);
    await openEntry(app);

    for (final text in ['', '0', '0.00', '.']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      expect(app.canSubmit, isFalse, reason: text);
      expect(find.text(_missing), findsOneWidget, reason: text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }

    await tester.enterText(find.byType(TextField), '0.01');
    await tester.pump();
    expect(app.canSubmit, isTrue);
    expect(find.text(_missing), findsNothing);
    expect(app.server.applied, isEmpty);
  });

  /// The day is one of the month that the calendar shows.
  Future<void> chooseDay(WidgetTester tester, AppHarness app, int day) async {
    await app.tap(find.textContaining(RegExp(r'^Today, |^Dec \d+, \d+:')));
    await tester.pumpAndSettle();
    await app.tap(find.text('$day').hitTestable());
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // The clock, with the time that was there.
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testApp('AC-97: a date in the future is not saved, one in the past is', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await openEntry(app);
    await type(tester, '24');
    // In Berlin.
    expect(find.text('Today, 13:00'), findsOneWidget);

    await chooseDay(tester, app, 25);
    expect(find.text('Dec 25, 13:00'), findsOneWidget);
    expect(
      find.text(
        'This time has not come yet. For the future there is the plan.',
      ),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);

    await chooseDay(tester, app, 20);
    expect(find.textContaining('has not come yet'), findsNothing);
    expect(find.text('Period closed'), findsNothing);
    final command = await save(app);
    expect(
      (command['payload']! as Map)['occurredAt'],
      '2026-12-20T12:00:00.000Z',
    );
  });

  testApp('AC-97: a later time of today is not saved, the present one is', (
    tester,
    app,
  ) async {
    Future<void> chooseMinute(String minute) async {
      await app.tap(find.textContaining('Today, '));
      await tester.pumpAndSettle();
      await app.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await app.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).hitTestable().last, minute);
      await app.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await openFeed(app);
    await openEntry(app);
    await type(tester, '20');

    await chooseMinute('01');
    expect(find.text('Today, 13:01'), findsOneWidget);
    expect(
      find.text(
        'This time has not come yet. For the future there is the plan.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Choose the present time or an earlier one.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);

    await chooseMinute('00');
    expect(find.textContaining('has not come yet'), findsNothing);
    final command = await save(app);
    expect(
      (command['payload']! as Map)['occurredAt'],
      '2026-12-24T12:00:00.000Z',
    );
  });

  testApp('S-16: a time that is cancelled changes nothing', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await openEntry(app);

    await app.tap(find.text('Today, 13:00'));
    await tester.pumpAndSettle();
    await app.tap(find.text('10').hitTestable());
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Today, 13:00'), findsOneWidget);
  });

  testApp('AC-97: the closed period warns, and it can be saved', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await openEntry(app);
    await type(tester, '24');
    // The first day of the period is not closed.
    await chooseDay(tester, app, 15);
    expect(find.text('Period closed'), findsNothing);

    await chooseDay(tester, app, 14);
    expect(find.text('Period closed'), findsOneWidget);
    expect(
      find.text('Only its fact will change, the plan does not change.'),
      findsOneWidget,
    );
    await expectTogether(tester, 'When', 'Period closed');
    final command = await save(app, label: 'Save to the closed period');
    expect(
      (command['payload']! as Map)['occurredAt'],
      '2026-12-14T12:00:00.000Z',
    );
  });

  for (final (name, open) in [
    ('a transaction', openEntry),
    ('a balance', openBalance),
  ]) {
    testApp('the account of $name does not change by itself', (
      tester,
      app,
    ) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      await open(app);
      await type(tester, '24');
      expect(find.text('Card'), findsWidgets);

      await archive(app, card);
      await app.waitFor(find.text('This account was deleted or archived.'));
      expect(find.text('Cash'), findsNothing);
      expect(app.canSubmit, isFalse);

      await choose(app, 'Card', 'Cash');
      expect(find.textContaining('was deleted or archived'), findsNothing);
      final command = await save(app);
      expect((command['payload']! as Map)['accountId'], cash);
    });
  }

  for (final (name, open) in [
    ('a transaction', openEntry),
    ('a balance', openBalance),
  ]) {
    testApp('$name without any account left says that there is none', (
      tester,
      app,
    ) async {
      final (:card, :cash, :savings) = await openFeed(app);
      await open(app);
      for (final id in [cash, savings, card]) {
        await archive(app, id);
      }

      await app.waitFor(find.text('No accounts yet'));
      expect(find.text('Save'), findsNothing);
      expect(find.textContaining('Choose another'), findsNothing);
    });

    testApp('a deleted account of $name does not change by itself', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      await open(app);
      await type(tester, '24');
      app.server.deleteAccount(card);
      await app.waitFor(find.text('This account was deleted or archived.'));

      expect(find.text('Card'), findsWidgets);
      expect(find.text('Cash'), findsNothing);
      expect(app.canSubmit, isFalse);
    });
  }

  testApp('the first period has no closed one before it', (tester, app) async {
    await openFeed(app);
    app.server.editFeed = (feed) => FeedView(
      rev: feed.rev,
      computedFor: feed.computedFor,
      current: CurrentPeriodView(
        kind: PeriodKind.initial,
        start: LocalDate(2026, 12, 15),
        balances: feed.current.balances,
      ),
      canSpend: canSpendOf(feed.canSpend.terms, payout: LocalDate(2027, 1, 15)),
    );
    app.server.change();
    await app.waitFor(find.text('From Dec 15 to the first payout'));
    await openEntry(app);

    await chooseDay(tester, app, 10);

    expect(find.text('Dec 10, 13:00'), findsOneWidget);
    expect(find.text('Period closed'), findsNothing);
  });

  testApp('S-16: a double tap saves once, the fields are locked meanwhile', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await openEntry(app);
    await type(tester, '30');

    await tester.tap(find.text('Save'));
    await tester.tap(find.text('Save'), warnIfMissed: false);
    await tester.pump();
    // The database has had no time yet.
    expect(find.text('Saving'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    await app.waitUntil(() => find.byType(EntryScreen).evaluate().isEmpty);
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    await app.waitFor(find.text('1,170.00 until payout'));

    expect(app.server.applied, hasLength(1));
  });

  testApp('the keyboard: type, Enter; Escape leaves without saving', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await openEntry(app);
    await type(tester, '7');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EntryScreen), findsNothing);

    await openEntry(app);
    // Nothing is left of the entry before.
    expect(app.canSubmit, isFalse);
    await type(tester, '30');
    await app.act(
      () => tester.testTextInput.receiveAction(TextInputAction.done),
    );
    await app.waitUntil(() => find.byType(EntryScreen).evaluate().isEmpty);
    await app.waitUntil(() => app.server.applied.isNotEmpty);

    expect(app.server.applied, hasLength(1));
  });

  testApp('a screen reader gets the names and what is chosen', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    await openFeed(app);
    await openEntry(app);

    expect(
      tester.getSemantics(find.byType(TextField)),
      isSemantics(label: 'Amount\n0.00', isTextField: true, isFocused: true),
    );
    expect(
      tester.getSemantics(find.text('Expense')),
      isSemantics(isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Income')),
      isSemantics(isButton: true, isSelected: false),
    );
    for (final (value, label) in [
      ('Card', 'Account\nCard'),
      ('Today, 13:00', 'When\nToday, 13:00'),
    ]) {
      expect(
        tester.getSemantics(find.text(value)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
      );
    }
    semantics.dispose();
  });

  for (final (language, width) in [
    ('en', 320.0),
    ('ru', 320.0),
    ('uk', 320.0),
    ('ru', 390.0),
  ]) {
    testApp('the calendar and the clock can be read in a large font: '
        '$language, ${width.round()}', (tester, app) async {
      await loadNunito(tester);
      app.server
        ..addAccount('Card', minor: 100000)
        ..editFeed = regular;
      await app.show(
        locale: Locale(language),
        size: Size(width, 640),
        textScale: 2,
      );
      await app.signIn();
      await app.waitFor(find.byType(AccountRow));
      await app.tap(find.byIcon(Icons.add_rounded));
      await app.waitFor(find.byType(EntryScreen));
      await app.waitFor(find.byType(TextField));
      await app.tap(find.byIcon(Icons.chevron_right_rounded).last);
      await tester.pumpAndSettle();

      // No letter is cut in the title and in the days.
      final texts = find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.byType(RichText),
      );
      expect(texts, findsAtLeast(31));
      for (final RenderParagraph text
          in tester.renderObjectList<RenderParagraph>(texts)) {
        final words = text.text.toPlainText();
        expect(text.didExceedMaxLines, isFalse, reason: words);
        if (RegExp(r'^\d+$').hasMatch(words)) {
          expect(
            text.size.width,
            greaterThanOrEqualTo(
              text.getMaxIntrinsicWidth(double.infinity).floor(),
            ),
            reason: words,
          );
        }
      }

      await app.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      final scaler = MediaQuery.textScalerOf(
        tester.element(find.byType(TimePickerDialog)),
      );
      final isNarrow = width < 360;
      expect(scaler.scale(10), lessThanOrEqualTo(isNarrow ? 10 : 13));
      // On a narrow clock face the chosen hour covers the ones beside it.
      expect(
        find.descendant(
          of: find.byType(TimePickerDialog),
          matching: find.byType(TextField),
        ),
        isNarrow ? findsNWidgets(2) : findsNothing,
      );
      // With the keyboard of the phone too.
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      if (isNarrow) {
        final fields = find.descendant(
          of: find.byType(TimePickerDialog),
          matching: find.byType(TextField),
        );
        for (final (index, text) in ['25', '99'].indexed) {
          await app.tap(fields.at(index));
          await type(tester, text);
        }
        await app.tap(find.byType(TextButton).last);
        await tester.pumpAndSettle();
        expect(find.byType(TimePickerDialog), findsOneWidget);
        // Nothing is cut by the edge.
        final hour = tester.getRect(fields.first);
        final minute = tester.getRect(fields.last);
        final area = tester.getRect(
          find
              .ancestor(
                of: fields.first,
                matching: find.byType(SingleChildScrollView),
              )
              .last,
        );
        expect(hour.left, greaterThanOrEqualTo(area.left));
        expect(minute.right, lessThanOrEqualTo(area.right));
        for (final (index, text) in ['13', '00'].indexed) {
          await app.tap(fields.at(index));
          await type(tester, text);
        }
      }
      await app.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsNothing);
    });
  }

  /// Every state of the screen.
  Future<void> walk(
    WidgetTester tester,
    AppHarness app,
    Future<void> Function(String state) check,
  ) async {
    // The guidelines do not understand what is cut by the edge of the screen.
    Future<void> checkEnd(String state) async {
      await tester.ensureVisible(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      await check(state);
    }

    app.server
      ..addAccount('Повседневная карта с длинным названием', minor: 99999999999)
      ..editFeed = regular;
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await app.goOffline();
    await tester.pumpAndSettle();
    await app.tap(find.byIcon(Icons.add_rounded));
    await app.waitFor(find.byType(TextField));
    await check('empty');
    await type(tester, '999999999999.99');
    await checkEnd('offline');

    for (final day in ['25', '14']) {
      await app.tap(find.byIcon(Icons.chevron_right_rounded).last);
      await tester.pumpAndSettle();
      await check('the calendar');
      await app.tap(find.text(day).hitTestable());
      await app.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      await app.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      await checkEnd('on $day');
    }
  }

  // High enough for everything: the contrast is checked of what is seen.
  for (final (name, language, size, textScale, brightness) in [
    ('a small phone', 'ru', const Size(320, 2400), 1.0, Brightness.light),
    ('a phone, dark', 'ru', const Size(390, 2400), 1.0, Brightness.dark),
    ('a large font', 'ru', const Size(320, 2400), 2.0, Brightness.light),
    (
      'a large font, Ukrainian',
      'uk',
      const Size(320, 2400),
      2.0,
      Brightness.light,
    ),
    (
      'a large font, English',
      'en',
      const Size(320, 2400),
      2.0,
      Brightness.dark,
    ),
    ('a phone', 'en', const Size(390, 844), 1.0, Brightness.light),
    ('a wide window', 'ru', const Size(1440, 900), 1.0, Brightness.light),
    ('a low window', 'ru', const Size(900, 400), 1.3, Brightness.dark),
  ]) {
    testApp('the texts fit: $name', (tester, app) async {
      await app.show(
        locale: Locale(language),
        size: size,
        textScale: textScale,
        brightness: brightness,
      );

      // An overflow fails the test by itself.
      await walk(
        tester,
        app,
        (state) => expectLater(
          tester,
          meetsGuideline(textContrastGuideline),
          reason: state,
        ),
      );
    });
  }

  for (final language in ['ru', 'uk']) {
    testApp(
      'no word is broken on a small phone in a large bold font, $language',
      (tester, app) =>
          expectWholeWords(app, language, (check) => walk(tester, app, check)),
    );
  }

  testApp('the amount and "Save" can be reached above the keyboard', (
    tester,
    app,
  ) async {
    await openFeed(app);
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await openEntry(app);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    // Above the 340 that are left.
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(340));

    await type(tester, '30');
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(FilledButton)).bottom, lessThan(341));
    await app.tap(find.text('Save'));
    await app.waitUntil(() => app.server.applied.isNotEmpty);
  });

  for (final (size, keyboard, textScale) in [
    (const Size(390, 844), 336.0, 1.0),
    (const Size(320, 568), 253.0, 1.0),
    (const Size(320, 640), 260.0, 2.0),
  ]) {
    final name = '${size.width.round()}×${size.height.round()}, ×$textScale';

    testApp('S-16: "Save" stays above the keyboard: $name', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openFeed(app);
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;

      for (final open in [openEntry, openBalance]) {
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await open(app);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        // Nothing was scrolled by hand.
        final left = size.height - keyboard;
        final note = tester.getRect(find.byType(ButtonNote));
        final button = tester.getRect(find.byType(FilledButton));
        expect(note.bottom, lessThanOrEqualTo(button.top));
        expect(button.bottom, lessThanOrEqualTo(left));
        final empty = tester.getRect(find.byType(TextField));
        expect(empty.top, greaterThanOrEqualTo(0));
        expect(empty.bottom, lessThanOrEqualTo(note.top));

        await type(tester, '30');
        await tester.pumpAndSettle();

        final save = tester.getRect(find.byType(FilledButton));
        final amount = tester.getRect(find.byType(TextField));
        expect(save.bottom, lessThanOrEqualTo(left));
        expect(amount.top, greaterThanOrEqualTo(0));
        expect(amount.bottom, lessThanOrEqualTo(save.top));
        // The rest can be scrolled to.
        await tester.ensureVisible(find.byType(Chip).last);
        await tester.pumpAndSettle();
        final chip = tester.getRect(find.byType(Chip).last);
        expect(chip.bottom, lessThanOrEqualTo(save.top));

        await tester.tapAt(save.center);
        await tester.pump();
        await app.waitUntil(
          () => find.byType(MainScreen).evaluate().isNotEmpty,
        );
        await tester.pumpAndSettle();
      }

      await app.waitUntil(() => app.server.applied.length == 2);
    });
  }

  testApp('S-16: on a very low screen everything scrolls', (tester, app) async {
    await openFeed(app);
    tester.view.physicalSize = const Size(640, 320);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await openEntry(app);
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    // All of the 120 that are left.
    expect(tester.getSize(find.byType(SingleChildScrollView)).height, 120);

    await type(tester, '30');
    await app.tap(find.text('Save'));
    await app.waitUntil(() => app.server.applied.isNotEmpty);
  });

  testApp('S-16a: a saved balance closes the entry too, "Back" keeps what is '
      'typed', (tester, app) async {
    await openFeed(app);
    await openEntry(app);
    await type(tester, '12.5');

    Future<void> openInstead() async {
      await app.tap(find.text('Enter a balance instead'));
      await app.waitFor(find.byType(BalanceScreen));
      await app.waitFor(find.byType(TextField));
    }

    await openInstead();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('12.5'), findsOneWidget);

    await openInstead();
    await type(tester, '900');
    await app.tap(find.text('Save'));
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.byType(EntryScreen, skipOffstage: false), findsNothing);
    expect(app.server.applied, hasLength(1));
  });

  testApp('two quick taps open one screen', (tester, app) async {
    await openFeed(app);
    final add = find.byTooltip('Add an expense or income');

    await tester.tap(add);
    await tester.tap(add);
    await app.waitFor(find.byType(EntryScreen));
    await app.settle();

    expect(find.byType(EntryScreen, skipOffstage: false), findsOneWidget);
  });

  testApp('every control has a name and a size to touch', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await app.show(size: const Size(390, 2400));

    await walk(tester, app, (state) async {
      // The calendar and the clock are those of Material.
      if (state == 'the calendar') return;

      await expectLater(
        tester,
        meetsGuideline(labeledTapTargetGuideline),
        reason: state,
      );
      // Scrolled to the end, the arrow is cut by the edge: it was measured in
      // the state before.
      if (state.startsWith('on ')) return;

      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: state,
      );
    });
    semantics.dispose();
  });
}
