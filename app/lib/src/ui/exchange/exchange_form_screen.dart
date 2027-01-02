import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/exchange.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../empty_state.dart';
import '../entry/closed_period.dart';
import '../entry/entry_builder.dart';
import '../feed/feed_notes.dart';
import '../history/balance_effect.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../plan/date_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'exchange_builder.dart';
import 'exchange_text.dart';

/// Money of one currency for money of the other one: a new exchange, or the
/// correction of one, for which both amounts are needed again (UC-21).
class ExchangeFormScreen extends StatefulWidget {
  const ExchangeFormScreen({
    required this.data,
    required this.timeZone,
    this.exchangeId,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// Null: a new one.
  final String? exchangeId;

  @override
  State<ExchangeFormScreen> createState() => _ExchangeFormScreenState();
}

class _ExchangeFormScreenState extends State<ExchangeFormScreen> {
  /// Null until the form is shown: the module can be off (UC-24).
  ({TextEditingController from, TextEditingController to})? _amounts;

  /// Null until another one is chosen.
  Account? _from;
  Account? _to;

  /// Null: that of the exchange, or today.
  LocalDate? _day;

  /// As it was when the command was sent: the new one can come before the
  /// answer.
  ExchangeRecord? _sent;

  @override
  void dispose() {
    _amounts?.from.dispose();
    _amounts?.to.dispose();
    super.dispose();
  }

  TextEditingController _controller(Money? amount) => TextEditingController(
    text: amount == null ? '' : moneyInputText(context, amount),
  );

  @override
  Widget build(BuildContext context) => ExchangesDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (_, exchanges) => StreamBuilder(
      stream: widget.data.transactions,
      builder: (context, transactions) {
        final texts = AppLocalizations.of(context);
        final id = widget.exchangeId;
        final title = id == null ? texts.exchange : texts.exchangeEdit;
        final all = transactions.data;

        if (exchanges == null || all == null) {
          return ScreenLayout(
            header: BackHeader(title: title),
            children: [AppCard(child: Text(texts.devicesLoading))],
          );
        }

        final record = id == null ? null : _sent ?? exchanges.record(id);
        final from = _from ?? exchanges.account(record?.fromAccountId);
        final to = _to ?? exchanges.account(record?.toAccountId);
        final first = from ?? exchanges.first(isPrimary: true);
        final second =
            to ??
            (first == null
                ? null
                : exchanges.first(isPrimary: !first.isPrimary));

        if (id != null && record == null) {
          return ScreenLayout(
            header: BackHeader(title: title),
            children: [
              WarningBlock(
                tone: Tone.warn,
                title: texts.exchangeGone,
                text: texts.exchangeGoneText,
              ),
            ],
          );
        }

        if (first != null && second != null) {
          return _buildForm(context, exchanges, all, record, first, second);
        }

        return exchanges.isOn
            ? _buildNoAccount(context, exchanges, hasPrimary: first != null)
            : ScreenLayout(
                header: BackHeader(title: title),
                children: [SecondCurrencyOff(data: widget.data)],
              );
      },
    ),
  );

  Widget _buildNoAccount(
    BuildContext context,
    ExchangesData exchanges, {
    required bool hasPrimary,
  }) {
    final texts = AppLocalizations.of(context);
    void handleAdd() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AccountFormScreen(
          data: widget.data,
          currency: exchanges.settings.primaryCurrency!,
          isSecond: hasPrimary,
        ),
      ),
    );

    return ScreenLayout(
      header: BackHeader(title: texts.exchange),
      children: [
        EmptyState(
          title: texts.exchangeNoAccount,
          text: hasPrimary
              ? texts.exchangeNoSecondAccount
              : texts.exchangeNoMainAccount,
          action: (label: texts.addAccount, onPressed: handleAdd),
        ),
      ],
    );
  }

  Widget _buildForm(
    BuildContext context,
    ExchangesData exchanges,
    List<AccountTransaction> all,
    ExchangeRecord? record,
    Account from,
    Account to,
  ) {
    final texts = AppLocalizations.of(context);
    final ExchangeFormScreen(:data, :timeZone) = widget;
    final ExchangesData(:shown, :settings) = exchanges;
    final today = dayOf(shown.now);
    final isOffline = shown.offlineSince != null;

    final was = record == null ? null : exchanges.amountsOf(record);
    final amounts = _amounts ??= (
      from: _controller(was?.from),
      to: _controller(was?.to),
    );
    final fromCurrency = settings.currencyOf(from)!;
    final toCurrency = settings.currencyOf(to)!;
    final gave = AmountField.parse(amounts.from.text, fromCurrency);
    final got = AmountField.parse(amounts.to.text, toCurrency);
    final hasGiven = gave != null && gave.minor > 0;
    final hasReceived = got != null && got.minor > 0;
    final day = _day ?? record?.date ?? today;
    final isFuture = day.compareTo(today) > 0;

    final (fromSide, toSide) = (
      all.where((one) => one.id == record?.fromId).firstOrNull,
      all.where((one) => one.id == record?.toId).firstOrNull,
    );
    final isWaiting = record != null && (fromSide == null || toSide == null);
    final isHold = (fromSide?.isHold ?? false) || (toSide?.isHold ?? false);

    // The account of the exchange can stay, also in the archive.
    bool isGone(Account account, String? own) =>
        account.id != own &&
        shown.accounts.every((other) => other.id != account.id);
    final isFromGone = isGone(from, record?.fromAccountId);
    final isToGone = isGone(to, record?.toAccountId);

    final isOtherDay = record != null && day != record.date;
    final isUnchanged =
        record != null &&
        !isOtherDay &&
        gave == was!.from &&
        got == was.to &&
        from.id == record.fromAccountId &&
        to.id == record.toAccountId;
    final isOn = exchanges.isOn;
    final missing = isOffline
        ? texts.connectionNeeded
        : isWaiting || isHold
        ? texts.transferLocked
        : hasGiven != hasReceived
        ? texts.thresholdMissing
        : !hasGiven
        ? texts.exchangeBothAmounts
        : isFromGone || isToGone
        ? texts.entryAccountMissing
        : isFuture
        ? texts.debtFutureMissing
        : isUnchanged
        ? texts.planUnchanged
        : null;

    Widget card({
      required String title,
      required TextEditingController controller,
      required Currency currency,
      required bool isMissing,
      required String? refused,
      required String label,
      required Account account,
      required bool isGone,
      required bool Function(Account account) canBe,
      required ValueChanged<Account> onAccount,
    }) => AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenFields,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          CardFields(
            children: [
              AmountField(
                label: currencyLabel(texts.entryAmount, currency),
                controller: controller,
                currency: currency,
                error: isMissing ? texts.exchangeBothAmounts : refused,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
              ),
              AccountField(
                label: label,
                accounts: [
                  for (final account in shown.accounts)
                    if (canBe(account)) account,
                ],
                value: account,
                error: isGone ? texts.entryAccountGone : null,
                onChanged: onAccount,
              ),
            ],
          ),
        ],
      ),
    );

    TransactionPlace placeOn(
      AccountTransaction side,
      Account account,
      Money amount,
    ) {
      final at = momentOf(side, timeZone);

      return (
        accountId: account.id,
        amount: amount,
        at: isOtherDay
            ? atClock(day, timeZone, hour: at.hour, minute: at.minute)
            : at,
        isHold: side.isHold,
      );
    }

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => record == null
                ? RecordExchange(
                    id,
                    from: ExchangeSide(accountId: from.id, amount: gave),
                    to: ExchangeSide(accountId: to.id, amount: got),
                    date: day,
                  )
                : EditTransaction(
                    id,
                    transactionId: fromSide!.id,
                    otherSideId: toSide!.id,
                    amount: Money(0 - gave!.minor, fromCurrency),
                    otherAmount: got,
                    date: isOtherDay ? day : null,
                    accountId: from.id == record.fromAccountId ? null : from.id,
                    otherAccountId: to.id == record.toAccountId ? null : to.id,
                  ),
      missing: isOn ? missing : texts.moduleOff(texts.secondCurrency),
      moduleOff: isOn ? null : [SecondCurrencyOff(data: data)],
      header: (_) => BackHeader(
        title: record == null ? texts.exchange : texts.exchangeEdit,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: record == null ? texts.exchangeSave : texts.exchangeSaveBoth,
      runningLabel: texts.saving,
      fieldErrors: {
        'from.amount': texts.amountRefused,
        'to.amount': texts.amountRefused,
        'amount': texts.amountRefused,
        'otherAmount': texts.amountRefused,
      },
      finalRefusal: (error) => exchangeRefusal(texts, error),
      unconfirmedText: record == null
          ? texts.splitUnconfirmed
          : texts.transactionUnconfirmed,
      unconfirmedLeave: record != null
          ? null
          : (_) => LeaveFormScreen(
              warning: texts.exchangeLeaveWarning,
              text: texts.transferLeaveWarningText,
            ),
      // They stay whatever becomes of them before the answer.
      onSubmit: () {
        _sent = record;
        _from = from;
        _to = to;
      },
      onFailed: ({required isUnconfirmed}) {
        if (!isUnconfirmed) setState(() => _sent = null);
      },
      onDone: () => closeWith(context, texts.exchangeSaved, true),
      builder: (errorOf, _) => [
        if (isOffline) OfflineMark(shown: shown),
        if (isWaiting)
          ExchangeSideHidden(data: data)
        else if (isHold)
          WarningBlock(
            tone: Tone.info,
            title: texts.transferLocked,
            text: texts.correctLockedHoldSide,
          ),
        card(
          title: texts.exchangeGave,
          controller: amounts.from,
          currency: fromCurrency,
          isMissing: hasReceived && !hasGiven,
          refused: errorOf('from.amount') ?? errorOf('amount'),
          label: texts.debtFromAccount,
          account: from,
          isGone: isFromGone,
          canBe: (account) =>
              record == null || account.isPrimary == from.isPrimary,
          onAccount: (account) => setState(() {
            _from = account;
            // The exchange goes the other way now: what was typed stays with
            // its currency.
            if (account.isPrimary == to.isPrimary) {
              _to = from;
              _amounts = (from: amounts.to, to: amounts.from);
            }
          }),
        ),
        card(
          title: texts.exchangeReceived,
          controller: amounts.to,
          currency: toCurrency,
          isMissing: hasGiven && !hasReceived,
          refused: errorOf('to.amount') ?? errorOf('otherAmount'),
          label: texts.debtToAccount,
          account: to,
          isGone: isToGone,
          canBe: (account) => account.isPrimary != from.isPrimary,
          onAccount: (account) => setState(() => _to = account),
        ),
        AppCard(
          child: CardFields(
            children: [
              if (hasGiven && hasReceived)
                RateLine(amounts: (from: gave, to: got), was: was),
              if (record != null) Text(texts.exchangeCheck),
              DateField(
                label: texts.entryWhen,
                value: day,
                today: today,
                error: isFuture ? texts.debtFuture : null,
                onChanged: (day) => setState(() => _day = day),
              ),
            ],
          ),
        ),
        if (fromSide != null && toSide != null && missing == null)
          BalanceEffect(
            shown: shown,
            timeZone: timeZone,
            was: [
              placeOf(fromSide, fromCurrency, timeZone),
              placeOf(toSide, toCurrency, timeZone),
            ],
            becomes: [
              placeOn(fromSide, from, Money(0 - gave!.minor, fromCurrency)),
              placeOn(toSide, to, got!),
            ],
          ),
        if (hasGiven && hasReceived)
          ExchangeNote(amounts: (from: gave, to: got), isInto: from.isPrimary),
        if (isInClosedPeriod(shown.feed, day) ||
            record != null && isInClosedPeriod(shown.feed, record.date))
          const ClosedPeriodNote(),
      ],
    );
  }
}
