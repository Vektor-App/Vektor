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
          builder: (_) => CommandForm(
            data: app.session.data,
            send: (command) async {
              sent.add(command);
              if (sent.length == 1) throw const ServerUnavailable();
            },
            command: (id) => record(id, -3000),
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
            runningLabel: 'Saving',
            builder: (_, _) => const [],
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
    testApp('"$second" after a lost "$first" sends what it says', (
      tester,
      app,
    ) async {
      final sent = await openForm(app, unconfirmedText: 'Maybe saved');
      await app.tap(find.text(first));
      await app.waitFor(find.text('Maybe saved'));
      await app.tap(
        second == 'Save' ? find.byType(FilledButton) : find.text(second),
      );

      final [_, RecordTransaction(:amount)] = sent.cast<RecordTransaction>();
      expect(amount.minor, second == 'Save' ? -3000 : -5000);
    });
  }
}
