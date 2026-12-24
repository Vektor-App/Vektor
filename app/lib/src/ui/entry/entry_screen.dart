import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../control.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'balance_screen.dart';
import 'closed_period.dart';
import 'entry_builder.dart';
import 'moment_field.dart';

/// A transaction that is entered by hand (UC-15). It is saved on the device
/// first, so it needs no connection.
class EntryScreen extends StatefulWidget {
  const EntryScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    this.accountId,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// By default that of the last transaction. Another one can be chosen.
  final String? accountId;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  final _amount = TextEditingController();
  var _isIncome = false;
  var _intent = EntryIntent.everyday;
  late var _accountId = widget.accountId;

  /// On the clocks of the user. Null: the moment of saving.
  DateTime? _moment;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _handleBalance(String accountId) async {
    final EntryScreen(:data, :currency, :timeZone) = widget;
    final navigator = Navigator.of(context);
    final isSaved = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => BalanceScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          accountId: accountId,
        ),
      ),
    );

    // It was entered instead of the transaction.
    if (mounted && isSaved == true) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final EntryScreen(:data, :currency, :timeZone) = widget;

    return EntryBuilder(
      data: data,
      timeZone: timeZone,
      title: texts.entryTitle,
      chosen: _accountId,
      builder: (context, shown, account, {required isGone}) {
        final now = shown.now;
        final moment = _moment ?? now;
        final isFuture = moment.isAfter(now);
        final isClosed = isInClosedPeriod(shown.feed, dayOf(moment));

        final amount = AmountField.parse(_amount.text, currency);
        final hasAmount = amount != null && amount.minor > 0;

        return CommandForm(
          data: data,
          send: data.record,
          command: !hasAmount || isGone || isFuture
              ? null
              : (id) => RecordTransaction(
                  id,
                  accountId: account.id,
                  amount: _isIncome
                      ? amount
                      : Money(0 - amount.minor, currency),
                  occurredAt: _moment ?? data.now(),
                  intent: _intent,
                ),
          missing: !hasAmount
              ? texts.thresholdMissing
              : isGone
              ? texts.entryAccountMissing
              : isFuture
              ? texts.entryFutureMissing
              : null,
          header: (_) => BackHeader(
            title: texts.entryTitle,
            subtitle: texts.entryTransaction,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          label: isClosed ? texts.entrySaveClosed : texts.save,
          runningLabel: texts.saving,
          staysAboveKeyboard: true,
          secondary: ({required mayBeApplied}) => TextButton(
            onPressed: mayBeApplied ? null : () => _handleBalance(account.id),
            child: Text(texts.entryBalanceInstead),
          ),
          builder: (_, submit) => [
            _Direction(
              isIncome: _isIncome,
              onChanged: (isIncome) => setState(() => _isIncome = isIncome),
            ),
            SunBlock(
              child: AmountField(
                label: texts.entryAmount,
                controller: _amount,
                currency: currency,
                isLarge: true,
                autofocus: true,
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
                    error: isGone ? texts.entryAccountGone : null,
                    onChanged: (id) => setState(() => _accountId = id),
                  ),
                  MomentField(
                    moment: moment,
                    now: now,
                    timeZone: timeZone,
                    isFuture: isFuture,
                    onChanged: (moment) => setState(() => _moment = moment),
                  ),
                  ChipField(
                    label: texts.entryKind,
                    chips: [
                      for (final (intent, label) in [
                        (EntryIntent.everyday, texts.entryEveryday),
                        (EntryIntent.review, texts.entryReview),
                      ])
                        Chip(
                          label: label,
                          isSelected: intent == _intent,
                          onTap: () => setState(() => _intent = intent),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (isClosed) const ClosedPeriodNote(),
            if (shown.offlineSince != null) const OfflineNote(),
          ],
        );
      },
    );
  }
}

/// The sign of the amount.
class _Direction extends StatelessWidget {
  const _Direction({required this.isIncome, required this.onChanged});

  final bool isIncome;
  final ValueChanged<bool> onChanged;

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
            (false, texts.entryExpense),
            (true, texts.entryIncome),
          ])
            Expanded(
              child: Control(
                onTap: () => onChanged(value),
                isSelected: value == isIncome,
                radius: AppRadius.chip,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.inline,
                  vertical: AppSpace.inline,
                ),
                style: value == isIncome
                    ? controlStyle(
                        colorScheme,
                        content: colorScheme.onPrimary,
                        fill: colorScheme.primary,
                        isChosen: true,
                      )
                    : controlStyle(colorScheme, content: colorScheme.primary),
                textStyle: textTheme.labelLarge,
                child: Text(label, textAlign: TextAlign.center),
              ),
            ),
        ],
      ),
    );
  }
}

/// There is no connection: what happens to the entry.
class OfflineNote extends StatelessWidget {
  const OfflineNote({super.key});

  @override
  Widget build(BuildContext context) => WarningBlock(
    tone: Tone.info,
    title: AppLocalizations.of(context).entryOffline,
  );
}
