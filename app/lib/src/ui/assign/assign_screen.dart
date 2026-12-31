import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../done_message.dart';
import '../entry/closed_period.dart';
import '../exchange/exchange_builder.dart';
import '../ledger/ledger_text.dart';
import '../module_off_block.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'assign_parts.dart';
import 'assign_steps.dart';
import 'assign_subject.dart';

/// Everything that a transaction can have been. Closes with the [Assignment] that
/// is saved (UC-14).
class AssignScreen extends StatefulWidget {
  const AssignScreen({required this.subject, super.key});

  final AssignSubject subject;

  @override
  State<AssignScreen> createState() => _AssignScreenState();
}

class _AssignScreenState extends State<AssignScreen> {
  /// One of the answers that need nothing else.
  late var _chosen = switch (widget.subject.purpose) {
    final PeopleUnexpected assignment => assignment,
    final LargeOther assignment => assignment,
    final OtherIncome assignment => assignment,
    final OwnTransfer assignment when widget.subject.isWhole => assignment,
    _ => null,
  };

  /// In the queue a line says it, and the savings and the payouts have their own
  /// messages.
  void _finish(Assignment saved) =>
      widget.subject.itemId != null ||
          saved is ToSavings ||
          saved is Payout ||
          isTaken(saved)
      ? Navigator.of(context).pop(saved)
      : closeWith(context, AppLocalizations.of(context).assignSaved, saved);

  Future<void> _handleStep(AssignStep open) async {
    final saved = await open(context, widget.subject);

    if (mounted && saved != null) _finish(saved);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.subject.data.settings,
    builder: (context, settings) => _build(
      context,
      // Another device can turn it off meanwhile (UC-24).
      hasDebts: settings.data?.hasDebts ?? widget.subject.hasDebts,
      hasSecond: settings.data?.hasSecondCurrency ?? widget.subject.hasSecond,
      hasShared:
          settings.data?.hasSharedExpenses ??
          widget.subject.ledger?.isOn ??
          false,
      isHidden: settings.data?.hides(widget.subject.currency) ?? false,
    ),
  );

  Widget _build(
    BuildContext context, {
    required bool hasDebts,
    required bool hasSecond,
    required bool hasShared,
    required bool isHidden,
  }) {
    final texts = AppLocalizations.of(context);
    final subject = widget.subject;
    final AssignSubject(:isExpense, :isWhole, :isInPlan, :itemId, :shown) =
        subject;
    final chosen = _chosen;
    final isUnchanged =
        chosen != null && chosen.runtimeType == subject.purpose.runtimeType;
    final isClosed = isInClosedPeriod(
      shown.feed,
      subject.transaction.occurredOn,
    );
    final isDebtOff = subject.purpose is Debt && !hasDebts;
    final isExchange = subject.purpose is Exchange;
    final isSharedOff = subject.purpose?.sharedRecordId != null && !hasShared;
    final isOff =
        isDebtOff || isSharedOff || isExchange && !hasSecond || isHidden;
    final missing = chosen == null
        ? _isStepNow
              ? texts.planUnchanged
              : texts.assignMissing
        : isUnchanged
        ? texts.planUnchanged
        : null;

    return CommandForm(
      data: subject.data,
      command: missing == null ? (id) => subject.command(id, chosen!) : null,
      missing: isOff
          ? texts.moduleOff(
              isDebtOff
                  ? texts.debts
                  : isSharedOff
                  ? texts.sharedExpenses
                  : texts.secondCurrency,
            )
          : missing,
      moduleOff: !isOff
          ? null
          : isHidden
          ? [SecondCurrencyOff(data: subject.data)]
          : [
              SubjectBlock(subject: subject, namesOther: hasSecond),
              ModuleOffBlock(
                data: subject.data,
                title: isDebtOff
                    ? texts.debtModuleOff
                    : isSharedOff
                    ? texts.ledgerModuleOff
                    : texts.exchangeModuleOff,
              ),
            ],
      header: (_) => BackHeader(
        title: texts.assignTitle,
        subtitle: isWhole
            ? texts.transferName
            : isExpense
            ? texts.entryExpense
            : texts.entryIncome,
      ),
      label: texts.save,
      runningLabel: texts.saving,
      finalRefusal: (error) => assignRefusal(texts, error, subject),
      onDone: () => _finish(chosen!),
      others: [
        if (itemId != null && !isWhole && !isOff)
          (
            label: texts.reviewEveryday,
            command: (id) => subject.command(id, const Everyday()),
            isFilled: false,
          ),
      ],
      onOtherDone: () => _finish(const Everyday()),
      builder: (_, _) => [
        SubjectBlock(subject: subject),
        if (isExchange)
          WarningBlock(
            tone: Tone.info,
            title: texts.debtOtherAnswer,
            text: texts.exchangeOtherAnswerText,
          ),
        // Also for the answers that ask for the rest on their own screens.
        if ((subject.debt, subject.linked) case (final debt, final linked)
            when debt != null || linked != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    texts.debtOtherAnswer,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (debt != null)
                  LinkedDebtChange(
                    debt: debt,
                    amount: Money(0, subject.currency),
                  ),
                if (linked != null)
                  LinkedRecordChange(
                    linked: linked,
                    currency: subject.currency,
                    today: dayOf(subject.shown.now),
                    amount: Money(0, subject.currency),
                  ),
              ],
            ),
          ),
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              if (isExpense && isInPlan)
                _answer(
                  const PeopleUnexpected(),
                  texts.assignPeople,
                  switch (_lineLeft) {
                    null => texts.lineWhat,
                    final left => texts.assignPeopleLeft(
                      moneyText(context, left),
                    ),
                  },
                ),
              if (isExpense && !isWhole)
                _answer(const LargeOther(), texts.reviewKeepLarge),
              if (subject.events case final events when events.isNotEmpty)
                _step(
                  texts.eventKind,
                  events.length == 1
                      ? '${events.single.event.name}, '
                            '${dayText(context, events.single.date, today: dayOf(shown.now))}'
                      : _names([
                          for (final option in events) option.event.name,
                        ]),
                  openWhichEvent,
                  isNow: subject.purpose is EventSpend,
                ),
              if (subject.hasPayments)
                _step(
                  texts.paymentKind,
                  subject.payments.isEmpty
                      ? texts.assignPaymentsMarked
                      : _names([
                          for (final PaymentView(:itemId, :occurrence)
                              in subject.payments)
                            ?paymentOn(subject.items, itemId, occurrence)?.name,
                        ]),
                  openWhichPayment,
                  isNow: subject.purpose is PaymentPaid,
                ),
              if (subject.payout != null)
                _step(texts.assignPayout, texts.assignPayoutNote, openPayout),
              if (!isExpense && !isWhole)
                _answer(
                  const OtherIncome(),
                  texts.reviewKeepIncome,
                  subject.isInPlan ? texts.assignIncomeNote : null,
                ),
              if (isWhole)
                _answer(const OwnTransfer(), texts.reviewKeepTransfer),
              if (subject.others.isNotEmpty)
                _step(
                  texts.assignOwn,
                  null,
                  openOwnTransfer,
                  isNow: switch (subject.purpose) {
                    OwnTransfer() => true,
                    ToSavings() => !subject.canBeSaved,
                    _ => isTaken(subject.purpose) && !isExpense,
                  },
                ),
              if (subject.canBeDebt && hasDebts)
                _step(
                  texts.debtOfTransaction,
                  texts.debtOfTransactionNote,
                  openDebt,
                  isNow: subject.purpose is Debt,
                ),
              if (subject.canBeShared && hasShared) ...[
                if (isExpense)
                  _step(
                    texts.ledgerExpense,
                    texts.ledgerExpenseOption,
                    openShared,
                    isNow: subject.purpose is Shared,
                  ),
                _step(
                  texts.ledgerSettlement,
                  texts.ledgerSettlementOption,
                  openSettlement,
                  isNow: subject.purpose is Settlement,
                ),
              ],
              if (subject.canBeExchange && hasSecond)
                _step(
                  texts.exchange,
                  isExpense == (subject.account?.isPrimary ?? true)
                      ? texts.exchangeIsInto
                      : texts.exchangeIsFrom,
                  openExchange,
                ),
              if (isWhole || subject.canBeSaved)
                if (subject.potsOn(subject.creditAccountId) case final pots
                    when pots.isNotEmpty)
                  _step(
                    texts.assignSavings,
                    _names(_potNames(pots)),
                    isWhole ? openWholeSplit : openInflowSplit,
                    isNow: subject.purpose is ToSavings,
                  ),
              if (isExpense || isWhole)
                if (subject.spendableOn(subject.debitAccountId) case final pots
                    when pots.isNotEmpty)
                  _step(
                    texts.entryFromPot,
                    _names(_potNames(pots)),
                    openWholeSpend,
                    isNow: isTaken(subject.purpose),
                  ),
            ],
          ),
        ),
        if (chosen is PeopleUnexpected &&
            !isUnchanged &&
            !isClosed &&
            subject.account != null)
          ?_lineEffect(context),
        if (subject.account == null)
          WarningBlock(tone: Tone.info, title: texts.assignArchived),
        if (isClosed) const ClosedPeriodNote(),
      ],
    );
  }

  /// Null without the line, or when the expense is not of this period.
  Money? get _lineLeft {
    final AssignSubject(:shown, :transaction) = widget.subject;
    final reserve = shown.feed?.current.reserve;

    return reserve?.line == null ||
            widget.subject.account == null ||
            isInClosedPeriod(shown.feed, transaction.occurredOn)
        ? null
        : reserve!.lineLeft;
  }

  List<String> _potNames(List<SavingsView> pots) {
    final texts = AppLocalizations.of(context);

    return [
      for (final view in pots)
        targetName(texts, widget.subject.items, view.target),
    ];
  }

  /// A long list is on the next screen.
  static String _names(List<String> names) =>
      names.length > 3 ? '${names.take(3).join(', ')}…' : names.join(', ');

  Widget _answer(Assignment assignment, String label, [String? note]) =>
      ChoiceOption(
        label: label,
        note: note,
        isSelected: _chosen == assignment,
        onTap: () => setState(() => _chosen = assignment),
      );

  /// [isNow]: that is what was said before.
  Widget _step(
    String label,
    String? note,
    AssignStep open, {
    bool isNow = false,
  }) => ChoiceOption(
    label: label,
    note: note,
    isSelected: isNow && _chosen == null,
    isStep: true,
    onTap: () => _handleStep(open),
  );

  /// What was said before has its own screen.
  bool get _isStepNow => switch (widget.subject.purpose) {
    EventSpend() ||
    PaymentPaid() ||
    ToSavings() ||
    Debt() ||
    Shared() ||
    Settlement() => true,
    OwnTransfer() => !widget.subject.isWhole,
    final purpose => isTaken(purpose),
  };

  /// What "for people" takes from the line and from the reserve (UC-5.7).
  Widget? _lineEffect(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final subject = widget.subject;
    final reserve = subject.shown.feed?.current.reserve;
    if (reserve == null) return null;

    final amount = subject.amount;
    final fromLine = _smaller(amount, reserve.lineLeft);
    final fromReserve = _smaller(amount - fromLine, reserve.amount);
    final rest = amount - fromLine - fromReserve;
    String money(Money amount) => moneyText(context, amount);

    return WarningBlock(
      tone: fromLine == amount ? Tone.info : Tone.warn,
      icon: Icons.shield_outlined,
      title: [
        if (fromLine.minor > 0) texts.assignFromLine(money(fromLine)),
        if (fromReserve.minor > 0) texts.assignFromReserve(money(fromReserve)),
        if (rest.minor > 0) texts.assignUncovered(money(rest)),
      ].join(', '),
      text: fromReserve.minor > 0
          ? texts.assignReserveBecomes(money(reserve.amount - fromReserve))
          : null,
    );
  }

  static Money _smaller(Money a, Money b) => (a - b).isNegative ? a : b;
}

/// Opens [AssignScreen].
Future<Assignment?> openAssign(BuildContext context, AssignSubject subject) =>
    Navigator.of(context).push(
      MaterialPageRoute<Assignment>(
        builder: (_) => AssignScreen(subject: subject),
      ),
    );
