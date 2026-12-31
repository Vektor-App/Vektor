import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/exchange.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../feed/feed_builder.dart';
import '../module_off_block.dart';

/// What the screens with exchanges are drawn from.
class ExchangesData {
  const ExchangesData({
    required this.records,
    required this.accounts,
    required this.settings,
    required this.shown,
  });

  /// The last one first, also while the module is off.
  final List<ExchangeRecord> records;

  /// Of both currencies, with the archived ones, also while the module is off.
  final List<Account> accounts;
  final Settings settings;
  final FeedData shown;

  /// The module (UC-24).
  bool get isOn => settings.hasSecondCurrency;

  ExchangeRecord? record(String id) =>
      records.where((record) => record.id == id).firstOrNull;

  ExchangeAmounts amountsOf(ExchangeRecord record) => (
    from: Money(record.fromMinor, _currencyOf(record.fromAccountId)),
    to: Money(record.toMinor, _currencyOf(record.toAccountId)),
  );

  /// Whether there is something to show for the days of a period.
  bool hasAny(bool Function(LocalDate day) isIn) =>
      isOn && records.any((record) => isIn(record.date));

  /// Into the second currency, else back from it.
  bool isInto(ExchangeRecord record) =>
      account(record.fromAccountId)?.isPrimary ?? true;

  Currency _currencyOf(String accountId) =>
      settings.currencyOf(account(accountId)) ?? settings.primaryCurrency!;

  Account? account(String? id) =>
      accounts.where((account) => account.id == id).firstOrNull;

  /// The active one that a side of a new exchange starts with.
  Account? first({required bool isPrimary}) {
    final fitting = shown.accounts.where(
      (account) => account.isPrimary == isPrimary,
    );

    return fitting
            .where((account) => account.type == AccountType.everyday)
            .firstOrNull ??
        fitting.firstOrNull;
  }
}

/// Gives them to [builder], null until they are read.
class ExchangesDataBuilder extends StatelessWidget {
  const ExchangesDataBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, ExchangesData? exchanges) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: data.everyAccount,
      builder: (_, accounts) => StreamBuilder(
        stream: data.exchanges,
        builder: (_, records) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) => builder(context, switch ((
            settings.data,
            accounts.data,
            records.data,
            shown,
          )) {
            (final settings?, final accounts?, final records?, final shown?) =>
              ExchangesData(
                records: records,
                accounts: accounts,
                settings: settings,
                shown: shown,
              ),
            _ => null,
          }),
        ),
      ),
    ),
  );
}

/// In place of what a screen of the second currency shows, while its module is
/// off (UC-24).
class SecondCurrencyOff extends StatelessWidget {
  const SecondCurrencyOff({required this.data, super.key});

  final UserData data;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ModuleOffBlock(
      data: data,
      title: texts.moduleOff(texts.secondCurrency),
      text: texts.moduleOffText,
    );
  }
}
