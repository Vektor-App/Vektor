import 'dart:math';

import 'package:material_ui/material_ui.dart' hide Chip, Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../feed/can_spend.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../plan/plan_note.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import 'savings_used.dart';
import 'savings_text.dart';

/// Which goals a transfer to the savings is for. Closes with true when that is
/// saved (UC-6.4).
class SplitScreen extends StatefulWidget {
  const SplitScreen({
    required this.data,
    required this.timeZone,
    required this.amount,
    required this.fromName,
    required this.toId,
    required this.toName,
    required this.day,
    required this.savings,
    required this.splits,
    required this.command,
    this.canBePlain = false,
    this.asksOrigin = false,
    this.origin,
    this.isOfOpenPeriod = false,
    this.onOpen,
    this.onMayBeSaved,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// Of the transfer.
  final Money amount;

  /// Null when it is not known.
  final String? fromName;

  /// The account it goes to. Only the pots there can get a part.
  final String toId;
  final String toName;
  final LocalDate day;

  /// Of every account.
  final List<SavingsView> savings;

  /// What is filled in at first.
  final Map<SavingsTarget, Money> splits;

  /// Saves what the transfer is for.
  final Command Function(CommandId id, Assignment assignment) command;

  /// Offers that it is for no goal.
  final bool canBePlain;

  /// Only its credit is known: the user says where the money is from.
  final bool asksOrigin;

  /// What is chosen at first. Null: nothing.
  final MoneyOrigin? origin;

  /// Then money from an own account counts as a contribution of this period.
  final bool isOfOpenPeriod;

  /// Opens the transaction of a transfer that is recorded already.
  final VoidCallback? onOpen;

  /// Whether a new transfer may be recorded: a try runs, or its answer was lost.
  /// Null: it is there already, and nothing can be there twice.
  final ValueChanged<bool>? onMayBeSaved;

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  late final _pots = [
    for (final view in widget.savings)
      if (view.accountId == widget.toId) view,
  ];

  late var _origin = widget.origin;

  /// Also of what has left the account since.
  late final _amounts = {
    for (final target in {
      for (final view in _pots) view.target,
      ...widget.splits.keys,
    })
      target: TextEditingController(
        text: switch (widget.splits[target]) {
          null => '',
          final amount => moneyInputText(context, amount),
        },
      ),
  };

  @override
  void dispose() {
    for (final controller in _amounts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final SplitScreen(
      :data,
      :timeZone,
      :amount,
      :fromName,
      :toName,
      :day,
      :savings,
      :command,
      :asksOrigin,
      :onOpen,
      :onMayBeSaved,
    ) = widget;
    final Money(:currency) = amount;
    final parts = [
      for (final MapEntry(key: target, value: controller) in _amounts.entries)
        if (AmountField.parse(controller.text, currency) case final part?
            when part.minor > 0)
          Split(target, part),
    ];
    final left = parts.fold(
      amount.minor,
      (left, part) => left - part.amount.minor,
    );
    String money(int minor) => moneyText(context, Money(minor, currency));
    final missing = asksOrigin && _origin == null
        ? texts.originMissing
        : left > 0
        ? texts.splitMissing(money(left))
        : left < 0
        ? texts.splitOver(money(-left))
        : null;
    final isContribution =
        widget.isOfOpenPeriod &&
        parts.isNotEmpty &&
        parts.every(
          (part) => _pots.any(
            (view) => view.target == part.target && view.contribution.minor > 0,
          ),
        );

    return StreamBuilder(
      stream: data.planItems,
      builder: (context, planItems) {
        final items = planItems.data ?? const <PlanItem>[];
        final dayMoved = dayText(
          context,
          day,
          today: dayOf(inTimeZone(data.now(), timeZone)),
        );

        return CommandForm(
          data: data,
          command: missing != null
              ? null
              : (id) => command(
                  id,
                  ToSavings(parts, from: asksOrigin ? _origin : null),
                ),
          missing: missing,
          header: (_) => BackHeader(
            onBack: () => Navigator.of(context).maybePop(),
            title: texts.splitTitle,
            subtitle: asksOrigin
                ? texts.splitToAlone(toName)
                : texts.splitTo(toName),
          ),
          label: texts.save,
          runningLabel: texts.saving,
          staysAboveKeyboard: true,
          unconfirmedText: texts.splitUnconfirmed,
          unconfirmedLeave: onMayBeSaved == null
              ? null
              : (_) => LeaveFormScreen(
                  warning: texts.transferLeaveWarning,
                  text: texts.transferLeaveWarningText,
                ),
          onSubmit: () => onMayBeSaved?.call(true),
          onFailed: ({required isUnconfirmed}) =>
              onMayBeSaved?.call(isUnconfirmed),
          finalRefusal: (error) => error.code == DomainErrorCode.savingsUsed
              ? SavingsUsedBlock(
                  data: data,
                  ids: error.params['list'],
                  savings: savings,
                )
              : planRefusal(texts, error),
          onDone: () => closeWith(
            context,
            asksOrigin ? texts.splitSavedAlone : texts.splitSaved,
            true,
          ),
          others: [
            if (widget.canBePlain)
              (
                label: texts.splitPlain,
                command: (id) => command(id, const OwnTransfer()),
                isFilled: false,
              ),
          ],
          secondary: onOpen == null
              ? null
              : ({required mayBeApplied}) => TextButton(
                  onPressed: mayBeApplied ? null : onOpen,
                  child: Text(texts.splitOpen),
                ),
          builder: (_, submit) => [
            SunBlock(
              child: Builder(
                builder: (context) => MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        asksOrigin ? texts.splitAside : texts.splitMoved,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      MainNumber(
                        amount: amount,
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                      Text(
                        fromName == null
                            ? dayMoved
                            : texts.splitFrom(fromName, dayMoved),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (asksOrigin)
              AppCard(
                child: ChipField(
                  label: texts.originAsk,
                  hint: switch (_origin) {
                    MoneyOrigin.outside => texts.originOutsideHint,
                    MoneyOrigin.own when isContribution => texts.originOwnHint,
                    _ => null,
                  },
                  chips: [
                    for (final origin in MoneyOrigin.values)
                      Chip(
                        label: switch (origin) {
                          MoneyOrigin.own => texts.originOwn,
                          MoneyOrigin.outside => texts.originOutside,
                        },
                        isSelected: origin == _origin,
                        onTap: () => setState(() => _origin = origin),
                      ),
                  ],
                ),
              ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenFields,
                children: [
                  for (final MapEntry(key: target, value: controller)
                      in _amounts.entries)
                    AmountField(
                      label: targetName(texts, items, target),
                      controller: controller,
                      currency: currency,
                      hint: switch (_pots
                          .where((view) => view.target == target)
                          .firstOrNull) {
                        SavingsView(:final left) when left.minor > 0 =>
                          texts.splitNotYet(moneyText(context, left)),
                        _ => null,
                      },
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: missing == null ? submit : null,
                    ),
                  AmountLine(
                    label: texts.splitLeft,
                    amount: Money(left, currency),
                    style: Theme.of(context).textTheme.bodyLarge!,
                    amountStyle: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(
                          color: left == 0
                              ? AppColors.of(context).ok
                              : Theme.of(context).colorScheme.error,
                        ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// All of [amount] for the [target] or for the only one of [pots], else what is
/// not set aside yet, as far as it is enough.
Map<SavingsTarget, Money> proposeSplit(
  Money amount,
  List<SavingsView> pots, {
  SavingsTarget? target,
}) {
  final only = target ?? (pots.length == 1 ? pots.single.target : null);
  if (only != null) return {only: amount};

  final splits = <SavingsTarget, Money>{};
  var rest = amount.minor;

  for (final SavingsView(:target, :left) in pots) {
    final part = min(left.minor, rest);
    if (part <= 0) continue;

    splits[target] = Money(part, amount.currency);
    rest -= part;
  }

  return splits;
}
