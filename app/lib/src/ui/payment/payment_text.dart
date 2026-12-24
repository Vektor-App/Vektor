import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';

/// Whether [payment] belongs to the period that the late payout will open: from
/// its expected date on.
bool isOfNextPeriod(PaymentView payment, FeedView feed) =>
    switch (feed.canSpend.nextExpectedPayout) {
      null => false,
      final payout => payment.occurrence.compareTo(payout) >= 0,
    };

String paymentStateText(
  AppLocalizations texts,
  PaymentMark mark, {
  required bool isAhead,
}) => switch (mark) {
  PaymentMark.unpaid =>
    isAhead ? texts.paymentUnpaidAhead : texts.paymentUnpaid,
  PaymentMark.paid => isAhead ? texts.paymentPaidAhead : texts.paymentPaid,
  PaymentMark.skipped => texts.paymentSkipped,
  PaymentMark.outside => texts.paymentOutside,
};

/// The transaction that looks like the payment.
String? matchOf(FeedView feed, String itemId, LocalDate occurrence) => feed
    .suggestions
    .whereType<PaymentMatch>()
    .where((match) => match.itemId == itemId && match.occurrence == occurrence)
    .firstOrNull
    ?.transactionId;
