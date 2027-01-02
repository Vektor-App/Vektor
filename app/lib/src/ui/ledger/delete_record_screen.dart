import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../../local/shared_record.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../pairs/pair_text.dart';
import '../pairs/pairs_off_block.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'ledger_builder.dart';
import 'ledger_text.dart';

/// Asks before a [record] of a shared ledger is deleted, with what becomes of
/// the balance and of the transaction of the user. Closes with true.
class DeleteRecordScreen extends StatefulWidget {
  const DeleteRecordScreen({
    required this.data,
    required this.timeZone,
    required this.record,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final SharedRecord record;

  @override
  State<DeleteRecordScreen> createState() => _DeleteRecordScreenState();
}

class _DeleteRecordScreenState extends State<DeleteRecordScreen> {
  /// What the screen has shown when the command was sent: the new data can come
  /// before the answer.
  LedgerData? _sent;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.reviewItems,
      builder: (_, items) => LedgerDataBuilder(
        data: widget.data,
        timeZone: widget.timeZone,
        builder: (context, live) => switch ((settings.data, items.data, live)) {
          (final settings?, final items?, final live?) => _build(
            context,
            _sent ?? live,
            settings,
            off: live.offFor(
              live.pair(widget.record.pairId)?.currency ??
                  settings.primaryCurrency!,
            ),
            asked: {for (final item in items) item.transactionId},
          ),
          _ => ScreenLayout(
            header: BackHeader(
              title: AppLocalizations.of(context).debtDeleteTitle,
            ),
            children: [
              AppCard(child: Text(AppLocalizations.of(context).devicesLoading)),
            ],
          ),
        },
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    LedgerData ledger,
    Settings settings, {
    // See `LedgerData.offFor`.
    required Module? off,
    // The transactions that are or were in the review.
    required Set<String> asked,
  }) {
    final texts = AppLocalizations.of(context);
    final data = widget.data;
    final shown = ledger.shown;
    // The other one can have changed it.
    final record = ledger.record(widget.record.id) ?? widget.record;
    final pair = ledger.pair(record.pairId);
    final currency = pair?.currency ?? settings.primaryCurrency!;
    final name = pair == null ? null : partnerText(texts, pair);
    final isActive = pair?.status == PairStatus.active;
    final own = ledger.transactionOf(record.id);
    final isOffline = shown.offlineSince != null;
    final threshold = settings.thresholdIn(currency);
    // It waits again when it is large or was decided there, whatever its amount.
    final waits =
        own != null &&
        (threshold != null && own.minor.abs() >= threshold.minor ||
            asked.contains(own.id));
    final missing = isOffline
        ? texts.connectionNeeded
        : !isActive
        ? texts.ledgerWhomGone
        : record.isDeleted
        ? texts.ledgerRecordDeleted
        : null;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => record.isSettlement
                ? DeleteSettlement(id, settlementId: record.id)
                : DeleteSharedExpense(id, expenseId: record.id),
      missing: off == null ? missing : ledgerOffText(texts, off),
      moduleOff: off == null ? null : [PairsOffBlock(data: data, module: off)],
      header: (_) => BackHeader(
        title: texts.debtDeleteTitle,
        subtitle: off != null
            ? null
            : [
                recordName(texts, record),
                (ledger.showsCode(currency) ? moneyCodeText : moneyText)(
                  context,
                  Money(record.minor, currency),
                ),
                dayText(context, record.date, today: dayOf(shown.now)),
              ].join(', '),
      ),
      label: texts.deleteAction,
      runningLabel: texts.deleteRunning,
      isDestructive: true,
      onSubmit: () => setState(() => _sent = ledger),
      onFailed: ({required isUnconfirmed}) {
        if (!isUnconfirmed) setState(() => _sent = null);
      },
      onDone: () => Navigator.of(context).pop(true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        if (isOffline) OfflineMark(shown: shown),
        if (!isActive)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.ledgerBroken,
              text: brokenText(texts, pair),
            ),
          )
        else if (record.isDeleted)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.ledgerRecordDeleted,
              text: texts.ledgerRecordDeletedText,
            ),
          )
        else
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                if (pair != null && shown.feed != null)
                  if (ledger.balanceOf(pair) case final balance)
                    LedgerChange(
                      name: partnerText(texts, pair),
                      was: balance,
                      becomes: balance - claimOfRecord(record, currency),
                    ),
                Text(texts.transactionDeleteText),
                if (name != null) Text(texts.ledgerDeleteSeen(name)),
                Text(
                  own == null
                      ? texts.ledgerDeleteNoTransaction
                      : waits
                      ? texts.debtDeleteReview
                      : own.minor < 0
                      ? texts.debtDeleteEveryday
                      : texts.debtDeleteIncome,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
