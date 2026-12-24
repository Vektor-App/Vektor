import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'event_form_screen.dart';
import 'plan_item_name.dart';
import 'plan_item_text.dart';

/// The yearly events of the plan (UC-5).
class EventsCard extends StatelessWidget {
  const EventsCard({
    required this.data,
    required this.currency,
    required this.items,
    required this.shown,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of every kind.
  final List<PlanItem> items;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final today = dayOf(shown.now);
    final events = _events(today);
    void openForm([PlanItem? item]) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventFormScreen(
          data: data,
          currency: currency,
          today: today,
          firstDay: shown.feed?.current.start,
          payouts: shown.feed?.payouts ?? const [],
          item: item,
        ),
      ),
    );

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Semantics(
              header: true,
              child: WholeWords(
                texts.payoutEvents,
                style: textTheme.titleMedium!,
              ),
            ),
          ),
          for (final (item, event) in events)
            Entry(
              title: event.name,
              value: moneyText(context, event.amount),
              text: planItemLines<YearlyEvent>(
                context,
                item,
                today,
                (data) => eventText(context, data, today),
                laterOf: (data) => [
                  if (data.name != event.name) data.name,
                  moneyText(context, data.amount),
                  eventText(context, data, today),
                ].join(', '),
              ),
              onTap: () => openForm(item),
            ),
          if (events.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: Text(
                texts.eventsNone,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: openForm, child: Text(texts.eventAdd)),
          ),
        ],
      ),
    );
  }

  /// With what is in force on [today], or planned first. By the next date; one
  /// of this period that has passed and does not repeat is the last, one of a
  /// closed period is left out.
  List<(PlanItem, YearlyEvent)> _events(LocalDate today) {
    final start = shown.feed?.current.start;
    final found = <(PlanItem, YearlyEvent, LocalDate?)>[];

    for (final item in items) {
      if (item.contentFrom(today).firstOrNull case final YearlyEvent event) {
        final next = nextEvent(event, today);
        final isOver =
            next == null &&
            item.versions.last.effectiveFrom.compareTo(today) <= 0 &&
            start != null &&
            nextEvent(event, start) == null;
        if (!isOver) found.add((item, event, next));
      }
    }

    found.sort((a, b) {
      if (a.$3 == b.$3) return a.$2.name.compareTo(b.$2.name);
      if (a.$3 == null) return 1;

      return b.$3 == null ? -1 : a.$3!.compareTo(b.$3!);
    });

    return [for (final (item, event, _) in found) (item, event)];
  }
}
