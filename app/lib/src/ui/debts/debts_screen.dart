import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/feed_notes.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'counterparty_screen.dart';
import 'debt_form_screen.dart';
import 'debt_text.dart';
import 'debts_builder.dart';
import 'people_screen.dart';
import 'person_form_screen.dart';

/// Who owes whom, with people outside the app (UC-20).
class DebtsScreen extends StatelessWidget {
  const DebtsScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  void _handlePerson(BuildContext context, String id) => _open(
    context,
    CounterpartyScreen(
      data: data,
      currency: currency,
      timeZone: timeZone,
      id: id,
    ),
  );

  void _handleRecord(BuildContext context, [Counterparty? person]) => _open(
    context,
    DebtFormScreen(
      data: data,
      currency: currency,
      timeZone: timeZone,
      person: person,
    ),
  );

  /// The first debt is recorded next.
  Future<void> _handleAdd(BuildContext context) async {
    final person = await Navigator.of(context).push(
      MaterialPageRoute<Counterparty>(
        builder: (_) => PersonFormScreen(data: data),
      ),
    );

    if (person != null && context.mounted) _handleRecord(context, person);
  }

  @override
  Widget build(BuildContext context) => DebtsBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, debts) {
      final texts = AppLocalizations.of(context);

      if (debts == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.debts, subtitle: texts.debtsText),
          children: [AppCard(child: Text(texts.devicesLoading))],
        );
      }

      final shown = debts.shown;
      final isOffline = shown.offlineSince != null;
      final today = dayOf(shown.now);
      final active = [
        for (final person in debts.people)
          if (!person.isArchived) person,
      ];
      final archived = debts.people.length - active.length;
      final fresh = [
        for (final person in active)
          if (debts.recordsOf(person.id).isEmpty) person,
      ];
      final closed = [
        for (final person in active)
          if (!fresh.contains(person) &&
              debts.balanceOf(person.id, currency).minor == 0)
            person,
      ];

      return ScreenLayout(
        header: BackHeader(title: texts.debts, subtitle: texts.debtsText),
        actions: [
          if (active.isNotEmpty)
            MainButton(
              label: texts.debtsRecord,
              onPressed: isOffline ? null : () => _handleRecord(context),
            ),
          if (isOffline) ButtonNote(texts.connectionNeeded),
        ],
        children: [
          if (isOffline) OfflineMark(shown: shown),
          if (active.isEmpty)
            EmptyState(
              title: texts.debtsEmpty,
              text: texts.debtsEmptyText,
              action: (
                label: texts.debtsAddPerson,
                onPressed: isOffline ? null : () => _handleAdd(context),
              ),
            )
          else if (shown.feed == null) ...[
            NoFeedBlock(
              isUnreadable: shown.isUnreadable,
              data: data,
              currency: currency,
              timeZone: timeZone,
            ),
            AppCard(
              hasRows: true,
              child: Column(
                children: [
                  for (final person in active)
                    Entry(
                      title: person.name,
                      onTap: () => _handlePerson(context, person.id),
                    ),
                ],
              ),
            ),
          ] else ...[
            for (final (toMe, title) in [
              (true, texts.debtsToMe),
              (false, texts.debtsByMe),
            ])
              if (debts.owing(toMe: toMe) case final owing
                  when owing.isNotEmpty)
                AppCard(
                  hasRows: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpace.inline,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppCard.rowPadding,
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                      for (final (:person, :debt) in owing)
                        Entry(
                          title: person.name,
                          text: _dueOf(context, debt, today),
                          value: debtMoneyText(context, debt.balance),
                          onTap: () => _handlePerson(context, person.id),
                        ),
                    ],
                  ),
                ),
            if (fresh.isNotEmpty)
              AppCard(
                hasRows: true,
                child: Column(
                  spacing: AppSpace.inline,
                  children: [
                    for (final person in fresh)
                      Entry(
                        title: person.name,
                        text: texts.debtsNoRecords,
                        onTap: () => _handlePerson(context, person.id),
                      ),
                  ],
                ),
              ),
          ],
          if (closed.isNotEmpty && shown.feed != null || archived > 0)
            AppCard(
              hasRows: true,
              child: Column(
                spacing: AppSpace.inline,
                children: [
                  if (closed.isNotEmpty && shown.feed != null)
                    Entry(
                      title: texts.debtsClosed,
                      text: texts.debtsPeople(closed.length),
                      onTap: () => _open(
                        context,
                        PeopleScreen(
                          data: data,
                          currency: currency,
                          timeZone: timeZone,
                          isArchive: false,
                        ),
                      ),
                    ),
                  if (archived > 0)
                    Entry(
                      title: texts.archive,
                      text: texts.debtsPeople(archived),
                      onTap: () => _open(
                        context,
                        PeopleScreen(
                          data: data,
                          currency: currency,
                          timeZone: timeZone,
                          isArchive: true,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  /// Of the part that is due first.
  static String _dueOf(BuildContext context, DebtView debt, LocalDate today) {
    final DebtPart(:amount, :expectedDate) = debt.parts.first;
    final due = dueText(
      context,
      expectedDate,
      isMine: amount.isNegative,
      today: today,
    );

    return debt.parts.length == 1
        ? due
        : AppLocalizations.of(context)
              .debtPartOf(debtMoneyText(context, amount), due);
  }
}
