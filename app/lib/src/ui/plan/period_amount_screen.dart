import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../entry/entry_builder.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import 'change_scope.dart';
import 'date_field.dart';
import 'plan_effect.dart';
import 'plan_item_name.dart';
import 'reason_field.dart';
import 'plan_note.dart';

/// An amount that every period has once.
enum PeriodAmount { everyday, line }

/// The everyday spending or the "people and the unexpected" line of each period,
/// for the first time or another one from some day on (UC-4, UC-5, UC-10).
class PeriodAmountScreen extends StatefulWidget {
  const PeriodAmountScreen({
    required this.kind,
    required this.data,
    required this.currency,
    required this.today,
    required this.feed,
    required this.from,
    this.item,
    this.amount,
    this.reserve,
    this.scope,
    super.key,
  });

  final PeriodAmount kind;
  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final LocalDate today;

  /// Closed periods are not rewritten. Null when there is none now.
  final FeedView? feed;

  /// The day that is shown first.
  final LocalDate from;

  /// What to change, with all its versions. Null: it is not set yet.
  final PlanItem? item;

  /// The one of the hint.
  final Money? amount;

  /// Where the reserve is kept, asked together with the first amount of the
  /// line.
  final ReserveChoice? reserve;

  /// The question what to change, see `ChangeScope`. Null: it was not asked.
  final Scope? scope;

  @override
  State<PeriodAmountScreen> createState() => _PeriodAmountScreenState();
}

typedef ReserveChoice = ({
  /// The everyday ones.
  List<Account> accounts,

  /// What is shown first. Null without an account.
  Account? account,

  /// It is in the plan already.
  bool isSet,
});

class _PeriodAmountScreenState extends State<PeriodAmountScreen> {
  late final _amount = TextEditingController(
    text:
        widget.scope?.typed.text ??
        switch (widget.amount ?? _on(widget.from)) {
          null => '',
          final amount => moneyInputText(context, amount),
        },
  );
  final _reason = TextEditingController();
  late var _from = widget.from;
  late var _accountId = widget.reserve?.account?.id;

  /// The last one that was sent: the same one is sent again after a lost answer.
  AddPlanItem? _accountCommand;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Money? _on(LocalDate day) => switch (widget.item?.at(day)) {
    EverydaySpending(:final amount) || PeopleLine(:final amount) => amount,
    _ => null,
  };

  void _handleChange() => setState(() {});

  /// The account of the reserve first: the line is not counted without it.
  Future<void> _send(Command command) async {
    final PeriodAmountScreen(:data, :today) = widget;

    // Another device or a try whose answer was lost may have added it.
    if (_reserveOf(await data.planItems.first) == null) {
      final account = ReserveAccount(_accountId!);
      final last = _accountCommand;
      final next =
          last == null || '${last.data.toJson()}' != '${account.toJson()}'
          ? AddPlanItem(
              data.newCommandId(),
              data: account,
              effectiveFrom: today,
            )
          : last;
      _accountCommand = next;
      await data.submit(next);
    }

    await data.submit(command);
  }

  /// The one in the plan now.
  ReserveAccount? _reserveOf(List<PlanItem> items) =>
      planItemOf<ReserveAccount>(
            items,
            widget.today,
          )?.contentFrom(widget.today).firstOrNull
          as ReserveAccount?;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final PeriodAmountScreen(
      :kind,
      :data,
      :currency,
      :today,
      :feed,
      :item,
      :reserve,
      :scope,
    ) = widget;
    final isLine = kind == PeriodAmount.line;
    final amount = AmountField.parse(_amount.text, currency);
    final was = _on(_from);
    final reason = _reason.text.trim();
    final missing = amount == null
        ? texts.everydayMissing
        : reserve != null && reserve.account == null
        ? texts.lineNoAccount
        : item == null
        ? null
        : amount == was
        ? texts.planUnchanged
        : reason.isEmpty
        ? texts.planReasonMissing
        : null;
    PlanItemData content(Money amount) =>
        isLine ? PeopleLine(amount) : EverydaySpending(amount);

    final isNew = item == null && reserve == null;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => item == null
                ? AddPlanItem(id, data: content(amount!), effectiveFrom: _from)
                : RevisePlanItem(
                    id,
                    itemId: item.id,
                    data: content(amount!),
                    effectiveFrom: _from,
                    reason: reason,
                  ),
      missing: missing,
      send: reserve == null ? null : _send,
      unconfirmedText: planUnconfirmed(texts, isNew: isNew),
      unconfirmedLeave: planLeave(texts, isNew: isNew),
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: isLine ? texts.payoutLine : texts.payoutEveryday,
        subtitle: item != null
            ? texts.planChange
            : isLine
            ? texts.lineWhat
            : texts.everydayWhat,
      ),
      label: item == null ? texts.save : texts.planChangeSave,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {'reason': texts.planReasonRefused},
      onDone: () => closeWith(context, texts.planSaved),
      builder: (errorOf, submit) => [
        ?scope?.question,
        SunBlock(
          child: AmountField(
            label: texts.everydayEach,
            controller: _amount,
            currency: currency,
            isLarge: true,
            hint: was == null ? null : texts.planWas(moneyText(context, was)),
            textInputAction: item == null
                ? TextInputAction.done
                : TextInputAction.next,
            onChanged: (_) {
              scope?.typed.text = _amount.text;
              _handleChange();
            },
            onSubmitted: item == null ? submit : null,
          ),
        ),
        if (reserve != null && reserve.account != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                _accountField(texts, reserve),
                Text(
                  texts.lineAccountText,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        if (item != null && was != null && amount != null && amount != was)
          PlanEffect(
            feed: feed,
            item: item,
            from: _from,
            was: was,
            amount: amount,
            today: today,
          ),
        if (item != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenFields,
              children: [
                DateField(
                  label: texts.planFrom,
                  value: _from,
                  today: today,
                  first: feed?.current.start,
                  hint: texts.planFromHint,
                  onChanged: (day) => setState(() => _from = day),
                ),
                ReasonField(
                  controller: _reason,
                  error: errorOf('reason'),
                  onChanged: _handleChange,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _accountField(AppLocalizations texts, ReserveChoice reserve) =>
      StreamBuilder(
        stream: widget.data.planItems,
        builder: (_, items) {
          final kept = _reserveOf(items.data ?? const []);
          final account = reserve.accounts.firstWhere(
            (account) => account.id == (kept?.accountId ?? _accountId),
            orElse: () => reserve.account!,
          );

          return kept != null || !items.hasData && reserve.isSet
              ? LabeledField.choice(
                  label: texts.lineAccount,
                  value: account.name,
                  onTap: null,
                )
              : AccountField(
                  label: texts.lineAccount,
                  accounts: reserve.accounts,
                  value: account,
                  onChanged: (account) =>
                      setState(() => _accountId = account.id),
                );
        },
      );
}
