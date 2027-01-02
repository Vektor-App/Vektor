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
import '../pairs/pairs_off_block.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'break_link_screen.dart';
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

  void _handleNew(Pair pair, {required bool isSettlement}) => _open(
    RecordFormScreen(
      data: widget.data,
      currency: pair.currency,
      timeZone: widget.timeZone,
      isSettlement: isSettlement,
      pairId: pair.id,
    ),
  );

  void _handleShares(Pair pair) => _open(
    SharesScreen(data: widget.data, timeZone: widget.timeZone, pair: pair),
  );

  void _handleRecord(SharedRecord record) => _open(
    RecordScreen(
      data: widget.data,
      currency: widget.currency,
      timeZone: widget.timeZone,
      id: record.id,
    ),
  );

  Future<void> _handleBreak() async {
    final LedgerScreen(:data, :timeZone, :pairId) = widget;
    final isBroken = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            BreakLinkScreen(data: data, timeZone: timeZone, pairId: pairId),
      ),
    );

    if (isBroken == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).ledgerBroken)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => LedgerBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, ledger) {
      final texts = AppLocalizations.of(context);
      final LedgerScreen(:data, :timeZone, :pairId) = widget;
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
      final header = BackHeader(
        title: name,
        subtitle: isActive ? texts.ledgerText : texts.ledgerReadOnly,
      );
      final broken = WarningBlock(
        tone: Tone.info,
        title: texts.ledgerBroken,
        text: brokenText(texts, pair),
      );

      if (ledger.offFor(pair.currency) case final off?) {
        final scheme = Theme.of(context).colorScheme;

        return ScreenLayout(
          header: header,
          actions: !isActive
              ? const []
              : [
                  TextButton(
                    onPressed: isOffline ? null : _handleBreak,
                    style: controlStyle(scheme, content: scheme.error),
                    child: Text(texts.ledgerBreak),
                  ),
                  if (isOffline) ButtonNote(texts.connectionNeeded),
                ],
          children: [
            if (isOffline) OfflineMark(shown: shown),
            PairsOffBlock(data: data, module: off),
            if (!isActive) broken,
          ],
        );
      }

      return ScreenLayout(
        header: header,
        actions: !isActive
            ? const []
            : [
                MainButton(
                  label: texts.ledgerRecordExpense,
                  onPressed: isOffline
                      ? null
                      : () => _handleNew(pair, isSettlement: false),
                ),
                SecondaryButton(
                  label: texts.ledgerSettleUp,
                  onPressed: isOffline
                      ? null
                      : () => _handleNew(pair, isSettlement: true),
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
              currency: widget.currency,
              timeZone: timeZone,
            )
          else
            _Balance(
              balance: ledger.balanceOf(pair),
              name: name,
              note: !isActive
                  ? texts.ledgerFinalBalance
                  : pair.currency == ledger.settings.primaryCurrency
                  ? texts.ledgerNotInCanSpend
                  : texts.ledgerSecond,
              isEmpty: records.isEmpty,
              showsCode: ledger.showsCode(pair.currency),
            ),
          if (!isActive) broken,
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
                        pair.currency,
                        name: name,
                        balanceAfter: balanceAfter(
                          records.sublist(index),
                          pair.currency,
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
    SharedRecord record,
    Currency currency, {
    required String name,
    required Money balanceAfter,
  }) {
    final texts = AppLocalizations.of(context);
    final now = ledger.shown.now;
    final title = recordText(context, name, record, currency);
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
      end: claimText(context, claimOfRecord(record, currency)),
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
    required this.note,
    required this.isEmpty,
    required this.showsCode,
  });

  final Money balance;
  final String name;
  final String note;

  /// Nothing was recorded yet.
  final bool isEmpty;
  final bool showsCode;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);
        final textTheme = Theme.of(context).textTheme;
        final label = isEmpty
            ? texts.ledgerBalance
            : balance.minor == 0
            ? texts.debtSettled
            : balance.isNegative
            ? texts.debtNamedByMe(name)
            : texts.debtNamedToMe(name);

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                showsCode ? currencyLabel(label, balance.currency) : label,
                style: textTheme.bodyLarge,
              ),
              MainNumber(
                amount: Money(balance.minor.abs(), balance.currency),
                style: textTheme.displayMedium,
              ),
              Text(note, style: textTheme.bodyMedium),
            ],
          ),
        );
      },
    ),
  );
}
