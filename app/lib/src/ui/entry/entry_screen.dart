import 'package:material_ui/material_ui.dart' hide Chip, Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/pair.dart';
import '../../local/review_item.dart';
import '../../local/settings.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../assign/spend_screen.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../control.dart';
import '../day_text.dart';
import '../debts/debt_form_screen.dart';
import '../done_message.dart';
import '../leave_form_screen.dart';
import '../ledger/record_form_screen.dart';
import '../module_off_block.dart';
import '../money_text.dart';
import '../payout/payout_plan.dart';
import '../savings/close_pot_screen.dart';
import '../savings/split_screen.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'balance_screen.dart';
import 'closed_period.dart';
import 'entry_builder.dart';
import 'moment_field.dart';

/// What is recorded: money that goes, comes or stays with the user.
enum _EntryKind { expense, income, transfer }

/// What else is recorded together with the transaction.
enum _Record { debt, expense, settlement }

/// What to move and where to, when the entry begins as a transfer.
typedef TransferPlan = ({
  Account to,

  /// Nothing yet: 0.
  Money amount,
  SavingsTarget target,

  /// It is of the period that ends before this day. Null: any day.
  LocalDate? before,
});

/// What a purchase is paid from, when the entry begins as one.
typedef SpendPlan = ({
  /// Null: it is asked.
  SavingsTarget? target,

  /// Null: it is typed.
  Money? amount,

  /// The account it was paid with, when that is another one: then it begins as a
  /// transfer.
  Account? to,

  /// The purchase itself is on that account already. Else it is recorded next.
  bool isRecorded,
});

/// A purchase whose money was moved from the savings a moment ago.
typedef PurchasePlan = ({
  Money amount,

  /// Of the transfer, on the clocks of the user. Null: the moment of saving.
  DateTime? moment,

  /// When the cushion that has paid is full again.
  LocalDate? fullOn,

  /// Whether it may have been recorded, though the form does not say so.
  ValueChanged<bool> onMayBeSaved,
});

/// A transaction that is entered by hand (UC-15). An expense or an income is
/// saved on the device first, so it needs no connection. A transfer does.
class EntryScreen extends StatefulWidget {
  const EntryScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.account,
    this.transfer,
    this.spend,
    this.purchase,
    this.instead,
    this.insteadText,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Another one can be chosen.
  final Account account;

  /// Null: an expense comes first.
  final TransferPlan? transfer;
  final SpendPlan? spend;

  /// A large expense. Closes with true when it is recorded, with false when it is
  /// there already.
  final PurchasePlan? purchase;

  /// What this is entered instead of. Closes with true when it is.
  final UnrecognizedItem? instead;

  /// Of that notification, when it is on this device. It is only shown.
  final String? insteadText;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  late final _amount = TextEditingController(
    text: switch (widget.transfer?.amount ??
        widget.spend?.amount ??
        widget.purchase?.amount) {
      final amount? when amount.minor > 0 => moneyInputText(context, amount),
      _ => '',
    },
  );
  late var _kind = widget.transfer == null && widget.spend?.to == null
      ? _EntryKind.expense
      : _EntryKind.transfer;
  var _intent = EntryIntent.everyday;

  /// Of an expense: it was paid from a savings pot or from the cushion.
  late var _isFromPot = widget.spend != null;

  /// Of an expense: it was not everyday, and that is said at once.
  late var _isLarge = widget.purchase != null;

  /// It is of a debt or of a shared ledger: whom it is with is asked next.
  _Record? _record;
  late var _account = widget.account;

  /// Of a transfer. Null: the first one that fits.
  late var _to = widget.transfer?.to ?? widget.spend?.to;

  /// On the clocks of the user. Null: the moment of saving.
  late DateTime? _moment = switch (widget.transfer?.before) {
    null => switch (widget.instead) {
      final item? => inTimeZone(item.postedAt, widget.timeZone),
      null => widget.purchase?.moment,
    },
    final day => atClock(dayBefore(day), widget.timeZone, hour: 12, minute: 0),
  };

  /// Of a transfer or a large expense without a [_moment]: the same one when it is
  /// sent again.
  late final _openedAt = widget.data.now();

  /// Only the one that has opened this from a notification wants to know it.
  bool? _isEntered(bool isSaved) => widget.instead == null ? null : isSaved;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _handleBalance(Account account) async {
    final EntryScreen(:data, :currency, :timeZone) = widget;
    final navigator = Navigator.of(context);
    final isSaved = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => BalanceScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          account: account,
        ),
      ),
    );

    // It was entered instead of the transaction.
    if (mounted && isSaved == true) navigator.pop();
  }

  /// Asks which pots on the account [to] the [amount] is for.
  Future<void> _handleSplit(
    Account from,
    Account to,
    Money amount,
    DateTime moment,
    List<SavingsView> savings,
  ) async {
    final EntryScreen(:data, :timeZone, :transfer) = widget;
    final navigator = Navigator.of(context);
    final target = transfer?.to.id == to.id ? transfer?.target : null;
    final pots = _potsOn(to, savings);
    var mayBeSaved = false;
    final isSaved = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => SplitScreen(
          data: data,
          timeZone: timeZone,
          amount: amount,
          fromName: from.name,
          toId: to.id,
          toName: to.name,
          day: dayOf(moment),
          savings: savings,
          splits: proposeSplit(amount, pots, target: target),
          command: (id, assignment) => RecordTransaction(
            id,
            accountId: from.id,
            amount: Money(0 - amount.minor, amount.currency),
            occurredAt: _moment ?? _openedAt,
            intent: EntryIntent.everyday,
            assignment: assignment,
            replacesReviewItemId: widget.instead?.id,
          ),
          onMayBeSaved: (value) => mayBeSaved = value,
        ),
      ),
    );

    // Else the same transfer could be entered again.
    if (mounted && (isSaved == true || mayBeSaved)) {
      navigator.pop(_isEntered(isSaved == true));
    }
  }

  /// Asks which of the pots on the account [from] the [amount] is taken from. With
  /// [to] it is a transfer: both sides are recorded, because the purchase was
  /// paid with the other account.
  Future<void> _handleSpend(
    Account from,
    Account? to,
    Money amount,
    DateTime moment,
    List<SavingsView> savings,
  ) async {
    final EntryScreen(:data, :currency, :timeZone, :spend) = widget;
    final texts = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final at = _moment ?? _openedAt;
    // The same one when it is sent again.
    final after = to == null
        ? null
        : RecordTransaction(
            data.newCommandId(),
            accountId: to.id,
            amount: amount,
            occurredAt: at,
            intent: EntryIntent.everyday,
            assignment: const OwnTransfer(),
            otherAccountId: from.id,
          );
    final isPurchaseNext =
        to?.type == AccountType.everyday && spend?.isRecorded != true;
    var mayBeSaved = false;
    final saved = await navigator.push(
      MaterialPageRoute<SavedSpending>(
        builder: (_) => SpendScreen(
          data: data,
          timeZone: timeZone,
          spending: (
            id: null,
            name: to == null ? texts.entryExpense : texts.transferTo(to.name),
            amount: amount,
            accountId: from.id,
            accountName: from.name,
            day: dayOf(moment),
          ),
          savings: savings,
          target: _potsOn(
            from,
            savings,
          ).where((view) => view.target == spend?.target).firstOrNull?.target,
          command: (id, assignment) => RecordTransaction(
            id,
            accountId: from.id,
            amount: Money(0 - amount.minor, amount.currency),
            occurredAt: at,
            intent: EntryIntent.everyday,
            assignment: assignment,
            replacesReviewItemId: widget.instead?.id,
          ),
          after: after,
          note: isPurchaseNext ? texts.spendTransferNote(to!.name) : null,
          done: texts.spendSaved,
          onMayBeSaved: (value) => mayBeSaved = value,
        ),
      ),
    );

    if (mounted && saved != null && isPurchaseNext) {
      var mayBeRecorded = false;
      final isDone = await navigator.push(
        MaterialPageRoute<bool>(
          builder: (_) => EntryScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            account: to!,
            purchase: (
              amount: amount,
              moment: _moment,
              fullOn: saved.fullOn,
              onMayBeSaved: (value) => mayBeRecorded = value,
            ),
          ),
        ),
      );
      if (!mounted) return;

      if (isDone == null) {
        return mayBeRecorded
            ? navigator.pop(true)
            : closeWith(context, texts.purchaseNotSaved, true);
      }
    }

    if (mounted && saved != null) {
      await offerClosing(navigator, data, saved.assignment, timeZone: timeZone);
    }

    // Else the same purchase could be entered again.
    if (mounted && (saved != null || mayBeSaved)) {
      navigator.pop(widget.instead == null || saved != null);
    }
  }

  Future<void> _handleRecord(
    _Record record,
    Account account,
    Money amount,
    DateTime moment,
  ) async {
    final EntryScreen(:data, :currency, :timeZone) = widget;
    final navigator = Navigator.of(context);
    final entry = (
      amount: amount,
      day: dayOf(moment),
      account: account,
      isGiven: _kind == _EntryKind.expense,
    );
    var mayBeSaved = false;
    final isSaved = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => record == _Record.debt
            ? DebtFormScreen(
                data: data,
                currency: currency,
                timeZone: timeZone,
                entry: entry,
                onMayBeSaved: (value) => mayBeSaved = value,
              )
            : RecordFormScreen(
                data: data,
                currency: amount.currency,
                timeZone: timeZone,
                isSettlement: record == _Record.settlement,
                entry: entry,
                onMayBeSaved: (value) => mayBeSaved = value,
              ),
      ),
    );

    // Else the same one could be entered again.
    if (mounted && (isSaved == true || mayBeSaved)) navigator.pop();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.pairs,
      builder: (context, pairs) => _buildEntry(
        context,
        settings.data,
        ledgers: {
          for (final pair in pairs.data ?? const <Pair>[])
            if (pair.status == PairStatus.active) pair.currency,
        },
      ),
    ),
  );

  Widget _buildEntry(
    BuildContext context,
    Settings? settings, {
    // The currencies of those that something can be recorded in.
    required Set<Currency> ledgers,
  }) {
    final texts = AppLocalizations.of(context);
    final EntryScreen(:data, :timeZone, :spend, :purchase) = widget;
    final hasDebts = settings?.hasDebts ?? false;
    final hasShared = settings?.hasSharedExpenses ?? false;
    final title = purchase == null ? texts.entryTitle : texts.potPurchase;

    return EntryBuilder(
      data: data,
      timeZone: timeZone,
      title: title,
      chosen: _account,
      builder: (context, shown, account, {required isGone}) {
        final currency = settings?.currencyOf(account) ?? widget.currency;
        final showsCode = settings?.showsCode(currency, null) ?? false;
        final goneText = accountGoneText(texts, settings, currency);
        // Somebody to share with.
        final hasPairs = ledgers.contains(currency);
        final now = shown.now;
        final moment = _moment ?? now;
        final isFuture = moment.isAfter(now);
        final isClosed = isInClosedPeriod(shown.feed, dayOf(moment));

        final amount = AmountField.parse(_amount.text, currency);
        final hasAmount = amount != null && amount.minor > 0;
        final isTransfer = _kind == _EntryKind.transfer;
        final before = isTransfer ? widget.transfer?.before : null;
        final isLate = before != null && dayOf(moment).compareTo(before) >= 0;
        final beforeText = before == null
            ? null
            : texts.payoutTransferHint(
                dayText(context, before, today: dayOf(now)),
              );
        final isOffline = shown.offlineSince != null;
        // Between two currencies it is an exchange.
        final chosenTo = _to?.isPrimary == account.isPrimary ? _to : null;
        final to = isTransfer
            ? chosenTo ?? firstTo(shown.accounts, account)
            : null;
        final isToGone =
            to != null && shown.accounts.every((other) => other.id != to.id);
        final savings = shown.feed?.savings ?? const <SavingsView>[];
        final ownPots = _potsOn(account, savings);
        final isPurchase =
            _kind == _EntryKind.expense && _isFromPot && ownPots.isNotEmpty;
        final isLarge = _kind == _EntryKind.expense && _isLarge;
        // What replaces a notification is one transaction, without a record.
        final canBeRecord =
            !isTransfer && purchase == null && widget.instead == null;
        final records = [
          if (canBeRecord && hasDebts && account.isPrimary) _Record.debt,
          if (canBeRecord && hasShared && hasPairs) ...[
            if (_kind == _EntryKind.expense) _Record.expense,
            _Record.settlement,
          ],
        ];
        final record = records.contains(_record) ? _record : null;
        // Another device has turned the module off since (UC-24): it is not
        // everyday by itself.
        final isDebtOff = _record == _Record.debt && !hasDebts && !isTransfer;
        final isShared =
            _record == _Record.settlement ||
            _record == _Record.expense && _kind == _EntryKind.expense;
        final isSharedOff = isShared && !hasShared && !isTransfer;
        // The same when the last link was broken.
        final isLinkGone = isShared && hasShared && !hasPairs && !isTransfer;
        final isRecordOff = isDebtOff || isSharedOff || isLinkGone;
        final missing = isRecordOff
            ? texts.assignMissing
            : isTransfer && isOffline
            ? texts.entryTransferOnline
            : (isLarge || record != null) && isOffline
            ? texts.connectionNeeded
            : isPurchase && isOffline
            ? texts.savingsOffline
            : isTransfer && to == null
            ? texts.entryOneAccount
            : !hasAmount
            ? texts.thresholdMissing
            : isGone || isToGone
            ? texts.entryAccountMissing
            : to?.id == account.id
            ? texts.entrySameAccount
            : isFuture
            ? texts.entryFutureMissing
            : isLate
            ? texts.entryEarlierMissing
            : null;
        final handleSplit = missing == null && _potsOn(to, savings).isNotEmpty
            ? () => _handleSplit(account, to!, amount!, moment, savings)
            : null;
        final handleSpend =
            missing == null &&
                handleSplit == null &&
                (isPurchase || isTransfer && ownPots.isNotEmpty)
            ? () => _handleSpend(account, to, amount!, moment, savings)
            : null;
        final handleContinue = record != null
            ? missing != null
                  ? null
                  : () => _handleRecord(record, account, amount!, moment)
            : handleSplit ?? handleSpend;

        return CommandForm(
          data: data,
          send: isTransfer || isLarge ? null : data.record,
          command: missing != null
              ? null
              : (id) => RecordTransaction(
                  id,
                  accountId: account.id,
                  amount: _kind == _EntryKind.income
                      ? amount!
                      : Money(0 - amount!.minor, currency),
                  occurredAt:
                      _moment ??
                      (isTransfer || isLarge ? _openedAt : data.now()),
                  intent: isTransfer
                      ? EntryIntent.everyday
                      : isLarge
                      ? EntryIntent.review
                      : _intent,
                  assignment: isTransfer
                      ? const OwnTransfer()
                      : isLarge
                      ? const LargeOther()
                      : null,
                  otherAccountId: to?.id,
                  replacesReviewItemId: widget.instead?.id,
                ),
          missing: missing,
          header: (_) => BackHeader(
            title: title,
            subtitle: texts.entryTransaction,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          mainAction: handleContinue == null
              ? null
              : (label: texts.continueAction, onPressed: handleContinue),
          label: isPurchase || record != null
              ? handleContinue == null
                    ? texts.continueAction
                    : null
              : handleSpend != null
              ? texts.entryNotFromPot
              : handleSplit != null
              ? texts.splitPlain
              : isClosed
              ? texts.entrySaveClosed
              : isTransfer
              ? texts.entryTransferSave
              : texts.save,
          runningLabel: texts.saving,
          unconfirmedText: isTransfer || isLarge
              ? texts.splitUnconfirmed
              : null,
          unconfirmedLeave: isTransfer
              ? (_) => LeaveFormScreen(
                  warning: texts.transferLeaveWarning,
                  text: texts.transferLeaveWarningText,
                )
              : isLarge
              ? (_) => LeaveFormScreen(
                  warning: texts.spendLeaveWarning,
                  text: texts.transferLeaveWarningText,
                )
              : null,
          leave: purchase == null
              ? null
              : (context) => LeaveFormScreen(
                  warning: texts.purchaseLeave,
                  text: texts.purchaseLeaveText(
                    widget.account.name,
                    moneyText(context, purchase.amount),
                  ),
                ),
          onSubmit: () => purchase?.onMayBeSaved(true),
          onFailed: ({required isUnconfirmed}) =>
              purchase?.onMayBeSaved(isUnconfirmed),
          onDone: isTransfer
              ? () => closeWith(context, texts.splitSaved, _isEntered(true))
              : purchase != null
              ? () => closeWith(context, texts.spendSaved, true)
              : widget.instead != null
              ? () => Navigator.of(context).pop(true)
              : null,
          staysAboveKeyboard: true,
          secondary: ({required mayBeApplied}) {
            final button = TextButton(
              onPressed: mayBeApplied
                  ? null
                  : purchase == null
                  ? () => _handleBalance(account)
                  : () => Navigator.of(context).pop(false),
              child: Text(
                purchase == null
                    ? texts.entryBalanceInstead
                    : texts.purchaseSkip,
                textAlign: TextAlign.center,
              ),
            );

            return purchase == null
                ? button
                : Column(
                    children: [button, ButtonNote(texts.purchaseSkipNote)],
                  );
          },
          builder: (_, submit) => [
            if (widget.insteadText case final text?)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.inline,
                  children: [
                    Text(text),
                    Text(
                      texts.unrecognizedHere,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            if (purchase == null)
              _Kinds(
                kind: _kind,
                onChanged: (kind) => setState(() => _kind = kind),
              )
            else
              WarningBlock(
                tone: Tone.ok,
                title: texts.splitSaved,
                text: [
                  texts.purchaseNextText(account.name),
                  if (purchase.fullOn case final day?)
                    texts.cushionFullAgain(
                      dayText(context, day, today: dayOf(now)),
                    ),
                ].join(' '),
              ),
            if (spend?.to != null && isTransfer)
              WarningBlock(
                tone: Tone.warn,
                title: texts.spendMoveFirst,
                text: texts.spendMoveFirstText,
              ),
            SunBlock(
              child: AmountField(
                label: showsCode
                    ? currencyLabel(texts.entryAmount, currency)
                    : texts.entryAmount,
                controller: _amount,
                currency: currency,
                isLarge: true,
                autofocus:
                    widget.transfer == null &&
                    spend?.amount == null &&
                    purchase == null,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: handleContinue ?? submit,
              ),
            ),
            CardGroup(
              children: [
                AppCard(
                  child: CardFields(
                    children: [
                      AccountField(
                        label: isTransfer ? texts.entryFrom : null,
                        accounts: shown.accounts,
                        value: account,
                        error: isGone ? goneText : null,
                        onChanged: (account) => setState(() {
                          // The debts and the ledgers of one currency are not
                          // those of the other one.
                          if (account.isPrimary != _account.isPrimary) {
                            _record = null;
                          }
                          _account = account;
                        }),
                      ),
                      if (to != null)
                        AccountField(
                          label: texts.entryTo,
                          accounts: [
                            for (final other in shown.accounts)
                              if (other.isPrimary == account.isPrimary) other,
                          ],
                          value: to,
                          error: isToGone
                              ? goneText
                              : to.id == account.id
                              ? texts.entrySameAccount
                              : null,
                          onChanged: (account) => setState(() => _to = account),
                        ),
                      MomentField(
                        moment: moment,
                        now: now,
                        timeZone: timeZone,
                        isFuture: isFuture,
                        hint: beforeText,
                        error: isLate ? beforeText : null,
                        onChanged: (moment) => setState(() => _moment = moment),
                      ),
                      if (!isTransfer)
                        ChipField(
                          label: texts.entryKind,
                          chips: [
                            for (final (intent, label) in [
                              (EntryIntent.everyday, texts.entryEveryday),
                              (EntryIntent.review, texts.entryReview),
                            ])
                              Chip(
                                label: label,
                                isSelected:
                                    !isPurchase &&
                                    !isLarge &&
                                    record == null &&
                                    !isRecordOff &&
                                    intent == _intent,
                                onTap: () => setState(() {
                                  _intent = intent;
                                  _isFromPot = false;
                                  _isLarge = false;
                                  _record = null;
                                }),
                              ),
                            if (purchase != null)
                              Chip(
                                label: texts.entryLarge,
                                isSelected: isLarge,
                                onTap: () => setState(() => _isLarge = true),
                              ),
                            if (_kind == _EntryKind.expense &&
                                ownPots.isNotEmpty)
                              Chip(
                                label: texts.entryFromPot,
                                isSelected: isPurchase,
                                onTap: () => setState(() {
                                  _isFromPot = true;
                                  _record = null;
                                }),
                              ),
                            for (final one in records)
                              Chip(
                                label: switch (one) {
                                  _Record.debt => texts.debtOfTransaction,
                                  _Record.expense => texts.ledgerExpense,
                                  _Record.settlement => texts.ledgerSettlement,
                                },
                                isSelected: one == record,
                                onTap: () => setState(() {
                                  _record = one;
                                  _isFromPot = false;
                                }),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (isDebtOff)
                  ModuleOffBlock(
                    data: data,
                    title: texts.moduleOff(texts.debts),
                  ),
                if (isSharedOff)
                  ModuleOffBlock(
                    data: data,
                    title: texts.moduleOff(texts.sharedExpenses),
                  ),
                if (isLinkGone)
                  WarningBlock(
                    tone: Tone.warn,
                    title: texts.pairBroken,
                    text: texts.ledgerBrokenText,
                  ),
                if (isPurchase && spend == null)
                  WarningBlock(
                    tone: Tone.info,
                    title: texts.entryPaidElsewhere,
                    text: texts.entryPaidElsewhereText(account.name),
                  ),
                if (isClosed) const ClosedPeriodNote(),
              ],
            ),
            if (isTransfer && !isOffline && spend?.to == null)
              WarningBlock(
                tone: Tone.info,
                title: texts.entryTransferNote,
                text:
                    shown.accounts.any(
                      (other) => other.isPrimary != account.isPrimary,
                    )
                    ? texts.entryBetweenCurrencies
                    : null,
              )
            else if (!isTransfer && isOffline)
              OfflineNote(text: texts.entryTransferOnline),
          ],
        );
      },
    );
  }
}

class _Kinds extends StatelessWidget {
  const _Kinds({required this.kind, required this.onChanged});

  final _EntryKind kind;
  final ValueChanged<_EntryKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.all(AppRadius.card),
      ),
      child: Row(
        children: [
          for (final (value, label) in [
            (_EntryKind.expense, texts.entryExpense),
            (_EntryKind.income, texts.entryIncome),
            (_EntryKind.transfer, texts.entryTransfer),
          ])
            Expanded(
              child: Control(
                onTap: () => onChanged(value),
                isSelected: value == kind,
                radius: AppRadius.chip,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.inline,
                  vertical: AppSpace.inline,
                ),
                style: value == kind
                    ? controlStyle(
                        colorScheme,
                        content: colorScheme.onPrimary,
                        fill: colorScheme.primary,
                        isChosen: true,
                      )
                    : controlStyle(colorScheme, content: colorScheme.primary),
                textStyle: textTheme.labelLarge,
                // Three long words and large fonts keep one line.
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
              ),
            ),
        ],
      ),
    );
  }
}

/// There is no connection: what happens to the entry.
class OfflineNote extends StatelessWidget {
  const OfflineNote({this.text, super.key});

  final String? text;

  @override
  Widget build(BuildContext context) => WarningBlock(
    tone: Tone.info,
    title: AppLocalizations.of(context).entryOffline,
    text: text,
  );
}

List<SavingsView> _potsOn(Account? account, List<SavingsView> savings) => [
  for (final view in savings)
    if (view.accountId == account?.id) view,
];

/// Where a transfer from [from] goes without a choice: to the savings, from them
/// to an everyday account. Null when there is no other account in its currency.
Account? firstTo(List<Account> accounts, Account from) {
  final others = accounts.where(
    (account) => account.id != from.id && account.isPrimary == from.isPrimary,
  );

  return others.where((account) => account.type != from.type).firstOrNull ??
      others.firstOrNull;
}

/// Opens the entry of a transfer to the account [toId], with [amount] of it for
/// [target], on a day [before] the given one.
Future<void> openTransfer(
  BuildContext context, {
  required UserData data,
  required Currency currency,
  required String timeZone,
  required String toId,
  required SavingsTarget target,
  required Money amount,
  LocalDate? before,
}) async {
  final last = await data.entryAccount();
  final accounts = await data.accounts.first;
  final to = accounts.where((account) => account.id == toId).firstOrNull;
  if (last == null || to == null || !context.mounted) return;
  // A second quick tap: the screen is open already.
  if (ModalRoute.isCurrentOf(context) == false) return;

  final from = last.isPrimary && last.type == AccountType.everyday
      ? last
      : accounts
                .where(
                  (account) =>
                      account.isPrimary && account.type == AccountType.everyday,
                )
                .firstOrNull ??
            (last.isPrimary ? last : to);

  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EntryScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        account: from,
        transfer: (to: to, amount: amount, target: target, before: before),
      ),
    ),
  );
}
