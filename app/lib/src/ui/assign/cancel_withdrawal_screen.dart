import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../history/became_text.dart';
import '../money_text.dart';
import '../savings/savings_text.dart';
import '../savings/savings_used.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'status_line.dart';

/// Asks before the money of a purchase goes back to its savings pot, or to the
/// cushion. Closes with true when it is there (UC-11).
class CancelWithdrawalScreen extends StatelessWidget {
  const CancelWithdrawalScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.taken,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// A spend or a withdrawal that still counts.
  final SavingsEvent taken;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (_, items) => StreamBuilder(
      stream: data.transfers,
      builder: (_, transfers) => StreamBuilder(
        stream: data.transactions,
        builder: (_, transactions) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) {
            final texts = AppLocalizations.of(context);
            final sides = transactions.data;
            if (shown == null || transfers.data == null || sides == null) {
              return ScreenLayout(
                header: BackHeader(
                  title: taken.target.itemId == null
                      ? texts.withdrawalCancelTitle
                      : texts.spendUndoTitle,
                ),
                children: [AppCard(child: Text(texts.devicesLoading))],
              );
            }

            final creditId = transfers.data!
                .where((transfer) => transfer.debitId == taken.transactionId)
                .firstOrNull
                ?.creditId;
            final credit = sides
                .where((side) => side.id == creditId)
                .firstOrNull;
            final textTheme = Theme.of(context).textTheme;
            final target = taken.target;
            final isCushion = target.itemId == null;
            final savings = shown.feed?.savings;
            final view = savings
                ?.where((view) => view.target == target)
                .firstOrNull;
            final title = isCushion ? texts.withdrawalCancel : texts.spendUndo;
            final became = (view?.accumulated.minor ?? 0) - taken.amount;

            return CommandForm(
              data: data,
              command: (id) =>
                  CancelWithdrawal(id, transactionId: taken.transactionId!),
              header: (_) => BackHeader(
                title: isCushion
                    ? texts.withdrawalCancelTitle
                    : texts.spendUndoTitle,
                subtitle: [
                  dayText(
                    context,
                    dayOf(inTimeZone(taken.at, timeZone)),
                    today: dayOf(inTimeZone(data.now(), timeZone)),
                  ),
                  moneyText(context, Money(-taken.amount, currency)),
                ].join(', '),
              ),
              label: title,
              runningLabel: texts.saving,
              finalRefusal: (error) => error.code == DomainErrorCode.savingsUsed
                  ? SavingsUsedBlock(
                      data: data,
                      ids: error.params['list'],
                      savings: savings,
                    )
                  : null,
              onDone: () => closeWith(
                context,
                isCushion ? texts.withdrawalCancelled : texts.spendUndone,
                true,
              ),
              secondary: ({required mayBeApplied}) => TextButton(
                onPressed: mayBeApplied
                    ? null
                    : () => Navigator.of(context).pop(),
                child: Text(texts.withdrawalLeave),
              ),
              builder: (_, _) => [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpace.betweenCards,
                    children: [
                      if (view != null)
                        EndLine(
                          label: targetName(
                            texts,
                            items.data ?? const [],
                            target,
                          ),
                          style: textTheme.bodyMedium!,
                          end: BecameText(
                            was: moneyText(context, view.accumulated),
                            became: moneyText(context, Money(became, currency)),
                            style: textTheme.bodyLarge!,
                          ),
                        ),
                      if (view != null &&
                          view.status == SavingsStatus.recovering &&
                          became >= view.size.minor)
                        StatusLine(
                          was: texts.savingsRecovering,
                          became: texts.savingsFull,
                        ),
                      Text(texts.withdrawalCancelText),
                    ],
                  ),
                ),
                if (credit != null)
                  WarningBlock(
                    tone: Tone.warn,
                    title: texts.withdrawalTransferStays(
                      accountName(texts, shown.allAccounts, credit.accountId),
                    ),
                    text: texts.withdrawalTransferStaysText,
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
