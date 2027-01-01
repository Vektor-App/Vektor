import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';

/// Without the real letters, see `forecast_contrast_test.dart`.
void main() {
  for (final brightness in Brightness.values) {
    testApp('the offer, the plan and a payment can be read: '
        '${brightness.name}', (tester, app) async {
      final card = app.server.addAccount('Card', minor: 98020);
      final item = app.server.addPlanVersion(
        MandatoryPayment(
          name: 'Internet',
          amount: euros(24),
          frequency: const EveryPeriod(5),
          accountId: card,
        ),
      );
      app.server.addPlanVersion(EverydaySpending(euros(900)));
      final occurrence = LocalDate(2027, 1, 5);
      final expense = app.server.addTransaction(card, -2450);
      app.server.addTransaction(card, -3000);
      app.server.editFeed = (feed) => withPayments(
        withForecast(feed),
        [
          PaymentView(
            itemId: item,
            occurrence: occurrence,
            amount: euros(24),
            mark:
                app.server.paymentMarks['$item $occurrence']?.mark ??
                PaymentMark.unpaid,
            transactionId:
                app.server.paymentMarks['$item $occurrence']?.transactionId,
          ),
        ],
        spent: 1010,
        everyday: Hint(amount: euros(872.4), periods: 6),
        suggestions: [
          if (app.server.paymentMarks.isEmpty)
            PaymentMatch(
              itemId: item,
              occurrence: occurrence,
              transactionId: expense,
            ),
        ],
      );
      await app.show(brightness: brightness, size: const Size(390, 1600));
      await app.signIn();
      await app.waitFor(find.text('Yes, paid'));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await app.tap(find.text('Open the payment'));
      await app.waitFor(find.text('Paid with this transaction'));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await app.tap(find.text('Choose another transaction'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await app.tap(find.byTooltip('Back').last);
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      await app.tap(find.byIcon(Icons.article_outlined));
      await app.waitFor(find.text('Use it as the new amount'));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await app.tap(find.text('Add a payment'));
      await app.waitFor(find.text('New payment'));
      await app.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await app.tap(find.text('5'));
      await app.waitFor(find.text('Count it too'));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      await app.tap(find.byIcon(Icons.notes_rounded));
      await app.waitFor(find.text('Yes, paid'));
      await app.tap(find.text('Yes, paid'));
      await app.waitFor(find.text('Undo'));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
