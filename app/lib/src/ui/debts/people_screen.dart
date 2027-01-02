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
import '../entry.dart';
import '../feed/feed_notes.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'counterparty_screen.dart';
import 'debt_text.dart';
import 'debts_builder.dart';

/// The people who are not in the list of the debts: those with whom all is
/// settled, or the archived ones with the way back (UC-20, UC-25).
class PeopleScreen extends StatelessWidget {
  const PeopleScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.isArchive,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final bool isArchive;

  @override
  Widget build(BuildContext context) => DebtsBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, debts) {
      final texts = AppLocalizations.of(context);
      final header = BackHeader(
        title: isArchive ? texts.peopleArchived : texts.debtsClosed,
      );

      if (debts == null) {
        return ScreenLayout(
          header: header,
          children: [AppCard(child: Text(texts.devicesLoading))],
        );
      }

      final shown = debts.shown;
      final isOffline = shown.offlineSince != null;
      final people = [
        for (final person in debts.people)
          if (isArchive
              ? person.isArchived
              : !person.isArchived &&
                    debts.recordsOf(person.id).isNotEmpty &&
                    debts.balanceOf(person.id, currency).minor == 0)
            person,
      ];

      final notice = [
        if (isOffline) ...[
          OfflineMark(shown: shown),
          if (isArchive)
            WarningBlock(tone: Tone.warn, title: texts.connectionNeeded),
        ],
        if (!isArchive || people.isNotEmpty)
          Text(isArchive ? texts.peopleArchivedText : texts.debtsClosedText),
      ];

      return ScreenLayout(
        header: header,
        notice: notice.isEmpty ? null : CardGroup(children: notice),
        children: [
          if (isArchive && people.isEmpty)
            AppCard(child: Text(texts.archiveEmpty)),
          for (final person in people)
            AppCard(
              key: ValueKey(person.id),
              hasRows: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.inline,
                children: [
                  Entry(
                    title: person.name,
                    text: _textOf(context, debts, person),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CounterpartyScreen(
                          data: data,
                          currency: currency,
                          timeZone: timeZone,
                          id: person.id,
                        ),
                      ),
                    ),
                  ),
                  if (isArchive)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppCard.rowPadding,
                      ),
                      child: RestoreButton(
                        data: data,
                        kind: ArchivedKind.counterparty,
                        id: person.id,
                        name: person.name,
                        label: texts.archiveRestore,
                        done: texts.personRestored,
                        isOffline: isOffline,
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  String _textOf(BuildContext context, DebtsData debts, Counterparty person) {
    final texts = AppLocalizations.of(context);
    final now = debts.shown.now;
    if (!isArchive) {
      return texts.debtClosedOn(
        dayText(
          context,
          debts.recordsOf(person.id).first.date,
          today: dayOf(now),
        ),
      );
    }

    final balance = debts.balanceOf(person.id, currency);

    return [
      if (balance.minor != 0)
        texts.debtOwesAmount(
          balance.isNegative ? texts.debtIOwe : texts.debtOwesMe,
          debtMoneyText(context, balance),
        ),
      archivedOn(context, person.archivedAt, now, timeZone),
    ].join('\n');
  }
}
