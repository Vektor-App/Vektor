import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'payment_text.dart';
import 'suggested_payment.dart';

/// A mandatory payment of one date and what can be said about it (UC-4.3 and
/// UC-4.4).
class PaymentScreen extends StatelessWidget {
  const PaymentScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.itemId,
    required this.occurrence,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String itemId;
  final LocalDate occurrence;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final items = planItems.data;

          if (shown == null || items == null) {
            return ScreenLayout(
              header: BackHeader(title: texts.paymentKind),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          final feed = shown.feed;
          final today = dayOf(shown.now);
          final plan = paymentOn(items, itemId, occurrence);
          final payment = feed?.current.payments
              .where(
                (payment) =>
                    payment.itemId == itemId &&
                    payment.occurrence == occurrence,
              )
              .firstOrNull;
          final header = BackHeader(
            title: plan?.name ?? texts.paymentKind,
            subtitle: texts.paymentOn(
              dayText(context, occurrence, today: today),
            ),
          );
          final offline = shown.offlineSince == null
              ? null
              : OfflineMark(shown: shown);

          if (feed == null || payment == null) {
            return ScreenLayout(
              header: header,
              children: [
                ?offline,
                feed == null
                    ? NoFeedBlock(
                        isUnreadable: shown.isUnreadable,
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                      )
                    : WarningBlock(tone: Tone.info, title: texts.paymentGone),
              ],
            );
          }

          return _PaymentForm(
            data: data,
            feed: feed,
            payment: payment,
            account: shown.accounts
                .where((account) => account.id == plan?.accountId)
                .firstOrNull
                ?.name,
            today: today,
            header: header,
            offline: offline,
          );
        },
      ),
    );
  }
}

class _PaymentForm extends StatelessWidget {
  const _PaymentForm({
    required this.data,
    required this.feed,
    required this.payment,
    required this.account,
    required this.today,
    required this.header,
    required this.offline,
  });

  final UserData data;
  final FeedView feed;
  final PaymentView payment;

  /// The name of its account.
  final String? account;
  final LocalDate today;
  final Widget header;
  final Widget? offline;

  Command Function(CommandId id) _to(
    PaymentMark mark, {
    String? transactionId,
  }) =>
      (id) => MarkPayment(
        id,
        itemId: payment.itemId,
        occurrence: payment.occurrence,
        mark: mark,
        transactionId: transactionId,
      );

  /// Also when only the answer was lost, or another device was faster.
  bool _isApplied(Command command) =>
      command is MarkPayment &&
      command.mark == payment.mark &&
      (command.transactionId ?? payment.transactionId) == payment.transactionId;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final PaymentView(:itemId, :occurrence, :amount, :mark) = payment;
    final isAhead = isOfNextPeriod(payment, feed);
    final match = matchOf(feed, itemId, occurrence);
    final isUnpaid = mark == PaymentMark.unpaid;

    final (label, command) = switch (mark) {
      PaymentMark.unpaid when match != null => (
        texts.paymentPaidWith,
        _to(PaymentMark.paid, transactionId: match),
      ),
      PaymentMark.unpaid => (
        isAhead ? texts.paymentMarkPaidAhead : texts.paymentMarkPaid,
        _to(PaymentMark.paid),
      ),
      PaymentMark.skipped => (texts.paymentBringBack, _to(PaymentMark.unpaid)),
      PaymentMark.paid ||
      PaymentMark.outside => (texts.paymentMarkUnpaid, _to(PaymentMark.unpaid)),
    };

    return CommandForm(
      data: data,
      command: command,
      isApplied: _isApplied,
      header: (_) => header,
      label: label,
      runningLabel: texts.saving,
      others: [
        if (isUnpaid && match != null)
          (
            label: texts.paymentPaidWithout,
            command: _to(PaymentMark.paid),
            isFilled: true,
          ),
        // One of the next period can only be paid.
        if (isUnpaid && !isAhead)
          (
            label: texts.paymentSkip,
            command: _to(PaymentMark.skipped),
            isFilled: false,
          ),
      ],
      finalRefusal: (error) => switch (error.code) {
        DomainErrorCode.closedPeriodsNotRewritten ||
        DomainErrorCode.notFound ||
        DomainErrorCode.invalidPayload => WarningBlock(
          tone: Tone.bad,
          title: texts.paymentChanged,
          text: texts.paymentChangedText,
        ),
        _ => null,
      },
      builder: (_, _) => [
        ?offline,
        _State(
          label: paymentStateText(texts, mark, isAhead: isAhead && !isUnpaid),
          amount: amount,
        ),
        if (isUnpaid && match != null)
          _Match(payment: payment, account: account, today: today),
        ?_note(context, isAhead: isAhead),
      ],
    );
  }

  /// What the mark means for the numbers.
  Widget? _note(BuildContext context, {required bool isAhead}) {
    final texts = AppLocalizations.of(context);
    final PaymentView(:mark, :transactionId) = payment;
    final next = _next;
    final (title, text) = switch (mark) {
      _ when isAhead => (
        texts.paymentNextPeriod,
        mark == PaymentMark.unpaid ? texts.paymentNextPeriodText : null,
      ),
      PaymentMark.unpaid => (null, null),
      PaymentMark.skipped => (
        texts.paymentNotCounted,
        next == null
            ? texts.paymentPlanSame
            : texts.paymentNext(dayText(context, next, today: today)),
      ),
      PaymentMark.paid || PaymentMark.outside => (
        texts.paymentSettled,
        transactionId == null ? null : texts.paymentLinked,
      ),
    };

    return title == null
        ? null
        : WarningBlock(
            tone: Tone.info,
            icon: Icons.flag_outlined,
            title: title,
            text: text,
          );
  }

  /// The date of the same item that the forecast has first.
  LocalDate? get _next => [
    for (final PayoutView(:deductions) in feed.payouts)
      for (final PayoutDeduction(:kind, :items) in deductions)
        if (kind == PayoutDeductionKind.payments)
          for (final CanSpendItem(:id, :occurrence) in items)
            if (id == payment.itemId) ?occurrence,
  ].firstOrNull;
}

/// The main number of the screen.
class _State extends StatelessWidget {
  const _State({required this.label, required this.amount});

  final String label;
  final Money amount;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: textTheme.bodyLarge),
              MainNumber(amount: amount, style: textTheme.displayMedium),
            ],
          ),
        );
      },
    ),
  );
}

/// The transaction that looks like the payment.
class _Match extends StatelessWidget {
  const _Match({
    required this.payment,
    required this.account,
    required this.today,
  });

  final PaymentView payment;
  final String? account;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              texts.paymentWhich,
              style: Theme.of(context).textTheme.titleMedium!,
            ),
          ),
          MatchText(
            account: account,
            text: texts.paymentLooksRight(
              moneyText(context, payment.amount),
              dayText(context, payment.occurrence, today: today),
            ),
          ),
        ],
      ),
    );
  }
}
