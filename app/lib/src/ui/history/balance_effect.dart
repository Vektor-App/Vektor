import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../entry/closed_period.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../ledger/ledger_text.dart';
import '../money_text.dart';
import 'became_text.dart';
import 'correction_effect.dart';

/// Where a transaction counts, as it was or as it will be.
typedef TransactionPlace = ({
  String accountId,
  Money amount,
  DateTime at,
  bool isHold,
});

/// [currency] is that of the account.
TransactionPlace placeOf(
  AccountTransaction transaction,
  Currency currency,
  String timeZone,
) => (
  accountId: transaction.accountId,
  amount: Money(transaction.minor, currency),
  at: momentOf(transaction, timeZone),
  isHold: transaction.isHold,
);

/// On the clocks of [timeZone]. A line of a statement has only its day: the
/// start of it.
DateTime momentOf(AccountTransaction transaction, String timeZone) =>
    switch (transaction.occurredAt) {
      null => atClock(transaction.occurredOn, timeZone, hour: 0, minute: 0),
      final at => inTimeZone(at, timeZone),
    };

/// What an edit or a deletion does to the balances, and why it may do nothing: a
/// balance that is later than the transaction has it already.
class BalanceEffect extends StatelessWidget {
  const BalanceEffect({
    required this.shown,
    required this.timeZone,
    required this.was,
    required this.becomes,
    this.effect = const CorrectionEffect(),
    this.title,
    super.key,
  });

  final FeedData shown;

  /// Of the user.
  final String timeZone;

  /// Both sides of a transfer, else one.
  final List<TransactionPlace> was;

  /// The same ones. Empty: deleted.
  final List<TransactionPlace> becomes;

  /// Besides the balances.
  final CorrectionEffect effect;

  /// "What will change" by default.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final lines = <Widget>[];
    final included = <(String, String)>[];
    // The sides of a transfer between two everyday accounts make nothing. The
    // second currency is in no spending.
    Money? everyday;

    final ids = {
      for (final place in was) place.accountId,
      for (final place in becomes) place.accountId,
    };
    // Those of the second currency are here only while its module is on.
    final showsCode = shown.accounts.any(
      (account) => ids.contains(account.id) && !account.isPrimary,
    );
    final amountText = showsCode ? moneyCodeText : moneyText;

    for (final id in ids) {
      final account = shown.accounts
          .where((account) => account.id == id)
          .firstOrNull;
      final balance = shown.feed?.current.balances
          .where((balance) => balance.accountId == id)
          .firstOrNull;
      if (account == null || balance == null) continue;

      bool isIncluded(TransactionPlace place) =>
          place.accountId == id &&
          !place.at.isAfter(balance.asOf) &&
          // A posted balance has no hold in it.
          !(place.isHold && balance.posted != null);
      Money sumOf(List<TransactionPlace> places) => places
          .where((place) => place.accountId == id && !isIncluded(place))
          .fold(
            Money(0, balance.available.currency),
            (sum, place) => sum + place.amount,
          );

      final next = balance.available - sumOf(was) + sumOf(becomes);
      final hasIncluded = was.any(isIncluded) || becomes.any(isIncluded);
      final now = amountText(context, balance.available);
      final label = showsCode
          ? currencyLabel(account.name, balance.available.currency)
          : account.name;

      if (next != balance.available) {
        lines.add(_line(context, label, balance.available, next));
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

      if (becomes.isEmpty &&
          account.isPrimary &&
          account.type == AccountType.everyday) {
        for (final place in was.where(isIncluded)) {
          final day = dayOf(inTimeZone(place.at, timeZone));
          final firstAt = balance.firstAt;
          // An account is counted from its first balance.
          final isCounted = firstAt == null || place.at.isAfter(firstAt);
          if (!isCounted || isInClosedPeriod(shown.feed, day)) continue;

          everyday = everyday == null ? place.amount : everyday + place.amount;
        }
      }
    }

    for (final (:label, :was, :became) in effect.lines) {
      if (was == became) continue;

      lines.add(_line(context, label, was, became));
    }

    final debt = effect.debt;
    final shared = effect.shared;
    if (lines.isEmpty &&
        effect.notes.isEmpty &&
        debt == null &&
        shared == null) {
      return const SizedBox.shrink();
    }

    return AppCard(
      child: CardGroup(
        children: [
          Semantics(
            header: true,
            child: Text(
              title ?? texts.transactionEffect,
              style: textTheme.titleMedium,
            ),
          ),
          ...lines,
          for (final note in effect.notes) Text(note),
          if (debt case (:final linked, :final amount))
            LinkedDebtChange(debt: linked, amount: amount),
          if (shared case (
            :final linked,
            :final currency,
            :final amount,
            :final day,
          ))
            LinkedRecordChange(
              linked: linked,
              currency: currency,
              today: dayOf(shown.now),
              amount: amount,
              day: day,
            ),
          if (included.isNotEmpty)
            Text(
              switch (included) {
                [(final account, final moment)] => texts.transactionIncluded(
                  account,
                  moment,
                ),
                [final first, final second] => texts.transactionIncludedBoth(
                  first.$1,
                  first.$2,
                  second.$1,
                  second.$2,
                ),
                // A transfer with another account on one side.
                _ => [
                  for (final (account, moment) in included)
                    texts.transactionIncluded(account, moment),
                ].join('\n'),
              },
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          if (everyday != null && everyday.isNegative)
            Text(
              texts.effectEveryday(
                amountText(context, Money(-everyday.minor, everyday.currency)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, String label, Money was, Money became) {
    final style = Theme.of(context).textTheme.bodyLarge!;

    return EndLine(
      label: label,
      style: style,
      end: BecameText(
        was: moneyText(context, was),
        became: moneyText(context, became),
        style: style.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
