import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
import 'can_spend_calculator.dart';
import 'matching.dart';
import 'period_calendar.dart';
import 'user_state.dart';

typedef _Match = ({CanSpendItem payment, Transaction expense});

/// The expenses that look like a mandatory payment (UC-4.3).
abstract final class PaymentMatcher {
  /// At most one for each payment and each transaction: the nearest amount goes
  /// first, then the nearest day, and that is the order of the list.
  static List<PaymentMatch> suggestions(
    UserState state,
    CanSpendView canSpend,
    LocalDate today,
  ) {
    final payments = [
      for (final term in canSpend.terms)
        if (term.kind == CanSpendTermKind.payments) ...term.items,
      // Those after a late payout can be paid in advance.
      if (canSpend.delayed)
        ...CanSpendCalculator.payments(
          state,
          canSpend.nextExpectedPayout!,
          monthAfter(today),
        ),
      // The expense of one that was marked before can come later.
      for (final PaymentView(
            :itemId,
            :occurrence,
            :amount,
            :mark,
            :transactionId,
          )
          in CanSpendCalculator.markablePayments(state, today))
        if (mark == PaymentMark.paid && transactionId == null)
          CanSpendItem(
            id: itemId,
            amount: Money(0, state.currency) - amount,
            occurrence: occurrence,
          ),
    ];
    final matches = <_Match>[
      for (final payment in payments)
        for (final expense in state.transactionsOf(_accountOf(state, payment)))
          if ((expense.assignment == null || expense.assignment is Everyday) &&
              expense.transferId == null &&
              isNear(expense.occurredOn, payment.occurrence!) &&
              isWithin(maxPaymentDifference, expense.amount, payment.amount))
            (payment: payment, expense: expense),
    ]..sort(_byDistance);
    final suggestions = <PaymentMatch>[];

    for (final (:payment, :expense) in matches) {
      final isUsed = suggestions.any(
        (used) =>
            used.transactionId == expense.id ||
            used.itemId == payment.id && used.occurrence == payment.occurrence,
      );

      if (!isUsed) {
        suggestions.add(
          PaymentMatch(
            itemId: payment.id,
            occurrence: payment.occurrence!,
            transactionId: expense.id,
          ),
        );
      }
    }

    return suggestions;
  }

  static String _accountOf(UserState state, CanSpendItem payment) {
    final item = state.planItems.firstWhere((item) => item.id == payment.id);

    return (item.at(payment.occurrence!)! as MandatoryPayment).accountId;
  }

  static int _byDistance(_Match a, _Match b) {
    int compare(int Function(_Match) of) => of(a).compareTo(of(b));

    return [
      compare((m) => (m.expense.amount - m.payment.amount).minor.abs()),
      compare(
        (m) => m.expense.occurredOn.daysUntil(m.payment.occurrence!).abs(),
      ),
      a.payment.occurrence!.compareTo(b.payment.occurrence!),
      a.payment.id.compareTo(b.payment.id),
      a.expense.id.compareTo(b.expense.id),
    ].firstWhere((result) => result != 0, orElse: () => 0);
  }
}
