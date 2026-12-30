import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/user_data.dart';
import '../feed/feed_builder.dart';
import '../module_off_block.dart';
import '../screen_layout.dart';

/// The record of a debt that a transaction is for.
typedef LinkedDebt = ({
  Counterparty person,
  DebtRecord record,

  /// With the person, see [DebtsData.balanceOf]. Null: there are no numbers.
  Money? balance,
});

/// What the screens of the debts are drawn from.
class DebtsData {
  const DebtsData({
    required this.people,
    required this.records,
    required this.shown,
    required this.isOn,
  });

  /// With the archived ones, by name.
  final List<Counterparty> people;

  /// With everybody, the last one first.
  final List<DebtRecord> records;
  final FeedData shown;

  /// The module. While it is off nobody is named (UC-24).
  final bool isOn;

  Counterparty? person(String id) =>
      people.where((person) => person.id == id).firstOrNull;

  /// Null: nothing was recorded with this person, or there are no numbers.
  DebtView? viewOf(String id) =>
      shown.feed?.debts.where((debt) => debt.counterpartyId == id).firstOrNull;

  /// Above zero the person owes the user.
  Money balanceOf(String id, Currency currency) =>
      viewOf(id)?.balance ?? Money(0, currency);

  /// Also while the module is off: it still follows the transaction.
  DebtRecord? recordOf(String transactionId) => records
      .where((record) => record.transactionId == transactionId)
      .firstOrNull;

  /// Null: the transaction is for nothing of the kind, or it is not shown.
  LinkedDebt? linkedTo(String transactionId) {
    final record = isOn ? recordOf(transactionId) : null;
    final person = record == null ? null : this.person(record.counterpartyId);

    return person == null
        ? null
        : (
            person: person,
            record: record!,
            balance: viewOf(person.id)?.balance,
          );
  }

  List<DebtRecord> recordsOf(String id) => [
    for (final record in records)
      if (record.counterpartyId == id) record,
  ];

  /// The active people with a balance above zero, or else below it.
  List<({Counterparty person, DebtView debt})> owing({required bool toMe}) => [
    for (final person in people)
      if (!person.isArchived)
        if (viewOf(person.id) case final debt?
            when debt.balance.minor != 0 && debt.balance.isNegative != toMe)
          (person: person, debt: debt),
  ];
}

/// Gives them to [builder], null until they are read.
class DebtsDataBuilder extends StatelessWidget {
  const DebtsDataBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, DebtsData? debts) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: data.counterparties,
      builder: (_, people) => StreamBuilder(
        stream: data.debtRecords,
        builder: (_, records) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) => builder(context, switch ((
            settings.data,
            people.data,
            records.data,
            shown,
          )) {
            (final settings?, final people?, final records?, final shown?) =>
              DebtsData(
                people: people,
                records: records,
                shown: shown,
                isOn: settings.hasDebts,
              ),
            _ => null,
          }),
        ),
      ),
    ),
  );
}

/// The same for a screen of the module. Another device can turn it off while the
/// screen is open: then that is said in its place (UC-24).
class DebtsBuilder extends StatelessWidget {
  const DebtsBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, DebtsData? debts) builder;

  @override
  Widget build(BuildContext context) => DebtsDataBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, debts) =>
        debts?.isOn ?? true ? builder(context, debts) : _DebtsOff(data: data),
  );
}

class _DebtsOff extends StatelessWidget {
  const _DebtsOff({required this.data});

  final UserData data;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.debts),
      children: [
        ModuleOffBlock(
          data: data,
          title: texts.moduleOff(texts.debts),
          text: texts.moduleOffText,
        ),
      ],
    );
  }
}
