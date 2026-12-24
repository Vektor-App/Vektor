import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../entry/closed_period.dart';
import '../entry/entry_builder.dart';
import '../entry/moment_field.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'balance_effect.dart';
import 'transaction_text.dart';

/// Corrects a transaction. Only what was changed here is sent, so a change of
/// another field on another device stays.
class EditTransactionScreen extends StatefulWidget {
  const EditTransactionScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transaction,
    super.key,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// One that can be corrected, as it was when the screen was opened.
  final AccountTransaction transaction;

  @override
  State<EditTransactionScreen> createState() => _EditTransactionScreenState();
}

class _EditTransactionScreenState extends State<EditTransactionScreen> {
  late final _was = Money(widget.transaction.minor, widget.currency);
  late final _wasAt = inTimeZone(
    widget.transaction.occurredAt!,
    widget.timeZone,
  );
  late final _amount = TextEditingController(
    text: moneyInputText(context, _positive(_was)),
  );
  late var _accountId = widget.transaction.accountId;

  /// On the clocks of the user.
  late var _moment = _wasAt;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final EditTransactionScreen(:data, :currency, :timeZone, :transaction) =
        widget;

    return EntryBuilder(
      data: data,
      timeZone: timeZone,
      title: texts.transactionEdit,
      chosen: _accountId,
      builder: (context, shown, account) {
        final typed = AmountField.parse(_amount.text, currency);
        final hasAmount = typed != null && typed.minor > 0;
        final amount = !hasAmount
            ? _was
            : _was.isNegative
            ? Money(0 - typed.minor, currency)
            : typed;
        final day = dayOf(_moment);
        final time = (hour: _moment.hour, minute: _moment.minute);
        final isOtherDay = day != dayOf(_wasAt);
        final isOtherTime = time != (hour: _wasAt.hour, minute: _wasAt.minute);
        final hasMoved = isOtherDay || isOtherTime;
        final isFuture = hasMoved && _moment.isAfter(shown.now);
        final isOtherAccount = account.id != transaction.accountId;
        final isChanged = amount != _was || hasMoved || isOtherAccount;

        return CommandForm(
          data: data,
          command: !hasAmount || isFuture || !isChanged
              ? null
              : (id) => EditTransaction(
                  id,
                  transactionId: transaction.id,
                  amount: amount == _was ? null : amount,
                  date: isOtherDay ? day : null,
                  time: isOtherTime ? time : null,
                  accountId: isOtherAccount ? account.id : null,
                ),
          missing: !hasAmount
              ? texts.thresholdMissing
              : isFuture
              ? texts.entryFutureMissing
              : !isChanged
              ? texts.planUnchanged
              : null,
          header: (_) => BackHeader(
            title: texts.transactionEdit,
            subtitle: transactionName(texts, transaction),
            onBack: () => Navigator.of(context).maybePop(),
          ),
          label: texts.save,
          runningLabel: texts.saving,
          staysAboveKeyboard: true,
          unconfirmedText: texts.transactionUnconfirmed,
          finalRefusal: (error) => error.code != DomainErrorCode.notFound
              ? null
              : Semantics(
                  liveRegion: true,
                  child: WarningBlock(
                    tone: Tone.bad,
                    title: texts.transactionNotSaved,
                    text: texts.transactionNotSavedText,
                  ),
                ),
          builder: (_, submit) => [
            SunBlock(
              child: AmountField(
                label: texts.entryAmount,
                controller: _amount,
                currency: currency,
                isLarge: true,
                hint: amount == _was
                    ? null
                    : texts.transactionWas(moneyText(context, _positive(_was))),
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: submit,
              ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenCards,
                children: [
                  AccountField(
                    accounts: shown.accounts,
                    value: account,
                    onChanged: (id) => setState(() => _accountId = id),
                  ),
                  MomentField(
                    moment: _moment,
                    now: shown.now,
                    timeZone: timeZone,
                    isFuture: isFuture,
                    onChanged: (moment) => setState(() => _moment = moment),
                  ),
                ],
              ),
            ),
            if (isChanged && !isFuture)
              BalanceEffect(
                shown: shown,
                timeZone: timeZone,
                was: (
                  accountId: transaction.accountId,
                  amount: _was,
                  at: transaction.occurredAt!,
                ),
                becomes: (
                  accountId: account.id,
                  amount: amount,
                  at: hasMoved ? _moment : transaction.occurredAt!,
                ),
              ),
            if (isInClosedPeriod(shown.feed, dayOf(_wasAt)) ||
                isInClosedPeriod(shown.feed, day))
              const ClosedPeriodNote(),
          ],
        );
      },
    );
  }
}

Money _positive(Money money) =>
    money.isNegative ? Money(0 - money.minor, money.currency) : money;
