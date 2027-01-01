import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';
import '../../local/shared_record.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../history/history_road.dart';
import '../money_text.dart';
import '../pairs/pair_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'ledger_builder.dart';
import 'ledger_text.dart';
import 'record_form_screen.dart';
import 'record_screen.dart';
import 'shares_screen.dart';

/// So many records are shown at first, and with every "Show earlier records".
const _pageSize = 20;

/// The common ledger with a joint payer: who owes whom, and every record
/// (UC-23). Of a broken pair it can only be read.
class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.pairId,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String pairId;

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  var _count = _pageSize;

  void _open(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  void _handleNew({required bool isSettlement}) => _open(
    RecordFormScreen(
      data: widget.data,
      currency: widget.currency,
      timeZone: widget.timeZone,
      isSettlement: isSettlement,
      pairId: widget.pairId,
    ),
  );

  void _handleShares(Pair pair) => _open(
    SharesScreen(
      data: widget.data,
      currency: widget.currency,
      timeZone: widget.timeZone,
      pair: pair,
    ),
  );

  void _handleRecord(SharedRecord record) => _open(
    RecordScreen(
      data: widget.data,
      currency: widget.currency,
      timeZone: widget.timeZone,
      id: record.id,
    ),
  );

  @override
  Widget build(BuildContext context) => LedgerBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, ledger) {
      final texts = AppLocalizations.of(context);
      final LedgerScreen(:data, :currency, :timeZone, :pairId) = widget;
      final pair = ledger?.pair(pairId);

      if (ledger == null || pair == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.ledgerText),
          children: [
            if (ledger == null)
              AppCard(child: Text(texts.devicesLoading))
            else
              WarningBlock(tone: Tone.info, title: texts.ledgerGone),
          ],
        );
      }

      final shown = ledger.shown;
      final isOffline = shown.offlineSince != null;
      final isActive = pair.status == PairStatus.active;
      final records = ledger.recordsOf(pairId);
      final name = partnerText(texts, pair);

      return ScreenLayout(
        header: BackHeader(
          title: name,
          subtitle: isActive ? texts.ledgerText : texts.ledgerReadOnly,
        ),
        actions: !isActive
            ? const []
            : [
                MainButton(
                  label: texts.ledgerRecordExpense,
                  onPressed: isOffline
                      ? null
                      : () => _handleNew(isSettlement: false),
                ),
                SecondaryButton(
                  label: texts.ledgerSettleUp,
                  onPressed: isOffline
                      ? null
                      : () => _handleNew(isSettlement: true),
                ),
                if (isOffline) ButtonNote(texts.connectionNeeded),
                TextButton(
                  onPressed: () => _handleShares(pair),
                  child: Text(texts.ledgerSharesAndLink),
                ),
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
            _Balance(
              balance: ledger.balanceOf(pairId, currency),
              name: name,
              isEmpty: records.isEmpty,
              isFinal: !isActive,
            ),
          if (!isActive)
            WarningBlock(
              tone: Tone.info,
              title: texts.ledgerBroken,
              text: brokenText(texts, pair),
            ),
          if (records.isEmpty)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.inline,
                children: [
                  WholeWords(
                    texts.ledgerEmpty,
                    style: Theme.of(context).textTheme.titleLarge!,
                  ),
                  if (isActive) Text(texts.ledgerEmptyText),
                ],
              ),
            )
          else ...[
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
                      texts.ledgerRecords,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                HistoryRoad(
                  events: [
                    for (final (index, record) in records.take(_count).indexed)
                      _event(
                        context,
                        ledger,
                        record,
                        name: name,
                        balanceAfter: balanceAfter(
                          records.sublist(index),
                          currency,
                        ),
                      ),
                  ],
                ),
                if (records.length > _count)
                  TextButton(
                    onPressed: () => setState(() => _count += _pageSize),
                    child: Text(texts.ledgerEarlier),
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
    LedgerData ledger,
    SharedRecord record, {
    required String name,
    required Money balanceAfter,
  }) {
    final texts = AppLocalizations.of(context);
    final now = ledger.shown.now;
    final title = recordText(context, name, record, widget.currency);
    final day = dayText(context, record.date, today: dayOf(now));

    // The last change says the most about it.
    final last = ledger.changesOf(record.id).firstOrNull;
    final when = last == null || last.was == null
        ? null
        : momentText(context, inTimeZone(last.at, widget.timeZone), now);
    final changed = when == null
        ? null
        : record.isDeleted
        ? last!.isOwn
              ? texts.ledgerDeletedByYou(when)
              : texts.ledgerDeletedBy(name, when)
        : last!.isOwn
        ? texts.ledgerChangedByYou(when)
        : texts.ledgerChangedBy(name, when);

    final notes = [
      if (record.isSettlement && !record.isDeleted && balanceAfter.minor == 0)
        texts.ledgerBalanceBecame(moneyText(context, balanceAfter)),
      ?changed,
    ];

    return RoadEvent(
      title: record.isDeleted ? texts.ledgerDeletedTitle(title) : title,
      end: claimText(context, claimOfRecord(record, widget.currency)),
      time: [
        ?record.whatFor,
        day,
        if (record.shares case final shares?) sharesText(context, shares),
      ].join(', '),
      text: notes.isEmpty ? null : notes.join('\n'),
      isMuted: record.isDeleted,
      action: TextButton(
        onPressed: () => _handleRecord(record),
        child: Text(
          texts.transferOpen,
          semanticsLabel: '${texts.transferOpen}, $title, $day',
        ),
      ),
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({
    required this.balance,
    required this.name,
    required this.isEmpty,
    required this.isFinal,
  });

  final Money balance;
  final String name;

  /// Nothing was recorded yet.
  final bool isEmpty;

  /// The pair is broken.
  final bool isFinal;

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
                isEmpty
                    ? texts.ledgerBalance
                    : balance.minor == 0
                    ? texts.debtSettled
                    : balance.isNegative
                    ? texts.debtNamedByMe(name)
                    : texts.debtNamedToMe(name),
                style: textTheme.bodyLarge,
              ),
              MainNumber(
                amount: Money(balance.minor.abs(), balance.currency),
                style: textTheme.displayMedium,
              ),
              Text(
                isFinal ? texts.ledgerFinalBalance : texts.ledgerNotInCanSpend,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        );
      },
    ),
  );
}
