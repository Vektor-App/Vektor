import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../assign/assign_parts.dart';
import '../assign/assign_subject.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../entry/closed_period.dart';
import '../entry/entry_builder.dart';
import '../feed/feed_notes.dart';
import '../history/transaction_text.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../review/review_card.dart' show signedText;
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../theme.dart';
import 'exchange_builder.dart';
import 'exchange_text.dart';

/// How far apart the two sides of one exchange can be, in days.
const _maxDaysApart = 3;

/// The other side of an exchange when one of them is known: a transaction that
/// is there already, or an account and an amount. Closes with true when it is
/// saved (UC-21).
class AssignExchangeScreen extends StatefulWidget {
  const AssignExchangeScreen({required this.subject, super.key});

  /// Its account is active.
  final AssignSubject subject;

  @override
  State<AssignExchangeScreen> createState() => _AssignExchangeScreenState();
}

class _AssignExchangeScreenState extends State<AssignExchangeScreen> {
  final _amount = TextEditingController();

  /// Null: the first one.
  Account? _account;

  /// The transaction that is the other side, or null in it when there is none
  /// yet. Null until the user chooses: the one that fits.
  ({String? id})? _other;

  /// The [_candidates] when the command was sent: the new purpose of the other
  /// side can come before the answer.
  List<AccountTransaction>? _sent;

  /// The other side that another device was first with: its new purpose can come
  /// later than the refusal.
  String? _taken;

  /// Whether [error] is about the asked transaction, which has its answer then,
  /// and not about the other side that was chosen.
  bool _isAsked(DomainError error) => switch (error.params['list']) {
    final List<Object?> ids => ids.contains(widget.subject.transaction.id),
    _ => false,
  };

  /// From the queue an answer of another device is as good as this one.
  Future<void> _send(Command command) async {
    try {
      await widget.subject.data.submit(command);
    } on DomainError catch (error) {
      if (error.code != DomainErrorCode.alreadyReviewed) rethrow;

      if (!_isAsked(error)) {
        _taken = _other?.id;
        rethrow;
      }

      if (widget.subject.itemId == null) rethrow;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// From the queue it is the first answer for both.
  bool _isFree(AccountTransaction other) =>
      !other.isTransfer &&
      switch (other.assignment) {
        null => true,
        Everyday() ||
        LargeOther() ||
        OtherIncome() => widget.subject.itemId == null,
        _ => false,
      };

  /// Those that can be the other side, the nearest day first.
  List<AccountTransaction> _candidates(
    List<AccountTransaction> all,
    Set<String> accountIds,
  ) {
    final AssignSubject(:transaction, :isExpense) = widget.subject;
    int apart(AccountTransaction other) =>
        transaction.occurredOn.daysUntil(other.occurredOn).abs();

    return [
      for (final other in all)
        if (other.id != _taken &&
            accountIds.contains(other.accountId) &&
            other.minor < 0 != isExpense &&
            _isFree(other) &&
            apart(other) <= _maxDaysApart)
          other,
    ]..sort((a, b) => apart(a).compareTo(apart(b)));
  }

  @override
  Widget build(BuildContext context) {
    final AssignSubject(:data, :timeZone) = widget.subject;

    return ExchangesDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (_, exchanges) => StreamBuilder(
        stream: data.transactions,
        builder: (context, transactions) {
          final texts = AppLocalizations.of(context);
          final all = transactions.data;

          if (exchanges == null || all == null) {
            return ScreenLayout(
              header: BackHeader(title: texts.exchange),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          return _buildForm(context, exchanges, all);
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    ExchangesData exchanges,
    List<AccountTransaction> all,
  ) {
    final texts = AppLocalizations.of(context);
    final subject = widget.subject;
    final AssignSubject(:data, :transaction, :isExpense) = subject;
    final ExchangesData(:shown, :settings) = exchanges;
    final isPrimary = subject.account!.isPrimary;
    final isInto = isPrimary == isExpense;
    final isOffline = shown.offlineSince != null;

    final accounts = [
      for (final account in shown.accounts)
        if (account.isPrimary != isPrimary) account,
    ];
    final currency = isPrimary
        ? settings.secondCurrency!
        : settings.primaryCurrency!;
    final candidates =
        _sent ?? _candidates(all, {for (final account in accounts) account.id});
    final side = switch (_other) {
      null => candidates.firstOrNull,
      (:final id) => candidates.where((one) => one.id == id).firstOrNull,
    };
    final isSideGone = side == null && _other?.id != null;
    // It has got another purpose since it was chosen, and was not deleted.
    final isSideTaken =
        isSideGone &&
        (_other!.id == _taken ||
            all.any(
              (one) =>
                  one.id == _other!.id &&
                  !_isFree(one) &&
                  accounts.any((account) => account.id == one.accountId),
            ));
    final account = side == null
        ? _account ?? exchanges.first(isPrimary: !isPrimary)
        : exchanges.account(side.accountId);
    final isGone =
        account != null && accounts.every((other) => other.id != account.id);

    final amount = side == null
        ? AmountField.parse(_amount.text, currency)
        : Money(side.minor.abs(), currency);
    final hasAmount = amount != null && amount.minor > 0;
    final own = subject.amount;
    final amounts = !hasAmount
        ? null
        : isExpense
        ? (from: own, to: amount)
        : (from: amount, to: own);
    // Of the side in the primary currency, when both are there.
    final day = side == null || isPrimary
        ? transaction.occurredOn
        : side.occurredOn;
    final isOn = exchanges.isOn;
    final missing = isOffline
        ? texts.connectionNeeded
        : account == null
        ? texts.exchangeNoAccount
        : isSideGone
        ? texts.exchangeSideMissing
        : !hasAmount
        ? texts.thresholdMissing
        : isGone
        ? texts.entryAccountMissing
        : null;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) {
              final known = ExchangeSide(
                accountId: transaction.accountId,
                amount: own,
                transactionId: transaction.id,
              );
              final other = ExchangeSide(
                accountId: account!.id,
                amount: amount,
                transactionId: side?.id,
              );

              return RecordExchange(
                id,
                from: isExpense ? known : other,
                to: isExpense ? other : known,
                date: day,
                expectStatus: subject.itemId == null
                    ? null
                    : ExpectedStatus.waiting,
              );
            },
      missing: isOn ? missing : texts.moduleOff(texts.secondCurrency),
      moduleOff: isOn
          ? null
          : [
              if (isPrimary) SubjectBlock(subject: subject),
              SecondCurrencyOff(data: data),
            ],
      header: (_) => BackHeader(
        title: texts.exchange,
        subtitle: isInto ? texts.exchangeIsInto : texts.exchangeIsFrom,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: texts.exchangeSave,
      runningLabel: texts.saving,
      fieldErrors: {
        isExpense ? 'to.amount' : 'from.amount': texts.amountRefused,
      },
      finalRefusal: (error) =>
          error.code == DomainErrorCode.alreadyReviewed && !_isAsked(error)
          ? ExchangeSideTaken(hasOthers: candidates.isNotEmpty)
          : exchangeRefusal(texts, error),
      unconfirmedText: texts.splitUnconfirmed,
      unconfirmedLeave: (_) => LeaveFormScreen(
        warning: texts.exchangeLeaveWarning,
        text: texts.transferLeaveWarningText,
      ),
      send: _send,
      onSubmit: () {
        _sent = candidates;
        // No other one is chosen by itself when this one is gone.
        _other = (id: side?.id);
      },
      onFailed: ({required isUnconfirmed}) {
        if (!isUnconfirmed) setState(() => _sent = null);
      },
      onDone: () => Navigator.of(context).pop(true),
      builder: (errorOf, submit) => [
        if (isOffline) OfflineMark(shown: shown),
        if (isSideTaken)
          SeenWhole(child: ExchangeSideTaken(hasOthers: candidates.isNotEmpty)),
        SubjectBlock(subject: subject, showsCode: true),
        if (candidates.isNotEmpty || isSideGone)
          AppCard(
            hasRows: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppCard.rowPadding,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      texts.transferOtherSide,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                for (final one in candidates)
                  ChoiceOption(
                    label: signedText(
                      context,
                      Money(one.minor, currency),
                      showsCode: true,
                    ),
                    note: [
                      accountName(texts, accounts, one.accountId),
                      transactionMomentText(
                        context,
                        one,
                        shown.now,
                        subject.timeZone,
                      ),
                      ?one.merchant,
                    ].join(', '),
                    isSelected: one.id == side?.id,
                    onTap: () => setState(() => _other = (id: one.id)),
                  ),
                ChoiceOption(
                  label: texts.exchangeNotRecorded,
                  note: null,
                  isSelected: side == null && !isSideGone,
                  onTap: () => setState(() => _other = (id: null)),
                ),
              ],
            ),
          ),
        if (side == null && !isSideGone && account != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenFields,
              children: [
                AccountField(
                  label: isExpense
                      ? texts.exchangeReceivedOn
                      : texts.exchangeGivenFrom,
                  accounts: accounts,
                  value: account,
                  error: isGone ? texts.entryAccountGone : null,
                  onChanged: (account) => setState(() => _account = account),
                ),
                AmountField(
                  label: currencyLabel(
                    isExpense
                        ? texts.exchangeAmountReceived
                        : texts.exchangeAmountGiven,
                    currency,
                  ),
                  controller: _amount,
                  currency: currency,
                  error: hasAmount
                      ? errorOf(isExpense ? 'to.amount' : 'from.amount')
                      : texts.exchangeBothAmounts,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: submit,
                ),
              ],
            ),
          ),
        if (amounts != null) ...[
          AppCard(child: RateLine(amounts: amounts)),
          ExchangeNote(amounts: amounts, isInto: isInto),
        ],
        if (isInClosedPeriod(shown.feed, day)) const ClosedPeriodNote(),
      ],
    );
  }
}
