import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../accounts/archive_text.dart';
import '../accounts/restore_button.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'restore_pot_screen.dart';
import 'savings_text.dart';

/// The goals that are out of the plan, and the way back (UC-25).
class ArchivedPotsScreen extends StatelessWidget {
  const ArchivedPotsScreen({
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

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.archivedItems,
    builder: (_, archived) => StreamBuilder(
      stream: data.planItems,
      builder: (_, items) => StreamBuilder(
        stream: data.savingsEvents,
        builder: (_, events) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) {
            final texts = AppLocalizations.of(context);
            final days = archived.data;
            final all = items.data;
            final isOffline = shown?.offlineSince != null;

            return ScreenLayout(
              header: BackHeader(title: texts.potsArchived),
              notice: shown == null || all == null || (days?.isEmpty ?? true)
                  ? null
                  : CardGroup(
                      children: [
                        if (isOffline) ...[
                          OfflineMark(shown: shown),
                          WarningBlock(
                            tone: Tone.warn,
                            title: texts.connectionNeeded,
                          ),
                        ],
                        Text(texts.potBackEmpty),
                      ],
                    ),
              children: [
                if (shown == null || days == null || all == null)
                  AppCard(child: Text(texts.devicesLoading))
                else if (days.isEmpty)
                  AppCard(child: Text(texts.archiveEmpty))
                else
                  for (final item in all)
                    if (days[item.id] case final at?)
                      AppCard(
                        key: ValueKey(item.id),
                        child: _buildPot(
                          context,
                          shown,
                          all,
                          item,
                          at,
                          events.data ?? const [],
                        ),
                      ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _buildPot(
    BuildContext context,
    FeedData shown,
    List<PlanItem> items,
    PlanItem item,
    DateTime at,
    List<SavingsEvent> events,
  ) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final isOffline = shown.offlineSince != null;
    final savings = {
      for (final account in shown.planAccounts)
        if (account.type == AccountType.savings) account.id,
    };
    // As the server checks it: also what is planned for later.
    final hasAccount = PlanItem(id: item.id, versions: item.made)
        .contentFrom(planDay(shown.feed, dayOf(shown.now)))
        .every((data) => data is Goal && savings.contains(data.accountId));
    final name = potName(texts, items, item.id);
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        WholeWords(name, style: textTheme.titleMedium!),
        Text(
          [
            archivedOn(context, at, shown.now, timeZone),
            ?_moneyText(context, items, item, at, events),
          ].join('\n'),
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (hasAccount)
          RestoreButton(
            data: data,
            kind: ArchivedKind.goal,
            id: item.id,
            name: name,
            label: texts.archiveRestore,
            done: texts.potRestored,
            doneElsewhere: texts.potRestoredElsewhere,
            isOffline: isOffline,
          )
        else if (savings.isEmpty) ...[
          Text(texts.savingsNoAccount),
          SecondaryButton(
            label: texts.savingsCreateAccount,
            onPressed: () => open(
              AccountFormScreen(
                data: data,
                currency: currency,
                type: AccountType.savings,
              ),
            ),
          ),
        ] else
          SecondaryButton(
            label: texts.archiveRestore,
            semanticsLabel: '${texts.archiveRestore}, $name',
            onPressed: isOffline
                ? null
                : () => open(
                    RestorePotScreen(
                      data: data,
                      timeZone: timeZone,
                      goalId: item.id,
                    ),
                  ),
          ),
      ],
    );
  }

  /// Where the money went when [item] was archived. Null when it was empty.
  String? _moneyText(
    BuildContext context,
    List<PlanItem> items,
    PlanItem item,
    DateTime at,
    List<SavingsEvent> events,
  ) {
    final texts = AppLocalizations.of(context);
    // It could have been archived before, too. The two are of one command.
    final move = events
        .where(
          (event) =>
              event.target.itemId == item.id &&
              event.transactionId == null &&
              !event.isOpening &&
              event.amount < 0 &&
              at.difference(event.at).abs() < const Duration(minutes: 1),
        )
        .firstOrNull;
    if (move == null) return null;

    final amount = moneyText(context, Money(-move.amount, currency));

    return switch (otherSideOf(move, events)) {
      null => texts.potArchivedReleased(amount),
      SavingsEvent(:final target) => texts.potArchivedTo(
        amount,
        targetName(texts, items, target),
      ),
    };
  }
}
