import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../entry/entry_screen.dart';
import '../feed/feed_builder.dart';

/// What the money for a purchase that was paid with an everyday account can be
/// taken from. Null: there is none, or [transaction] is not such a purchase.
SavingsView? savedFor(AccountTransaction transaction, FeedData shown) =>
    transaction.minor < 0 &&
        !transaction.isTransfer &&
        transaction.kind != TransactionKind.discrepancy &&
        shown.planAccounts.any(
          (account) =>
              account.id == transaction.accountId &&
              account.type == AccountType.everyday,
        )
    ? shown.feed?.savings
          .where((view) => view.accumulated.minor > 0)
          .firstOrNull
    : null;

/// The same amount came to the account of [transaction] from a savings pot or
/// from the cushion.
bool isPaidBack(
  AccountTransaction transaction,
  List<Transfer> transfers,
  List<AccountTransaction> all,
) => all.any(
  (credit) =>
      credit.accountId == transaction.accountId &&
      credit.minor == -transaction.minor &&
      isTaken(transferOf(transfers, credit)?.assignment),
);

/// Opens the entry that moves the money for [transaction] from the account of
/// [saved] to the one that has paid. Gives true when it is saved.
Future<bool?> openTakeSaved(
  BuildContext context, {
  required UserData data,
  required Currency currency,
  required String timeZone,
  required AccountTransaction transaction,
  required SavingsView saved,
  required List<Account> accounts,
}) async {
  Account? named(String id) =>
      accounts.where((account) => account.id == id).firstOrNull;
  final from = named(saved.accountId);
  if (from == null) return null;

  return Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => EntryScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        account: from,
        spend: (
          target: null,
          amount: Money(-transaction.minor, currency),
          to: named(transaction.accountId),
          isRecorded: true,
        ),
      ),
    ),
  );
}
