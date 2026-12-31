import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/delete_account_screen.dart';
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/auth/new_password_screen.dart';
import 'package:vektor_app/src/ui/command_form.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/sun_block.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/app_harness.dart';
import '../support/broken_words.dart';

const _keyboard = 260.0;

typedef _Refusal = (int, String, Map<String, Object?>)?;

/// After a refusal its message is seen whole, also with the keyboard of a small
/// phone.
void main() {
  for (final language in ['ru', 'uk']) {
    group(language, () => _tests(Locale(language)));
  }
}

void _tests(Locale locale) {
  final texts = lookupAppLocalizations(locale);
  // A finder remembers what it has found, so each test has its own.
  Finder fields() => find.byType(TextField);
  final until = DateTime(2026, 12, 24, 15, 5).toUtc().toIso8601String();

  /// The keyboard slides in and out, as the system asks for it.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(pumpEventQueue);
      final now = tester.view.viewInsets.bottom;
      final step = tester.testTextInput.isVisible ? 65 : -65;
      tester.view.viewInsets = FakeViewPadding(
        bottom: (now + step).clamp(0, _keyboard),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> show(
    WidgetTester tester,
    AppHarness app,
    double height,
    double scale,
  ) async {
    await loadNunito(tester);
    await app.show(locale: locale, size: Size(320, height), textScale: scale);
  }

  Future<void> fill(WidgetTester tester, List<String> values) async {
    for (final (index, value) in values.indexed) {
      await tester.enterText(fields().at(index), value);
    }
    await settle(tester);
  }

  Future<void> submit(
    WidgetTester tester,
    AppHarness app, {
    required bool withKey,
  }) async {
    final answer = Completer<void>();
    app.server.before = (_) => answer.future;

    if (withKey) {
      await tester.showKeyboard(fields().last);
      await settle(tester);
      await app.act(
        () => tester.testTextInput.receiveAction(TextInputAction.done),
      );
    } else {
      await app.submit();
    }
    // The keyboard goes away with the focus of the locked field.
    await settle(tester);
    answer.complete();
    await settle(tester);
  }

  void expectWhole(WidgetTester tester, Finder message) {
    final Rect(:top, :bottom) = tester.getRect(message);

    expect(top, greaterThanOrEqualTo(0));
    expect(
      bottom,
      lessThanOrEqualTo(
        tester.view.physicalSize.height - tester.view.viewInsets.bottom,
      ),
    );
  }

  for (final (height, scale, withKey) in [
    for (final (height, scale) in [
      (640.0, 1.0),
      (640.0, 2.0),
      (568.0, 1.0),
      (568.0, 1.5),
    ])
      for (final withKey in [true, false]) (height, scale, withKey),
  ]) {
    final how = '$height, x$scale, ${withKey ? 'the key' : 'the button'}';

    for (final (name, _Refusal refusal) in [
      ('wrong password', (401, 'wrongCredentials', const {})),
      ('expired password', (401, 'temporaryPasswordExpired', const {})),
      ('suspended', (429, 'loginLocked', {'until': until})),
      ('busy', (429, 'loginBusy', const {})),
      ('no connection', null),
    ]) {
      testApp('sign-in, $name: $how', (tester, app) async {
        await show(tester, app, height, scale);
        await fill(tester, ['vektor.example.org', 'alex', 'wrong horse']);
        app.server
          ..refusal = refusal
          ..isOnline = refusal != null;

        await submit(tester, app, withKey: withKey);

        expectWhole(tester, find.byType(WarningBlock));
      });
    }

    for (final (name, isForced, repeated, _Refusal refusal, message) in [
      (
        'not repeated',
        false,
        'another house',
        null,
        texts.newPasswordNotRepeated,
      ),
      (
        'weak',
        false,
        'another horse',
        (422, 'weakPassword', {'reason': 'sameAsLogin'}),
        texts.newPasswordSameAsLogin,
      ),
      (
        'weak, forced',
        true,
        'another horse',
        (422, 'weakPassword', {'reason': 'sameAsTemporary'}),
        texts.newPasswordSameAsTemporary,
      ),
      (
        'wrong password',
        false,
        'another horse',
        (422, 'wrongPassword', const <String, Object?>{}),
        texts.newPasswordWrong,
      ),
      (
        'suspended',
        false,
        'another horse',
        (429, 'loginLocked', {'until': until}),
        null,
      ),
      ('no connection', false, 'another horse', null, null),
      ('no connection, forced', true, 'another horse', null, null),
    ]) {
      testApp('new password, $name: $how', (tester, app) async {
        app.server.users['alex'] = (password: password, isTemporary: isForced);
        await show(tester, app, height, scale);
        await app.signIn();
        if (!isForced) {
          unawaited(
            Navigator.of(tester.element(find.byType(MainScreen))).push(
              MaterialPageRoute<void>(
                builder: (_) => const NewPasswordScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }
        await fill(tester, [
          if (!isForced) password,
          'another horse',
          repeated,
        ]);
        app.server
          ..refusal = refusal
          ..isOnline = refusal != null;

        await submit(tester, app, withKey: withKey);

        expectWhole(
          tester,
          message == null ? find.byType(WarningBlock) : find.text(message),
        );
      });
    }

    testApp('a command, no connection: $how', (tester, app) async {
      app.server.settings['setup_step'] = 'threshold';
      await show(tester, app, height, scale);
      await app.signIn();
      await app.waitFor(fields());
      await app.goOffline();
      await fill(tester, ['200']);

      await submit(tester, app, withKey: withKey);

      expectWhole(
        tester,
        find.widgetWithText(WarningBlock, texts.connectionNeeded),
      );
    });
  }

  testApp('of two errors the one at the focus is seen', (tester, app) async {
    app.server.users['alex'] = (password: password, isTemporary: false);
    await show(tester, app, 640, 2);
    await app.signIn();
    unawaited(
      Navigator.of(tester.element(find.byType(MainScreen))).push(
        MaterialPageRoute<void>(builder: (_) => const NewPasswordScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await fill(tester, ['', 'another horse', 'another house']);

    await tester.showKeyboard(fields().last);
    await app.act(
      () => tester.testTextInput.receiveAction(TextInputAction.done),
    );
    await settle(tester);

    expect(find.text(texts.newPasswordNotRepeated), findsOneWidget);
    expectWhole(tester, find.text(texts.passwordEmpty));
    expectWhole(tester, fields().first);
  });

  testApp('a screen reader reaches the field below the message', (
    tester,
    app,
  ) async {
    await show(tester, app, 640, 2);
    await fill(tester, ['vektor.example.org', 'alex', 'wrong horse']);
    await submit(tester, app, withKey: true);
    final label = tester.getRect(fields().last);
    expect(label.bottom, greaterThan(640 - _keyboard));

    tester.semantics.performAction(
      find.semantics.byLabel(RegExp(texts.signInPassword)),
      SemanticsAction.showOnScreen,
      checkForAction: false,
    );
    await tester.pump();

    expectWhole(tester, fields().last);
  });

  testApp('a refused amount is seen with its reason', (tester, app) async {
    app.server
      ..settings['setup_step'] = 'threshold'
      ..commandRefusal = (
        'invalidPayload',
        const {'field': 'payload.thresholds'},
      );
    await show(tester, app, 568, 2);
    await app.signIn();
    await app.waitFor(fields());
    await fill(tester, ['200']);

    await submit(tester, app, withKey: true);

    expectWhole(tester, find.text(texts.amountRefused));
  });

  testApp('a refusal that ends the form is seen', (tester, app) async {
    app.server
      ..addAccount('Cash')
      ..commandRefusal = ('accountHasTransactions', const {});
    await show(tester, app, 400, 2);
    await app.signIn();
    for (final step in [
      find.text(texts.more),
      find.text(texts.accounts),
      find.byTooltip(RegExp('Cash')),
    ]) {
      await app.waitFor(step);
      await app.tap(step);
    }
    await app.waitFor(find.byType(DeleteAccountScreen));

    await app.submit();
    await settle(tester);

    expectWhole(tester, find.text(texts.accountHasTransactions));
  });

  testApp('an account that the plan uses: the refusal is seen whole', (
    tester,
    app,
  ) async {
    final cash = app.server.addAccount('Cash');
    final item = app.server.addPlanVersion(
      IncomeSchedule(day: 15, accountId: cash),
    );
    app.server.commandRefusal = (
      'accountInUse',
      {
        'list': [item],
      },
    );
    await show(tester, app, 568, 2);
    await app.signIn();
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    await app.tap(find.text(texts.accounts));
    await app.waitFor(find.byIcon(Icons.delete_outline_rounded));
    await app.tap(find.byIcon(Icons.delete_outline_rounded));
    await settle(tester);
    await app.submit();
    await settle(tester);

    expectWhole(tester, find.widgetWithText(WarningBlock, texts.accountInUse));
  });

  testApp('a transfer that was changed meanwhile: the message is seen', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card');
    app.server
      ..addTransaction(card, -3000)
      ..commandRefusal = (
        'invalidPayload',
        const {'field': 'payload.otherSideId'},
      );
    await show(tester, app, 640, 2);
    await app.signIn();
    await app.tap(find.widgetWithText(AccountLink, 'Card'));
    // The list is built as it comes into view, and it begins below the screen.
    await app.waitFor(find.text(texts.feedEnterBalance));
    await tester.drag(find.text(texts.feedEnterBalance), const Offset(0, -300));
    await tester.pump();
    await app.tap(find.byType(TransactionLine));
    await app.waitFor(find.byType(TransactionScreen));
    await app.tap(find.text(texts.deleteAction));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.tap(find.byType(FilledButton));
    await app.waitFor(find.text(texts.transferChanged));
    await settle(tester);

    expectWhole(
      tester,
      find.widgetWithText(WarningBlock, texts.transferChanged),
    );
  });

  for (final isIncome in [true, false]) {
    testApp('the reason of a change: the button and the refusal are seen, '
        '${isIncome ? 'income' : 'payout day'}', (tester, app) async {
      final card = app.server.addAccount('Card');
      app.server
        ..addPlanVersion(IncomeSchedule(day: 15, accountId: card))
        ..addPlanVersion(
          ExpectedIncome(
            usual: IncomeAmount(Money(280000, currencies['EUR']!)),
            cautious: IncomeAmount(Money(240000, currencies['EUR']!)),
          ),
        )
        ..commandRefusal = (
          'invalidPayload',
          const {'field': 'payload.reason'},
        );
      await show(tester, app, 640, 2);
      await app.signIn();
      await app.tap(find.byIcon(Icons.article_outlined));
      await app.waitFor(
        find.text(isIncome ? texts.incomeExpected : texts.payoutDay),
      );
      await app.tap(
        find.text(isIncome ? texts.incomeExpected : texts.payoutDay),
      );
      await settle(tester);
      if (isIncome) {
        await app.act(() => tester.enterText(fields().first, '3000'));
      } else {
        await app.tap(find.text(texts.payoutDayOf('15')));
        await settle(tester);
        await app.act(() => tester.enterText(fields().first, '20'));
        await app.tap(find.text(texts.payoutDayOf('20')));
        await settle(tester);
      }

      await app.act(() => tester.enterText(fields().last, 'x'));
      await settle(tester);
      // "Save the change" is above the keyboard.
      expect(tester.view.viewInsets.bottom, _keyboard);
      final button = tester.getRect(find.byType(FilledButton));
      expect(button.bottom, lessThanOrEqualTo(640 - _keyboard));

      await app.act(() => tester.tap(find.byType(FilledButton)));
      await app.waitFor(find.text(texts.planReasonRefused));
      await settle(tester);

      expectWhole(tester, find.text(texts.planReasonRefused));
    });
  }

  testApp('the field is seen again as soon as something is typed', (
    tester,
    app,
  ) async {
    await show(tester, app, 640, 2);
    await fill(tester, ['vektor.example.org', 'alex', 'wrong horse']);
    await submit(tester, app, withKey: true);
    expectWhole(tester, find.byType(WarningBlock));

    await app.act(() async => tester.testTextInput.enterText('c'));
    await settle(tester);

    final field = tester.renderObject<RenderBox>(fields().last);
    expect(tester.view.viewInsets.bottom, _keyboard);
    expect(
      field.localToGlobal(field.size.bottomLeft(Offset.zero)).dy,
      lessThanOrEqualTo(640 - _keyboard),
    );
  });

  for (final (name, error, message) in [
    (
      'of the amount',
      DomainError.invalidPayload('payload.amount'),
      texts.amountRefused,
    ),
    (
      'of the command',
      const DomainError(DomainErrorCode.serverUnavailable),
      texts.serverUnavailable,
    ),
  ]) {
    testApp('a refusal $name is not under a button above the keyboard', (
      tester,
      app,
    ) async {
      final amount = TextEditingController(text: '30');
      addTearDown(amount.dispose);
      final currency = currencies['EUR']!;
      app.server.addAccount('Cash');
      await show(tester, app, 640, 2);
      await app.signIn();
      final data = app.session.data;
      unawaited(
        Navigator.of(tester.element(find.byType(MainScreen))).push(
          MaterialPageRoute<void>(
            builder: (_) => CommandForm(
              data: data,
              send: (_) async => throw error,
              command: (id) => RecordTransaction(
                id,
                accountId: app.server.accounts.keys.first,
                amount: Money(3000, currency),
                occurredAt: app.clock.now(),
                intent: EntryIntent.everyday,
              ),
              fieldErrors: {'amount': texts.amountRefused},
              header: (_) => BackHeader(title: texts.entryTitle),
              label: texts.save,
              runningLabel: texts.saving,
              staysAboveKeyboard: true,
              builder: (errorOf, submit) => [
                SunBlock(
                  child: AmountField(
                    label: texts.entryAmount,
                    controller: amount,
                    currency: currency,
                    isLarge: true,
                    error: errorOf('amount'),
                    onSubmitted: submit,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // It stays also while the field is locked: the least room there can be.
      tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
      await tester.pumpAndSettle();

      await app.act(() => tester.tap(find.byType(FilledButton)));
      await app.waitFor(find.text(message));
      // It scrolls in the frame after.
      await app.act(() async {});

      final shown = tester.getRect(find.text(message));
      final button = tester.getRect(find.byType(FilledButton));
      expect(shown.top, greaterThanOrEqualTo(0));
      expect(shown.bottom, lessThanOrEqualTo(button.top));
      expect(button.bottom, lessThanOrEqualTo(640 - _keyboard));
    });
  }

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(640, 320), 1.0),
    (const Size(640, 320), 2.0),
  ]) {
    for (final (count, height) in [
      (2, 0.0),
      (2, 400.0),
      (3, 400.0),
      (4, 400.0),
    ]) {
      for (final (code, unconfirmedText) in [
        (DomainErrorCode.connectionNeeded, null),
        (DomainErrorCode.serverUnavailable, null),
        (DomainErrorCode.serverUnavailable, texts.splitUnconfirmed),
      ]) {
        testApp(
          '$count buttons leave room for the message: $size, x$scale, $height, '
          '${code.name}, ${unconfirmedText != null}',
          (tester, app) async {
            await loadNunito(tester);
            await app.show(locale: locale, size: size, textScale: scale);
            app.server.addAccount('Cash');
            await app.signIn();
            Command record(CommandId id) => RecordTransaction(
              id,
              accountId: app.server.accounts.keys.first,
              amount: Money(3000, currencies['EUR']!),
              occurredAt: app.clock.now(),
              intent: EntryIntent.everyday,
            );
            unawaited(
              Navigator.of(tester.element(find.byType(MainScreen))).push(
                MaterialPageRoute<void>(
                  builder: (_) => CommandForm(
                    data: app.session.data,
                    send: (_) async => throw DomainError(code),
                    command: record,
                    unconfirmedText: unconfirmedText,
                    header: (_) => BackHeader(title: texts.transactionEdit),
                    label: texts.deleteAction,
                    runningLabel: texts.deleteRunning,
                    others: [
                      for (final label in [
                        texts.paymentPaidWithout,
                        texts.paymentSkip,
                      ].take(count - 2))
                        (label: label, command: record, isFilled: true),
                    ],
                    secondary: ({required mayBeApplied}) => TextButton(
                      onPressed: mayBeApplied ? null : () {},
                      child: Text(texts.endDeviceKeep),
                    ),
                    builder: (_, _) => [SizedBox(height: height)],
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            if (code == DomainErrorCode.connectionNeeded) await app.goOffline();
            await tester.drag(
              find.byType(SingleChildScrollView).last,
              const Offset(0, -2000),
            );
            await tester.ensureVisible(find.byType(FilledButton));
            await tester.pumpAndSettle();
            final place = tester.getCenter(find.byType(FilledButton));

            await app.act(() => tester.tapAt(place));
            await app.waitFor(find.byType(WarningBlock));
            await app.act(() async {});
            await tester.pumpAndSettle();

            final message = tester.getRect(find.byType(WarningBlock));
            final button = tester.getRect(find.byType(FilledButton));
            expect(message.top, greaterThanOrEqualTo(0));
            expect(message.bottom, lessThanOrEqualTo(button.top));
            expect(button.bottom, lessThanOrEqualTo(size.height));

            // Nor is another button where the main one was, or above it.
            for (final other in find.byType(TextButton).evaluate()) {
              final hits = tester.hitTestOnBinding(place).path;
              expect(
                hits.map((entry) => entry.target),
                isNot(contains(other.renderObject)),
              );
              expect(
                tester.getRect(find.byWidget(other.widget)).top,
                greaterThanOrEqualTo(button.bottom),
              );
            }
          },
        );
      }
    }
  }
}
