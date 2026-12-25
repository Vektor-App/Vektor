import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../control.dart';
import '../entry/entry_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../whole_words.dart';

/// Asks which account a purchase from the savings was paid with: with another one
/// than theirs the money has to be moved first. Closes with true when the purchase
/// is saved (UC-11).
class PaidWithScreen extends StatelessWidget {
  const PaidWithScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.account,
    required this.other,
    required this.target,
    required this.amount,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Of the savings.
  final Account account;

  /// The everyday one that is offered.
  final Account other;
  final SavingsTarget target;

  /// Null: it is typed.
  final Money? amount;

  Future<void> _handleChoose(BuildContext context, Account? to) async {
    final navigator = Navigator.of(context);
    final isSaved = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => EntryScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          account: account,
          spend: (target: target, amount: amount, to: to, isRecorded: false),
        ),
      ),
    );

    if (isSaved == true && context.mounted) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.paidWithTitle),
      children: [
        for (final (to, label, note) in [
          (
            null,
            texts.paidWithSavings(account.name),
            texts.paidWithSavingsNote,
          ),
          (
            other,
            texts.paidWithOther(other.name),
            texts.paidWithOtherNote(account.name),
          ),
        ])
          AppCard(
            hasRows: true,
            child: _Choice(
              label: label,
              note: note,
              onTap: () => _handleChoose(context, to),
            ),
          ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.note, required this.onTap});

  final String label;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Control(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppCard.rowPadding,
        vertical: 4,
      ),
      child: Row(
        spacing: AppSpace.inline,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WholeWords(
                  label,
                  style: textTheme.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  note,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 24),
        ],
      ),
    );
  }
}

/// Opens the entry of a purchase from [target], which is on [account]. Asks first
/// which account it was paid with, when there is another one.
Future<void> openPurchase(
  BuildContext context, {
  required UserData data,
  required Currency currency,
  required String timeZone,
  required Account account,
  required SavingsTarget target,
  required Money? amount,
}) async {
  final last = await data.entryAccount();
  final accounts = await data.accounts.first;
  if (!context.mounted) return;
  // A second quick tap: the screen is open already.
  if (ModalRoute.isCurrentOf(context) == false) return;

  final everyday = accounts.where(
    (other) => other.type == AccountType.everyday && other.isPrimary,
  );
  final other =
      everyday.where((other) => other.id == last?.id).firstOrNull ??
      everyday.firstOrNull;

  await Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => other == null
          ? EntryScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
              account: account,
              spend: (
                target: target,
                amount: amount,
                to: null,
                isRecorded: false,
              ),
            )
          : PaidWithScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
              account: account,
              other: other,
              target: target,
              amount: amount,
            ),
    ),
  );
}
