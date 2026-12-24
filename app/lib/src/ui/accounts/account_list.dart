import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../control.dart';
import '../money_text.dart';
import '../theme.dart';
import '../whole_words.dart';

/// Gives the accounts and their balances to [builder]. The accounts are null
/// until they are read; a balance that the server has not sent is not there.
class AccountsBuilder extends StatelessWidget {
  const AccountsBuilder({required this.data, required this.builder, super.key});

  final UserData data;
  final Widget Function(
    BuildContext context,
    List<Account>? accounts,
    Map<String, BalanceView> balances,
  )
  builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.accounts,
    builder: (_, accounts) => StreamBuilder(
      stream: data.balances,
      builder: (context, balances) =>
          builder(context, accounts.data, balances.data ?? const {}),
    ),
  );
}

/// The name of an account and what is on it.
class AccountRow extends StatelessWidget {
  const AccountRow({
    required this.account,
    required this.balance,
    this.text,
    this.warning,
    this.trailing,
    super.key,
  });

  final Account account;

  /// Null when it is not known: then no number is shown.
  final Money? balance;
  final String? text;

  /// What the user should look at, under the [text].
  final String? warning;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.touchTarget),
      child: Row(
        spacing: AppSpace.inline,
        children: [
          Expanded(
            child: MergeSemantics(
              // With a long name or a large font the amount goes to the next
              // line.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.inline,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WholeWords(account.name, style: textTheme.bodyLarge!),
                      if (text case final text?)
                        WholeWords(
                          text,
                          style: textTheme.bodySmall!.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (warning case final warning?)
                        Text(
                          warning,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.of(context).warn,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  if (balance case final balance?)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        moneyText(context, balance),
                        style: textTheme.titleMedium,
                      ),
                    ),
                ],
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A row that opens the history of its account. For a card with rows.
class AccountLink extends StatelessWidget {
  const AccountLink({
    required this.account,
    required this.balance,
    required this.onTap,
    this.text,
    this.warning,
    super.key,
  });

  final Account account;
  final Money? balance;
  final String? text;
  final String? warning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Control(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
    child: AccountRow(
      account: account,
      balance: balance,
      text: text,
      warning: warning,
      trailing: const Icon(Icons.chevron_right_rounded, size: 24),
    ),
  );
}
