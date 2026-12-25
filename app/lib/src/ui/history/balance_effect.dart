import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../theme.dart';
import 'became_text.dart';

/// Where a transaction counts, as it was or as it will be.
typedef TransactionPlace = ({String accountId, Money amount, DateTime at});

/// Of one that can be corrected. [currency] is that of the account.
TransactionPlace placeOf(AccountTransaction transaction, Currency currency) => (
  accountId: transaction.accountId,
  amount: Money(transaction.minor, currency),
  at: transaction.occurredAt!,
);

/// What an edit or a deletion does to the balances, and why it may do nothing: a
/// balance that is later than the transaction has it already.
class BalanceEffect extends StatelessWidget {
  const BalanceEffect({
    required this.shown,
    required this.timeZone,
    required this.was,
    required this.becomes,
    super.key,
  });

  final FeedData shown;

  /// Of the user.
  final String timeZone;

  /// Both sides of a transfer, else one.
  final List<TransactionPlace> was;

  /// Null: deleted.
  final TransactionPlace? becomes;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final lines = <Widget>[];
    final included = <(String, String)>[];

    for (final id in {
      for (final place in was) place.accountId,
      ?becomes?.accountId,
    }) {
      final account = shown.accounts
          .where((account) => account.id == id)
          .firstOrNull;
      final balance = shown.feed?.current.balances
          .where((balance) => balance.accountId == id)
          .firstOrNull;
      if (account == null || balance == null) continue;

      bool isIncluded(TransactionPlace? place) =>
          place != null &&
          place.accountId == id &&
          !place.at.isAfter(balance.asOf);
      Money counted(TransactionPlace? place) =>
          place == null || place.accountId != id || isIncluded(place)
          ? Money(0, balance.available.currency)
          : place.amount;

      final next = was.fold(
        balance.available + counted(becomes),
        (sum, place) => sum - counted(place),
      );
      final hasIncluded = was.any(isIncluded) || isIncluded(becomes);
      final now = moneyText(context, balance.available);

      if (next != balance.available) {
        lines.add(
          EndLine(
            label: account.name,
            style: textTheme.bodyLarge!,
            end: BecameText(
              was: now,
              became: moneyText(context, next),
              style: textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        );
      } else if (hasIncluded) {
        lines.add(
          Text(
            texts.transactionStays(account.name, now),
            style: textTheme.bodyLarge,
          ),
        );
      }

      if (hasIncluded) {
        included.add((
          account.name,
          momentText(context, inTimeZone(balance.asOf, timeZone), shown.now),
        ));
      }
    }

    if (lines.isEmpty) return const SizedBox.shrink();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Semantics(
            header: true,
            child: Text(texts.transactionEffect, style: textTheme.titleMedium),
          ),
          ...lines,
          if (included.isNotEmpty)
            Text(
              switch (included) {
                [(final account, final moment)] => texts.transactionIncluded(
                  account,
                  moment,
                ),
                // A transaction has one account, or two before and after.
                _ => texts.transactionIncludedBoth(
                  included.first.$1,
                  included.first.$2,
                  included.last.$1,
                  included.last.$2,
                ),
              },
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
