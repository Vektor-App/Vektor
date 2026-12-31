import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/ui/command_form.dart';
import 'package:vektor_app/src/ui/ledger/break_link_screen.dart';
import 'package:vektor_app/src/ui/ledger/delete_record_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_form_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_app/src/ui/ledger/shares_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import 'ledger_support.dart';

/// Every command of the ledger when its answer is lost, and when the module is
/// turned off on another device.
void main() {
  late String record;

  Future<void> openLedger(AppHarness app) async {
    app.server.addAccount('Card', minor: 80000);
    record = app.server.addShared(
      app.server.addPair('sam', PairStatus.active),
      6000,
      whatFor: 'Dinner',
    );
    await app.openLedger('sam');
  }

  Future<void> openRecord(AppHarness app, String button, Type screen) async {
    await openLedger(app);
    await app.open(find.text('Open'), RecordScreen);
    await app.open(find.text(button), screen);
  }

  final forms = <String, Future<void> Function(AppHarness app)>{
    'recordSettlement': (app) async {
      await openLedger(app);
      await app.open(find.text('Settle up'), RecordFormScreen);
    },
    'editSharedExpense': (app) async {
      await openRecord(app, 'Edit', RecordFormScreen);
      await app.type('What for, if you like', 'Pizza');
    },
    'deleteSharedExpense': (app) =>
        openRecord(app, 'Delete', DeleteRecordScreen),
    'setDefaultShares': (app) async {
      await openLedger(app);
      await app.open(find.text('Shares and the link'), SharesScreen);
      await app.tap(find.text('Percent'));
      await app.tester.pump();
      await app.type('You, %', '60');
    },
    'breakPair': (app) async {
      await openLedger(app);
      await app.open(find.text('Shares and the link'), SharesScreen);
      await app.open(find.text('Break the link'), BreakLinkScreen);
    },
  };

  for (final MapEntry(key: type, value: open) in forms.entries) {
    for (final isBackOn in [true, false]) {
      testApp('$type is sent once after a lost answer, the module is on again: '
          '$isBackOn', (tester, app) async {
        await open(app);
        final ids = <String>{};
        app.server
          ..onCommand = ids.add
          ..losesAnswerTo = 'POST /v1/commands';
        await app.submit();
        await app.waitUntil(() => app.server.losesAnswerTo == null);
        await app.waitUntil(() => app.canSubmit);
        app.turnOffPairs();
        await app.waitFor(find.text('The module “Shared expenses” is off'));
        expect(find.textContaining('sam'), findsNothing);
        expect(find.text('Try again'), findsOneWidget);

        if (isBackOn) {
          app.turnPairsOn();
          await app.waitUntil(
            () => find
                .text('The module “Shared expenses” is off')
                .evaluate()
                .isEmpty,
          );
        }
        final form = tester.state(find.byType(CommandForm));
        await app.submit();
        await app.waitUntil(() => !form.mounted);

        expect(ids, hasLength(1));
        expect(app.server.applied.single['type'], type);
      });
    }

    testApp('$type cannot be sent while the module is off', (
      tester,
      app,
    ) async {
      await open(app);
      app.turnOffPairs();
      await app.waitFor(find.text('The module “Shared expenses” is off'));

      expect(app.canSubmit, isFalse);
      for (final text in ['sam', 'Dinner', 'Pizza', '60', '30.00']) {
        expect(find.textContaining(text), findsNothing, reason: text);
      }
      expect(find.text('Open the settings'), findsOneWidget);
    });
  }

  testApp('the other one was first to delete the record', (tester, app) async {
    await openRecord(app, 'Delete', DeleteRecordScreen);
    app.server
      ..changeShared(record, {'deleted': true}, isOwn: false)
      ..change();
    await app.waitFor(find.text('This record is deleted'));
    expect(app.canSubmit, isFalse);
  });

  testApp('the other one was first, and only the server knows it', (
    tester,
    app,
  ) async {
    await openRecord(app, 'Delete', DeleteRecordScreen);
    app.server.commandRefusal = ('notFound', const {});
    await app.submit();
    // It is what was wanted.
    await app.waitFor(find.text('The record is deleted'));
  });
}
