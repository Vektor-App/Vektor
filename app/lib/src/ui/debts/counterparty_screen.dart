import 'package:intl/intl.dart' show toBeginningOfSentenceCase;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/archive_text.dart';
import '../accounts/restore_button.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../history/history_road.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'archive_person_screen.dart';
import 'debt_form_screen.dart';
import 'debt_text.dart';
import 'debts_builder.dart';
import 'delete_person_screen.dart';
import 'person_form_screen.dart';

/// What is between the user and one person: how much, by when, and every record
/// (UC-20).
class CounterpartyScreen extends StatelessWidget {
  const CounterpartyScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.id,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String id;

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  DebtFormScreen _form(
    Counterparty person, {
    DebtKind? repayment,
    DebtRecord? record,
  }) => DebtFormScreen(
    data: data,
    currency: currency,
    timeZone: timeZone,
    // The person of a record can be corrected.
    person: record == null ? person : null,
    repayment: repayment,
    record: record,
  );

  /// The person is gone then, and this screen with it.
  Future<void> _handleOut(
    BuildContext context,
    Widget screen,
    String done,
  ) async {
    final isDone = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => screen));

    if (isDone == true && context.mounted) closeWith(context, done);
  }

  @override
  Widget build(BuildContext context) => DebtsBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, debts) {
      final texts = AppLocalizations.of(context);
      final person = debts?.person(id);

      if (debts == null || person == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.debts),
          children: [
            if (debts == null)
              AppCard(child: Text(texts.devicesLoading))
            else
              WarningBlock(tone: Tone.info, title: texts.personGone),
          ],
        );
      }

      final shown = debts.shown;
      final today = dayOf(shown.now);
      final records = debts.recordsOf(id);
      final view = debts.viewOf(id);
      final balance = debts.balanceOf(id, currency);
      final isOpen = balance.minor != 0;
      final isOffline = shown.offlineSince != null;
      void handleRename() =>
          _open(context, PersonFormScreen(data: data, person: person));

      return ScreenLayout(
        header: BackHeader(
          title: person.name,
          subtitle: person.isArchived
              ? archivedOn(context, person.archivedAt, shown.now, timeZone)
              : records.isEmpty
              ? texts.debtsNoRecords
              : isOpen || shown.feed == null
              ? null
              : texts.debtClosedOn(
                  dayText(context, records.first.date, today: today),
                ),
        ),
        actions: person.isArchived
            ? [
                RestoreButton(
                  data: data,
                  kind: ArchivedKind.counterparty,
                  id: id,
                  name: person.name,
                  label: texts.archiveRestore,
                  done: texts.personRestored,
                  isOffline: isOffline,
                ),
              ]
            : [
                if (isOpen)
                  MainButton(
                    label: texts.debtRecordRepayment,
                    onPressed: isOffline
                        ? null
                        : () => _open(
                            context,
                            _form(
                              person,
                              repayment: balance.isNegative
                                  ? DebtKind.returnedByMe
                                  : DebtKind.returnedToMe,
                            ),
                          ),
                  ),
                if (isOpen)
                  SecondaryButton(
                    label: texts.debtRecordMore,
                    onPressed: isOffline
                        ? null
                        : () => _open(context, _form(person)),
                  )
                else
                  MainButton(
                    label: records.isEmpty
                        ? texts.debtsRecord
                        : texts.debtRecordAgain,
                    onPressed: isOffline
                        ? null
                        : () => _open(context, _form(person)),
                  ),
                if (isOffline) ButtonNote(texts.connectionNeeded),
                TextButton(
                  onPressed: handleRename,
                  child: Text(texts.personRename),
                ),
                TextButton(
                  onPressed: () => _handleOut(
                    context,
                    ArchivePersonScreen(
                      data: data,
                      timeZone: timeZone,
                      person: person,
                      balance: balance,
                    ),
                    texts.personArchived,
                  ),
                  child: Text(texts.archiveAction),
                ),
                if (records.isEmpty)
                  TextButton(
                    onPressed: () => _handleOut(
                      context,
                      DeletePersonScreen(data: data, person: person),
                      texts.personDeleted,
                    ),
                    style: controlStyle(
                      Theme.of(context).colorScheme,
                      content: Theme.of(context).colorScheme.error,
                    ),
                    child: Text(texts.deleteAction),
                  )
                else
                  ButtonNote(texts.personOnlyArchive),
              ],
        children: [
          if (isOffline) OfflineMark(shown: shown),
          if (shown.feed == null)
            NoFeedBlock(
              isUnreadable: shown.isUnreadable,
              data: data,
              currency: currency,
              timeZone: timeZone,
            )
          else
            _Balance(balance: balance),
          if (person.isArchived)
            WarningBlock(tone: Tone.info, title: texts.personArchivedText)
          else
            for (final part in view?.parts ?? const <DebtPart>[])
              _Part(
                part: part,
                hasAmount: view!.parts.length > 1,
                isInCanSpend: shown.feed!.canSpend.terms
                    .where((term) => term.kind == CanSpendTermKind.debts)
                    .expand((term) => term.items)
                    .any(
                      (item) =>
                          item.id == id && item.occurrence == part.expectedDate,
                    ),
                today: today,
                onDate: switch (records
                    .where((record) => record.id == part.recordId)
                    .firstOrNull) {
                  null => null,
                  final record => () => _open(
                    context,
                    _form(person, record: record),
                  ),
                },
              ),
          if (records.isNotEmpty) ...[
            CardGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    left: 10,
                    top: AppSpace.inline,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      texts.transactionHistory,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                HistoryRoad(
                  events: [
                    for (final record in records)
                      _event(
                        context,
                        record,
                        today: today,
                        onEdit: person.isArchived
                            ? null
                            : () =>
                                  _open(context, _form(person, record: record)),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ],
      );
    },
  );

  RoadEvent _event(
    BuildContext context,
    DebtRecord record, {
    required LocalDate today,
    required VoidCallback? onEdit,
  }) {
    final texts = AppLocalizations.of(context);
    final DebtRecord(:kind, :minor, :date, :expectedDate) = record;
    final day = dayText(context, date, today: today);
    final amount = debtMoneyText(context, Money(minor, currency));
    final title = debtKindText(texts, kind);

    return RoadEvent(
      title: title,
      time: [
        day,
        if (expectedDate != null)
          (kind.isGiven ? texts.debtExpectedBy : texts.debtGiveBackBy)(
            dayText(context, expectedDate, today: today),
          ),
      ].join(', '),
      value: amount,
      text: record.transactionId == null ? texts.debtNoAccount : null,
      action: onEdit == null
          ? null
          : TextButton(
              onPressed: onEdit,
              child: Text(
                texts.transactionEdit,
                semanticsLabel: texts.debtEditNamed('$title, $day, $amount'),
              ),
            ),
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({required this.balance});

  final Money balance;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                balance.minor == 0
                    ? texts.debtSettled
                    : balance.isNegative
                    ? texts.debtIOwe
                    : texts.debtOwesMe,
                style: textTheme.bodyLarge,
              ),
              MainNumber(
                amount: Money(balance.minor.abs(), balance.currency),
                style: textTheme.displayMedium,
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// By when a part of the debt is expected, and where it counts.
class _Part extends StatelessWidget {
  const _Part({
    required this.part,
    required this.hasAmount,
    required this.isInCanSpend,
    required this.today,
    required this.onDate,
  });

  final DebtPart part;

  /// One of several.
  final bool hasAmount;
  final bool isInCanSpend;
  final LocalDate today;

  /// Null: this device does not have the record yet.
  final VoidCallback? onDate;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final DebtPart(:amount, expectedDate: date) = part;
    final isMine = amount.isNegative;
    final isOverdue = date != null && date.compareTo(today) < 0;
    final due = dueText(context, date, isMine: isMine, today: today);

    return WarningBlock(
      tone: isOverdue ? Tone.warn : Tone.info,
      icon: isOverdue ? null : Icons.event_outlined,
      title: hasAmount
          ? texts.debtPartOf(debtMoneyText(context, amount), due)
          : toBeginningOfSentenceCase(due),
      text: date == null
          ? texts.debtNotInForecast
          : isMine
          ? isInCanSpend
                ? texts.debtInCanSpend
                : texts.debtNotYetInCanSpend
          : isOverdue
          ? texts.debtOutOfForecast
          : texts.debtInForecast,
      actions: [
        if (onDate != null)
          TextButton(
            onPressed: onDate,
            child: Text(
              date == null
                  ? texts.debtSetDate
                  : isOverdue
                  ? texts.debtSetNewDate
                  : texts.debtChangeDate,
            ),
          ),
      ],
    );
  }
}
