import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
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
import 'delete_transaction_screen.dart';
import 'transaction_gone.dart';
import 'transaction_text.dart';

/// Corrects a transaction. Only what was changed here is sent, so a change of
/// another field on another device stays.
class EditTransactionScreen extends StatefulWidget {
  const EditTransactionScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transaction,
    this.canDelete = false,
    super.key,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// One that can be corrected, as it was when the screen was opened.
  final AccountTransaction transaction;

  /// Where it was opened from has no "Delete".
  final bool canDelete;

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

  /// Null until another one is chosen.
  Account? _account;

  /// On the clocks of the user.
  late var _moment = _wasAt;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _handleDelete(AccountTransaction current) async {
    final EditTransactionScreen(:data, :currency, :timeZone) = widget;
    final isDeleted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => DeleteTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: current,
        ),
      ),
    );

    if (isDeleted == true && mounted) {
      closeWith(context, AppLocalizations.of(context).transactionDeleted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final EditTransactionScreen(:data, :transaction) = widget;

    return StreamBuilder(
      stream: data.transactions,
      builder: (context, all) {
        final list = all.data;
        final current = list
            ?.where((other) => other.id == transaction.id)
            .firstOrNull;

        return list != null && current == null
            ? TransactionGone(title: texts.transactionEdit)
            : _buildForm(context, current ?? transaction);
      },
    );
  }

  /// Another device can have changed [current] since the screen was opened.
  Widget _buildForm(BuildContext context, AccountTransaction current) {
    final texts = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final EditTransactionScreen(:data, :currency, :timeZone, :transaction) =
        widget;

    return EntryBuilder(
      data: data,
      timeZone: timeZone,
      title: texts.transactionEdit,
      chosen: _account,
      ownId: current.accountId,
      builder: (context, shown, account, {required isGone}) {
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
        // Also when the transaction is there already: after a lost answer the
        // same command goes again.
        final isOtherAccount =
            _account != null &&
            (account.id != current.accountId ||
                account.id != transaction.accountId);
        final now = placeOf(current, currency);
        final nowAt = inTimeZone(now.at, timeZone);
        final isChanged = amount != _was || hasMoved || isOtherAccount;

        return CommandForm(
          data: data,
          command: !hasAmount || isGone || isFuture || !isChanged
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
              : isGone
              ? texts.entryAccountMissing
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
          secondary: !widget.canDelete
              ? null
              : ({required mayBeApplied}) => TextButton(
                  onPressed: mayBeApplied ? null : () => _handleDelete(current),
                  style: controlStyle(scheme, content: scheme.error),
                  child: Text(texts.deleteAction),
                ),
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
          builder: (_, _) => [
            SunBlock(
              child: AmountField(
                label: texts.entryAmount,
                controller: _amount,
                currency: currency,
                isLarge: true,
                hint: amount == _was
                    ? null
                    : texts.transactionWas(moneyText(context, _positive(_was))),
                // It only closes the keyboard, which covers what will change.
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Text(
              _was.isNegative
                  ? texts.transactionWrongExpense
                  : texts.transactionWrongIncome,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenCards,
                children: [
                  AccountField(
                    accounts: shown.accounts,
                    value: account,
                    error: isGone ? texts.entryAccountGone : null,
                    onChanged: (account) => setState(() => _account = account),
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
            if (isChanged && !isFuture && !isGone)
              BalanceEffect(
                shown: shown,
                timeZone: timeZone,
                was: [now],
                becomes: (
                  accountId: account.id,
                  amount: amount == _was ? now.amount : amount,
                  at: hasMoved
                      ? atClock(
                          isOtherDay ? day : dayOf(nowAt),
                          timeZone,
                          hour: isOtherTime ? time.hour : nowAt.hour,
                          minute: isOtherTime ? time.minute : nowAt.minute,
                        )
                      : now.at,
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
