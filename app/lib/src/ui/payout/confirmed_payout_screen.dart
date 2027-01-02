import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/confirmed_payout.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../empty_state.dart';
import '../feed/feed_notes.dart';
import '../history/became_text.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../plan/one_offs.dart';
import '../plan/plan_item_name.dart';
import '../savings/priority_text.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'allocation_card.dart';
import 'allocation_result.dart';
import 'correct_payout_screen.dart';
import 'payout_data_builder.dart';
import 'payout_text.dart';
import 'replace_transaction_screen.dart';

/// The payout that has opened the current period: whether it is enough, and what
/// can be corrected (UC-9).
class ConfirmedPayoutScreen extends StatefulWidget {
  const ConfirmedPayoutScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  State<ConfirmedPayoutScreen> createState() => _ConfirmedPayoutScreenState();
}

class _ConfirmedPayoutScreenState extends State<ConfirmedPayoutScreen> {
  SavingsTarget? _target;
  final _part = TextEditingController();
  var _isPart = false;

  SetDeviation? _sent;

  /// The answer to [_sent] was lost: only the same one may be sent again, or
  /// the pot would get it twice.
  var _isUnconfirmed = false;

  @override
  void dispose() {
    _part.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PayoutDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, data) {
      final texts = AppLocalizations.of(context);
      if (data == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.payoutThis),
          children: [AppCard(child: Text(texts.devicesLoading))],
        );
      }

      final PayoutData(:shown, :payouts, :periods) = data;
      final period = periods.where((period) => period.end == null).firstOrNull;
      final payout = payouts
          .where((payout) => payout.id == period?.payoutId)
          .firstOrNull;
      final allocation = shown.feed?.current.allocation;

      if (period == null || payout == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.payoutThis),
          children: [
            if (shown.offlineSince != null) OfflineMark(shown: shown),
            EmptyState(
              title: texts.payoutThisNone,
              text: texts.payoutThisNoneText,
            ),
          ],
        );
      }

      return _build(context, data, payout, period.id, allocation);
    },
  );

  Widget _build(
    BuildContext context,
    PayoutData data,
    ConfirmedPayout payout,
    String periodId,
    AllocationView? allocation,
  ) {
    final texts = AppLocalizations.of(context);
    final ConfirmedPayoutScreen(data: user, :currency, :timeZone) = widget;
    final PayoutData(:shown, :items, :transactions) = data;
    final today = dayOf(shown.now);
    final amount = Money(payout.amount, currency);
    final savings = shown.feed?.savings ?? const <SavingsView>[];
    final cuts = allocation?.cuts ?? const <AllocationCut>[];
    final rooms = allocation == null
        ? const <SavingsTarget, Money>{}
        : surplusRooms(
            _orderOf(items, today, shown.feed),
            savings,
            allocation.free,
            (view) => view.size - view.accumulated - view.left,
          );
    final target = rooms.containsKey(_target)
        ? _target
        : rooms.keys.firstOrNull;
    final surplus = target == null
        ? null
        : surplusOf(room: rooms[target]!, isPart: _isPart, part: _part.text);
    final inflow = transactions
        .where((transaction) => transaction.id == payout.transactionId)
        .firstOrNull;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    final header = BackHeader(
      title: texts.payoutOn(dayText(context, payout.actual, today: today)),
      subtitle: texts.payoutThis,
    );
    final corrections = [
      SecondaryButton(
        label: texts.payoutCorrect,
        onPressed: () => open(
          CorrectPayoutScreen(
            data: user,
            currency: currency,
            payout: payout,
            free: allocation?.free,
          ),
        ),
      ),
      TextButton(
        onPressed: () => open(
          ReplaceTransactionScreen(
            data: user,
            currency: currency,
            timeZone: timeZone,
          ),
        ),
        child: Text(
          payout.transactionId == null ? texts.payoutLink : texts.payoutReplace,
        ),
      ),
    ];
    final children = [
      if (shown.offlineSince != null) OfflineMark(shown: shown),
      CardGroup(
        children: [
          AllocationSum(
            label: amount.minor == 0
                ? texts.payoutWasNone
                : texts.payoutYouReceived,
            amount: amount,
            note: switch (payout.forecast) {
              null => null,
              final forecast => expectedText(context, forecast),
            },
            allocation: allocation,
          ),
          if (payout.history.isNotEmpty)
            _Corrections(
              changes: payout.history,
              currency: currency,
              timeZone: timeZone,
              today: today,
            ),
          if (allocation != null) ...[
            AllocationResult(allocation: allocation),
            if (target != null)
              SurplusField(
                rooms: rooms,
                plan: items,
                chosen: target,
                part: _part,
                isPart: _isPart,
                onChoose: (target) => setState(() => _target = target),
                onPart: (isPart) => setState(() => _isPart = isPart),
                onChanged: () => setState(() {}),
              ),
          ],
        ],
      ),
      if (allocation != null)
        OneOffBuilder(
          data: user,
          builder: (_, oneOffs) => AllocationCard(
            allocation: allocation,
            plan: items,
            oneOffs: oneOffs,
          ),
        ),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.inline,
          children: [
            Semantics(
              header: true,
              child: WholeWords(
                texts.payoutInflow,
                style: Theme.of(context).textTheme.titleMedium!,
              ),
            ),
            if (inflow == null)
              Text(
                payout.transactionId == null
                    ? texts.payoutNoInflow
                    : texts.payoutInflowMissing,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            else
              PaymentExpense(
                transaction: inflow,
                accounts: shown.allAccounts,
                currency: currency,
                now: shown.now,
                timeZone: timeZone,
              ),
          ],
        ),
      ),
    ];

    if (cuts.isEmpty && target == null && !_isUnconfirmed) {
      return ScreenLayout(
        header: header,
        actions: corrections,
        children: children,
      );
    }

    final view = savings.where((view) => view.target == target).firstOrNull;
    final sent = _sent;
    final command = _isUnconfirmed && sent != null
        ? (CommandId id) => SetDeviation(
            id,
            periodId: sent.periodId,
            item: sent.item,
            change: sent.change,
          )
        : cuts.isNotEmpty
        ? (CommandId id) => _cut(id, periodId, cuts.first)
        : surplus == null
        ? null
        : (CommandId id) => SetDeviation(
            id,
            periodId: periodId,
            item: ItemRef(view!.itemId),
            change: ExtraContribution(surplus),
          );

    return CommandForm(
      data: user,
      command: command,
      missing: command == null ? texts.payoutPartMissing : null,
      // The plan of one item is changed by one command. Sent again, a cut
      // changes nothing.
      send: (command) async {
        _sent = command as SetDeviation;
        await user.submit(command);

        for (final cut in cuts) {
          if (cut.item == command.item) continue;

          await user.submit(_cut(user.newCommandId(), periodId, cut));
        }
      },
      header: (_) => header,
      label: cuts.isNotEmpty
          ? texts.payoutCutAccept
          : target == null
          ? texts.tryAgain
          : texts.payoutAdd(
              moneyText(context, surplus ?? rooms[target]!),
              targetName(texts, items, target),
            ),
      runningLabel: texts.saving,
      unconfirmedText: texts.splitUnconfirmed,
      unconfirmedLeave: (_) => LeaveFormScreen(
        warning: texts.payoutChangeLeave,
        text: texts.payoutLeaveWarningText,
      ),
      onFailed: ({required isUnconfirmed}) =>
          setState(() => _isUnconfirmed = isUnconfirmed),
      onDone: () => closeWith(context, _doneText(context, items)),
      secondary: ({required mayBeApplied}) => IgnorePointer(
        ignoring: mayBeApplied,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: corrections,
        ),
      ),
      builder: (_, _) => children,
    );
  }

  /// The feed can be of after the change already, so what was sent counts.
  String _doneText(BuildContext context, List<PlanItem> items) {
    final texts = AppLocalizations.of(context);
    final SetDeviation(:item, :change) = _sent!;

    return change is ExtraContribution
        ? texts.payoutAdded(
            moneyText(context, change.amount),
            potName(texts, items, item.itemId),
          )
        : texts.payoutCutSaved;
  }

  SetDeviation _cut(CommandId id, String periodId, AllocationCut cut) =>
      SetDeviation(
        id,
        periodId: periodId,
        item: cut.item,
        change: SetAmount(cut.to),
      );

  List<PriorityRef> _orderOf(
    List<PlanItem> items,
    LocalDate today,
    FeedView? feed,
  ) => rankingOf(
    items,
    switch (planItemOf<Priorities>(items, today)?.at(today)) {
      Priorities(:final order) => order,
      _ => const [],
    },
    today,
    feed,
  );
}

/// What was corrected in the amount of the payout.
class _Corrections extends StatelessWidget {
  const _Corrections({
    required this.changes,
    required this.currency,
    required this.timeZone,
    required this.today,
  });

  final List<PayoutChange> changes;
  final Currency currency;
  final String timeZone;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    String money(int minor) => moneyText(context, Money(minor, currency));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              texts.payoutCorrections,
              style: textTheme.titleMedium!,
            ),
          ),
          for (final (:at, :was, :became, :reason) in changes.reversed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BecameText(
                  was: money(was),
                  became: money(became),
                  style: textTheme.bodyLarge!,
                ),
                Text(
                  [
                    dayText(
                      context,
                      dayOf(inTimeZone(at, timeZone)),
                      today: today,
                    ),
                    if (reason != null) texts.planReasonSaid(reason),
                  ].join(', '),
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
