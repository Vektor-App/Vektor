import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../history/became_text.dart';
import '../money_text.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'cancel_withdrawal_screen.dart';
import 'spend_screen.dart';
import 'take_saved.dart';

/// What the money of a transaction has taken out of a savings pot or of the
/// cushion, with ways to change it. Before that is said, a button to say it.
class TakenCard extends StatelessWidget {
  const TakenCard({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.debit,
    required this.name,
    required this.shown,
    required this.all,
    super.key,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// The side of the account that the money left.
  final AccountTransaction debit;
  final String name;
  final FeedData shown;

  /// The transactions of every account.
  final List<AccountTransaction> all;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (_, items) => StreamBuilder(
      stream: data.savingsEvents,
      builder: (_, events) => StreamBuilder(
        stream: data.transfers,
        builder: (context, transfers) => _build(
          context,
          items.data ?? const [],
          events.data ?? const [],
          transfers.data,
        ),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    List<PlanItem> items,
    List<SavingsEvent> events,
    List<Transfer>? transfers,
  ) {
    if (transfers == null) return const SizedBox.shrink();

    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final isOffline = shown.offlineSince != null;
    final assignment =
        transferOf(transfers, debit)?.assignment ?? debit.assignment;
    final canChange = canBeTaken(
      debit,
      assignment,
      shown.feed?.savings ?? const [],
    );
    void handleSpend() => openSpend(
      context,
      data: data,
      currency: currency,
      timeZone: timeZone,
      debit: debit,
      name: name,
      shown: shown,
      assignment: assignment,
    );
    final isGone = switch (assignment) {
      FromGoal(:final goalId) =>
        shown.feed?.savings.every((view) => view.itemId != goalId) ?? false,
      _ => false,
    };
    final saved =
        debit.assignment is LargeOther && !isPaidBack(debit, transfers, all)
        ? savedFor(debit, shown)
        : null;
    final change = saved != null
        ? SecondaryButton(
            label: texts.reviewTakeSaved,
            onPressed: isOffline
                ? null
                : () => openTakeSaved(
                    context,
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                    transaction: debit,
                    saved: saved,
                    accounts: shown.accounts,
                  ),
          )
        : canChange
        ? SecondaryButton(
            label: isTaken(assignment) ? texts.spentChange : texts.entryFromPot,
            onPressed: isOffline ? null : handleSpend,
          )
        : null;
    final offline = isOffline ? ButtonNote(texts.savingsOffline) : null;

    final taken = !isTaken(assignment)
        ? null
        : takenOf(
            events,
            transfers,
          ).where((event) => event.transactionId == debit.id).firstOrNull;

    if (taken == null) {
      return change == null
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpace.inline,
              children: [change, ?offline],
            );
    }

    final (
      :target,
      :amount,
      :was,
      :became,
      :reason,
      id: _,
      isOpening: _,
      isCancel: _,
      :recoveryDate,
      transactionId: _,
      at: _,
    ) = taken;
    final rest = -debit.minor + amount;
    final isCushion = target.itemId == null;
    String money(int minor) => moneyText(context, Money(minor, currency));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              for (final (label, end) in [
                (
                  texts.spentFrom,
                  Text(
                    targetName(texts, items, target),
                    style: textTheme.bodyLarge,
                  ),
                ),
                (
                  texts.spentTaken,
                  Text(money(-amount), style: textTheme.bodyLarge),
                ),
                if (rest > 0)
                  (
                    texts.spentRest,
                    Text(money(rest), style: textTheme.bodyLarge),
                  ),
                if (isCushion)
                  (
                    texts.savingsCushion,
                    BecameText(
                      was: money(was),
                      became: money(became),
                      style: textTheme.bodyLarge!,
                    ),
                  ),
                if (reason != null)
                  (texts.spentReason, Text(reason, style: textTheme.bodyLarge)),
                if (recoveryDate case final day?)
                  (
                    texts.spentFull,
                    Text(
                      dayText(context, day, today: dayOf(shown.now)),
                      style: textTheme.bodyLarge,
                    ),
                  ),
              ])
                EndLine(
                  label: label,
                  style: textTheme.bodyMedium!.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  end: end,
                ),
            ],
          ),
        ),
        if (isGone)
          ButtonNote(texts.spentClosed)
        else
          Wrap(
            spacing: AppSpace.inline,
            runSpacing: AppSpace.inline,
            children: [
              ?change,
              SecondaryButton(
                label: isCushion ? texts.withdrawalCancel : texts.spendUndo,
                onPressed: isOffline
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CancelWithdrawalScreen(
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            taken: taken,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        if (!isGone) ?offline,
      ],
    );
  }
}
