import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../plan/date_field.dart';
import '../plan/plan_item_name.dart';
import '../plan/plan_note.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../plan/change_scope.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'savings_effect.dart';
import 'savings_form.dart';

/// The emergency cushion, for the first time or another one from some day on
/// (UC-6, UC-10).
class CushionFormScreen extends StatefulWidget {
  const CushionFormScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    this.item,
    this.from,
    this.scope,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// The cushion to change, with all its versions. Null: there is none yet.
  final PlanItem? item;

  /// The day that is offered first. Null: that of the next payout.
  final LocalDate? from;

  /// The question what to change, see `ChangeScope`. Null: it was not asked.
  final Scope? scope;

  @override
  State<CushionFormScreen> createState() => _CushionFormScreenState();
}

class _CushionFormScreenState extends State<CushionFormScreen> {
  late final _was =
      (switch (widget.from) {
                final from? => widget.item?.at(from),
                null => null,
              } ??
              widget.item?.versions
                  .map((version) => version.data)
                  .nonNulls
                  .lastOrNull)
          as Cushion?;
  late final _size = _field(_was?.size);
  late final _contribution = switch (widget.scope?.typed.text) {
    null => _field(_was?.contribution),
    final typed => TextEditingController(text: typed),
  };
  final _opening = TextEditingController();
  final _reason = TextEditingController();

  /// Null: the first savings account, for a change that of the cushion.
  Account? _account;

  /// Null: the day that is offered first.
  LocalDate? _from;

  TextEditingController _field(Money? amount) => TextEditingController(
    text: amount == null ? '' : moneyInputText(context, amount),
  );

  @override
  void dispose() {
    _size.dispose();
    _contribution.dispose();
    _opening.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _handleChange() => setState(() {});

  void _handleHint(Money size) =>
      setState(() => _size.text = moneyInputText(context, size));

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final CushionFormScreen(:data, :currency, :timeZone, :item) = widget;

    return SavingsFormBuilder(
      data: data,
      timeZone: timeZone,
      title: texts.savingsCushion,
      accountId: _account?.id ?? _was?.accountId,
      builder: (context, shown, account) {
        final feed = shown.feed;
        final today = dayOf(shown.now);
        final from = item == null
            ? today
            : _from ??
                  widget.from ??
                  changeFrom(item, feed?.canSpend.nextExpectedPayout, today);
        final was = item?.at(from) as Cushion? ?? _was;
        final size = AmountField.parse(_size.text, currency);
        final contribution = AmountField.parse(_contribution.text, currency);
        final opening = AmountField.parse(_opening.text, currency);
        final reason = _reason.text.trim();
        final hint = feed?.hints.cushionSize;
        final next =
            size == null ||
                size.minor == 0 ||
                contribution == null ||
                contribution.minor == 0
            ? null
            : Cushion(
                accountId: account.id,
                size: size,
                contribution: contribution,
              );
        final missing = size == null || size.minor == 0
            ? texts.thresholdMissing
            : next == null
            ? texts.potEachMissing
            : item == null
            ? null
            : '${next.toJson()}' == '${was?.toJson()}'
            ? texts.planUnchanged
            : reason.isEmpty
            ? texts.planReasonMissing
            : null;

        return CommandForm(
          data: data,
          command: missing != null
              ? null
              : (id) => item == null
                    ? AddPlanItem(
                        id,
                        data: next!,
                        effectiveFrom: today,
                        opening: opening?.minor == 0 ? null : opening,
                      )
                    : RevisePlanItem(
                        id,
                        itemId: item.id,
                        data: next!,
                        effectiveFrom: from,
                        reason: reason,
                      ),
          missing: missing,
          header: (_) => BackHeader(
            onBack: () => Navigator.of(context).maybePop(),
            title: item == null ? texts.savingsCushion : texts.cushionEditTitle,
            subtitle: texts.cushionWhat,
          ),
          label: item == null ? texts.cushionSave : texts.planChangeSave,
          runningLabel: texts.saving,
          staysAboveKeyboard: true,
          fieldErrors: {
            'reason': texts.planReasonRefused,
            'opening': texts.potOpeningRefused,
          },
          unconfirmedText: planUnconfirmed(texts, isNew: item == null),
          unconfirmedLeave: planLeave(texts, isNew: item == null),
          finalRefusal: (error) => planRefusal(texts, error),
          onDone: () => closeWith(context, texts.planSaved),
          builder: (errorOf, _) => [
            ?widget.scope?.question,
            CardGroup(
              children: [
                SunBlock(
                  child: AmountField(
                    label: texts.cushionSize,
                    controller: _size,
                    currency: currency,
                    isLarge: true,
                    hint: was == null || was.size == size
                        ? null
                        : texts.planWas(moneyText(context, was.size)),
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _handleChange(),
                  ),
                ),
                if (hint != null)
                  WarningBlock(
                    tone: Tone.info,
                    title: texts.cushionHint(moneyText(context, hint)),
                    text: texts.cushionHintText,
                    actions: [
                      if (hint != size)
                        TextButton(
                          onPressed: () => _handleHint(hint),
                          child: Text(texts.cushionUse),
                        ),
                    ],
                  ),
              ],
            ),
            AppCard(
              child: CardFields(
                children: [
                  AmountField(
                    label: texts.potEach,
                    controller: _contribution,
                    currency: currency,
                    hint: texts.cushionEachHint,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      widget.scope?.typed.text = _contribution.text;
                      _handleChange();
                    },
                  ),
                  SavingsAccountField(
                    accounts: shown.planAccounts,
                    value: account,
                    onChanged: (account) => setState(() => _account = account),
                  ),
                  if (item == null)
                    AmountField(
                      label: texts.potOpening,
                      controller: _opening,
                      currency: currency,
                      hint: texts.potOpeningHint,
                      error: errorOf('opening'),
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _handleChange(),
                    )
                  else ...[
                    DateField(
                      label: texts.planFrom,
                      value: from,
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
                ],
              ),
            ),
            if (next != null && feed != null)
              if (payoutsFrom(feed, from) case final payouts)
                SavingsEffect(
                  missing:
                      next.size - setAsideBy(feed, item?.id, payouts, opening),
                  contribution: next.contribution,
                  date: null,
                  payouts: payouts,
                  today: today,
                  isSame: switch (item?.at(from)) {
                    Cushion(:final size, :final contribution) =>
                      size == next.size && contribution == next.contribution,
                    _ => false,
                  },
                  isCushion: true,
                ),
          ],
        );
      },
    );
  }
}
