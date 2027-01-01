import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../money_text.dart';
import '../review/review_section.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'entry_builder.dart';
import 'entry_screen.dart';

/// What is on an account now, entered by hand (UC-15). Closes with true when it
/// is saved.
class BalanceScreen extends StatefulWidget {
  const BalanceScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.account,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Another one can be chosen.
  final Account account;

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen> {
  final _amount = TextEditingController();
  late var _account = widget.account;
  var _kind = BalanceKind.available;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// Closes also the entry that this was opened from.
  void _handleReview() {
    final BalanceScreen(:data, :currency, :timeZone) = widget;

    Navigator.of(context)
      ..popUntil((route) => route.isFirst)
      ..push(
        MaterialPageRoute<void>(
          builder: (_) => ReviewSection(
            data: data,
            currency: currency,
            timeZone: timeZone,
            isScreen: true,
          ),
        ),
      );
  }

  /// As the app counts it. Null when the numbers cannot be calculated.
  Money? _counted(FeedView? feed, String accountId) {
    final balance = feed?.current.balances
        .where((balance) => balance.accountId == accountId)
        .firstOrNull;
    if (balance == null) return null;

    return switch (_kind) {
      BalanceKind.available => balance.available,
      // The holds are not in it.
      BalanceKind.posted => _difference(balance.available, balance.holds),
    };
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final BalanceScreen(:data, :timeZone) = widget;

    return StreamBuilder(
      stream: data.settings,
      builder: (_, settings) => EntryBuilder(
        data: data,
        timeZone: timeZone,
        title: texts.balanceTitle,
        chosen: _account,
        builder: (context, shown, account, {required isGone}) {
          final currency =
              settings.data?.currencyOf(account) ?? widget.currency;
          final showsCode = settings.data?.showsCode(currency, null) ?? false;
          final threshold = settings.data?.thresholdIn(currency);
          final counted = _counted(shown.feed, account.id);
          final amount = AmountField.parse(
            _amount.text,
            currency,
            allowsNegative: true,
          );
          final difference = amount == null || counted == null
              ? null
              : _difference(amount, counted);

          // Without a connection there is nothing to review yet.
          final canReview =
              shown.offlineSince == null &&
              difference != null &&
              _isLarge(difference, threshold);
          final Command Function(CommandId id)? command =
              amount == null || isGone
              ? null
              : (id) => RecordBalance(
                  id,
                  accountId: account.id,
                  amount: amount,
                  kind: _kind,
                  at: data.now(),
                );
          void close() => Navigator.of(context).pop(true);

          return CommandForm(
            data: data,
            send: data.record,
            command: command,
            missing: amount == null
                ? texts.accountBalanceMissing
                : isGone
                ? texts.entryAccountMissing
                : null,
            header: (_) => BackHeader(
              title: texts.balanceTitle,
              subtitle: account.name,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            label: canReview ? texts.balanceSaveReview : texts.save,
            runningLabel: texts.saving,
            staysAboveKeyboard: true,
            onDone: canReview ? _handleReview : close,
            onOtherDone: close,
            others: [
              if (canReview && command != null)
                (
                  label: texts.balanceSaveLater,
                  command: command,
                  isFilled: false,
                ),
            ],
            builder: (_, submit) => [
              SunBlock(
                child: AmountField(
                  label: showsCode
                      ? currencyLabel(texts.balanceNow, currency)
                      : texts.balanceNow,
                  controller: _amount,
                  currency: currency,
                  isLarge: true,
                  allowsNegative: true,
                  autofocus: true,
                  hint: counted == null
                      ? null
                      : texts.balanceCounted(moneyText(context, counted)),
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: submit,
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenFields,
                  children: [
                    AccountField(
                      accounts: shown.accounts,
                      value: account,
                      error: isGone
                          ? accountGoneText(texts, settings.data, currency)
                          : null,
                      onChanged: (account) =>
                          setState(() => _account = account),
                    ),
                    ChipField(
                      label: texts.balanceKind,
                      chips: [
                        for (final (kind, label) in [
                          (BalanceKind.available, texts.balanceKindAvailable),
                          (BalanceKind.posted, texts.balanceKindPosted),
                        ])
                          Chip(
                            label: label,
                            isSelected: kind == _kind,
                            onTap: () => setState(() => _kind = kind),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (difference != null && difference.minor != 0)
                _Difference(
                  amount: difference,
                  threshold: threshold,
                  isEveryday:
                      account.isPrimary && account.type == AccountType.everyday,
                ),
              if (shown.offlineSince != null) const OfflineNote(),
            ],
          );
        },
      ),
    );
  }
}

/// Null beyond the range of [Money].
Money? _difference(Money a, Money b) {
  try {
    return a - b;
  } on MoneyOutOfRange {
    return null;
  }
}

/// Without a [threshold] nothing is.
bool _isLarge(Money difference, Money? threshold) =>
    threshold != null && difference.minor.abs() >= threshold.minor;

/// What the server will do with a difference that is not 0.
class _Difference extends StatelessWidget {
  const _Difference({
    required this.amount,
    required this.threshold,
    required this.isEveryday,
  });

  final Money amount;

  /// Null: nothing is large.
  final Money? threshold;

  /// Whether it changes the everyday spending.
  final bool isEveryday;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final threshold = this.threshold;
    final isIn = !amount.isNegative;
    final size = Money(amount.minor.abs(), amount.currency);
    final sizeText = moneyText(context, size);

    if (threshold != null && _isLarge(amount, threshold)) {
      final thresholdText = moneyText(context, threshold);

      return WarningBlock(
        tone: Tone.warn,
        title: isIn
            ? texts.balanceLargeIn(sizeText)
            : texts.balanceLargeOut(sizeText),
        text: isIn
            ? texts.balanceLargeInText(thresholdText)
            : texts.balanceLargeOutText(thresholdText),
      );
    }

    // The savings and the second currency are not a part of it.
    if (!isEveryday) return const SizedBox.shrink();

    return WarningBlock(
      tone: Tone.info,
      icon: Icons.check_rounded,
      title: isIn
          ? texts.balanceSmallIn(sizeText)
          : texts.balanceSmallOut(sizeText),
      text: texts.balanceSmallText,
    );
  }
}
