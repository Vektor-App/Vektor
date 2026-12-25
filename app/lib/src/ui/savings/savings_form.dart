import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../entry/entry_builder.dart';
import '../feed/feed_builder.dart';
import '../plan/plan_note.dart';
import '../screen_layout.dart';
import 'savings_effect.dart';

/// Gives a form of a goal or of the cushion the feed and its account:
/// [accountId], else the first savings one.
class SavingsFormBuilder extends StatelessWidget {
  const SavingsFormBuilder({
    required this.data,
    required this.timeZone,
    required this.title,
    required this.accountId,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// Of the screen, while there is no account.
  final String title;
  final String? accountId;
  final Widget Function(BuildContext context, FeedData shown, Account account)
  builder;

  @override
  Widget build(BuildContext context) => FeedDataBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, shown) {
      final texts = AppLocalizations.of(context);
      final accounts = [
        for (final account in shown?.accounts ?? const <Account>[])
          if (account.type == AccountType.savings) account,
      ];
      final account =
          accounts.where((account) => account.id == accountId).firstOrNull ??
          accounts.firstOrNull;

      if (shown == null || account == null) {
        return ScreenLayout(
          header: BackHeader(title: title),
          children: [
            AppCard(
              child: Text(
                shown == null ? texts.devicesLoading : texts.savingsNoAccount,
              ),
            ),
          ],
        );
      }

      return builder(context, shown, account);
    },
  );
}

/// Only the savings accounts, as the server asks.
class SavingsAccountField extends StatelessWidget {
  const SavingsAccountField({
    required this.accounts,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// Of every type.
  final List<Account> accounts;
  final Account value;
  final ValueChanged<Account> onChanged;

  @override
  Widget build(BuildContext context) => AccountField(
    accounts: [
      for (final account in accounts)
        if (account.type == AccountType.savings) account,
    ],
    value: value,
    onChanged: onChanged,
  );
}

/// What is there before the first of the [payouts], with the [opening] amount
/// of a new item: the contribution of a period that began before them counts as
/// set aside.
Money setAsideBy(
  FeedView feed,
  String? itemId,
  PotPayouts payouts,
  Money? opening,
) {
  final zero = Money(0, feed.canSpend.untilPayout.currency);
  final view = feed.savings.where((view) => view.itemId == itemId).firstOrNull;
  if (view == null) return opening ?? zero;

  return payouts.isNow
      ? view.accumulated - view.deposited
      : view.accumulated + view.left;
}

/// Why a goal, the cushion or a contribution cannot be changed. Every screen
/// that changes one asks here.
Widget? contributionRefusal(AppLocalizations texts, DomainError error) =>
    planRefusal(texts, error);
