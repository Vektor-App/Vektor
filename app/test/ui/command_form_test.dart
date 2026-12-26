import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/command_form.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../support/app_harness.dart';

void main() {
  /// A form whose first answer is lost. Its command has the time in it.
  Future<List<Command>> openForm(
    AppHarness app, {
    String? unconfirmedText,
    ValueNotifier<bool>? isUnchanged,
    List<String>? done,
    Future<bool> Function()? confirm,
    int Function()? minor,
    double contentHeight = 0,
    DomainError? failure,
  }) async {
    final sent = <Command>[];
    app.server.addAccount('Cash');
    await app.show();
    await app.signIn();
    final account = app.server.accounts.keys.first;
    Command record(CommandId id, int minor) => RecordTransaction(
      id,
      accountId: account,
      amount: Money(minor, currencies['EUR']!),
      occurredAt: app.clock.now(),
      intent: EntryIntent.everyday,
    );
    unawaited(
      Navigator.of(app.tester.element(find.byType(MainScreen))).push(
        MaterialPageRoute<void>(
          builder: (_) => ValueListenableBuilder(
            valueListenable: isUnchanged ?? ValueNotifier(false),
            builder: (_, isUnchanged, _) => CommandForm(
              data: app.session.data,
              send: (command) async {
                sent.add(command);
                if (sent.length > 1) return;
                if (failure != null) throw failure;
                throw const ServerUnavailable();
              },
              command: isUnchanged
                  ? null
                  : (id) => record(id, minor?.call() ?? -3000),
              confirm: confirm,
              missing: isUnchanged ? 'Nothing has changed' : null,
              others: [
                (
                  label: 'Another',
                  command: (id) => record(id, -5000),
                  isFilled: false,
                ),
              ],
              unconfirmedText: unconfirmedText,
              header: (_) => const BackHeader(title: 'Form'),
              label: 'Save',
              onDone: () => done?.add('Save'),
              onOtherDone: () => done?.add('Another'),
              runningLabel: 'Saving',
              builder: (_, _) => [SizedBox(height: contentHeight)],
            ),
          ),
        ),
      ),
    );
    await app.tester.pumpAndSettle();

    return sent;
  }

  testApp('after a lost answer a locked form sends the same command again', (
    tester,
    app,
  ) async {
    final sent = await openForm(app, unconfirmedText: 'Maybe saved');
    await app.submit();
    await app.waitFor(find.text('Maybe saved'));
    app.clock.advance(const Duration(seconds: 5));
    await app.submit();

    expect(sent, hasLength(2));
    expect(sent.last, same(sent.first));
  });

  for (final (unconfirmedText, failure) in [
    ('Maybe saved', null),
    (null, null),
    (null, const DomainError(DomainErrorCode.connectionNeeded)),
  ]) {
    testApp('in a long form the message and the button that sends it again are '
        'seen together ($unconfirmedText, ${failure?.code})', (
      tester,
      app,
    ) async {
      await openForm(
        app,
        unconfirmedText: unconfirmedText,
        failure: failure,
        contentHeight: 2000,
      );
      if (failure != null) await app.goOffline();
      await app.submit();
      final message = find.text(
        failure == null ? 'Server unavailable' : 'Server connection needed',
      );
      await app.waitFor(message);
      await app.settle();
      await tester.pumpAndSettle();
      final button = find.text(unconfirmedText == null ? 'Save' : 'Try again');

      expect(message.hitTestable(), findsOneWidget);
      expect(button.hitTestable(), findsOneWidget);
    });
  }

  testApp(
    'a locked form can send it again also when there is nothing to change '
    'any more',
    (tester, app) async {
      final isUnchanged = ValueNotifier(false);
      addTearDown(isUnchanged.dispose);
      final sent = await openForm(
        app,
        unconfirmedText: 'Maybe saved',
        isUnchanged: isUnchanged,
      );
      await app.submit();
      await app.waitFor(find.text('Maybe saved'));
      isUnchanged.value = true;
      await tester.pump();

      expect(find.text('Nothing has changed'), findsNothing);
      await app.submit();
      expect(sent, hasLength(2));
      expect(sent.last, same(sent.first));
    },
  );

  for (final (isLocked, isChanged, asked) in [
    (true, false, 1),
    (false, false, 1),
    (false, true, 2),
  ]) {
    testApp('after a lost answer it is asked again only before another command '
        '(locked: $isLocked, changed: $isChanged)', (tester, app) async {
      var count = 0;
      var minor = -3000;
      final sent = await openForm(
        app,
        unconfirmedText: isLocked ? 'Maybe saved' : null,
        confirm: () async {
          count++;

          return true;
        },
        minor: () => minor,
      );
      await app.submit();
      await app.waitFor(find.text('Server unavailable'));
      if (isChanged) minor = -4000;
      await app.submit();
      await app.waitUntil(() => sent.length == 2);

      expect(count, asked);
    });
  }

  testApp('fields that can be changed make another command', (
    tester,
    app,
  ) async {
    final sent = await openForm(app);
    await app.submit();
    app.clock.advance(const Duration(seconds: 5));
    await app.submit();

    expect(sent, hasLength(2));
    expect(sent.last.id, isNot(sent.first.id));
  });

  for (final (first, second) in [('Save', 'Another'), ('Another', 'Save')]) {
    testApp('"$second" after a lost "$first" sends what it says when nothing '
        'is locked', (tester, app) async {
      final sent = await openForm(app);
      await app.tap(find.text(first));
      await app.waitFor(find.text('Server unavailable'));
      await app.tap(find.text(second));

      final [_, RecordTransaction(:amount)] = sent.cast<RecordTransaction>();
      expect(amount.minor, second == 'Save' ? -3000 : -5000);
    });

    testApp('a locked form repeats only the lost "$first", and ends as it', (
      tester,
      app,
    ) async {
      final done = <String>[];
      final sent = await openForm(
        app,
        unconfirmedText: 'Maybe saved',
        done: done,
      );
      await app.tap(find.text(first));
      await app.waitFor(find.text('Maybe saved'));
      expect(
        find.text('It sends “Another” again.'),
        first == 'Another' ? findsOneWidget : findsNothing,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Another'))
            .enabled,
        isFalse,
      );

      app.clock.advance(const Duration(minutes: 7));
      await app.tap(find.text('Try again'));
      expect(sent, hasLength(2));
      expect(sent.last, same(sent.first));
      expect(done, [first]);
    });
  }
}
