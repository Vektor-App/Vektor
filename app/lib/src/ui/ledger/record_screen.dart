import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/shared_record.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../done_message.dart';
import '../entry.dart';
import '../entry/moment_field.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../history/history_road.dart';
import '../history/transaction_screen.dart';
import '../history/transaction_text.dart';
import '../money_text.dart';
import '../pairs/pair_text.dart';
import '../pairs/pairs_off_block.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'delete_record_screen.dart';
import 'ledger_builder.dart';
import 'ledger_text.dart';
import 'record_form_screen.dart';
import 'shares_field.dart';

/// One shared expense or settlement, and who has changed what in it (UC-23).
class RecordScreen extends StatelessWidget {
  const RecordScreen({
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

  void _handleEdit(
    BuildContext context,
    SharedRecord record,
    Currency currency,
  ) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RecordFormScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        isSettlement: record.isSettlement,
        record: record,
      ),
    ),
  );

  Future<void> _handleDelete(BuildContext context, SharedRecord record) async {
    final isDeleted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            DeleteRecordScreen(data: data, timeZone: timeZone, record: record),
      ),
    );

    if (isDeleted == true && context.mounted) {
      closeWith(context, AppLocalizations.of(context).debtDeleted);
    }
  }

  @override
  Widget build(BuildContext context) => LedgerBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, ledger) {
      final texts = AppLocalizations.of(context);
      final record = ledger?.record(id);
      final pair = record == null ? null : ledger!.pair(record.pairId);

      if (ledger == null || record == null || pair == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.ledgerText),
          children: [
            if (ledger == null)
              AppCard(child: Text(texts.devicesLoading))
            else
              WarningBlock(tone: Tone.info, title: texts.ledgerRecordGone),
          ],
        );
      }

      if (ledger.offFor(pair.currency) case final off?) {
        return ScreenLayout(
          header: BackHeader(title: partnerText(texts, pair)),
          children: [PairsOffBlock(data: data, module: off)],
        );
      }

      final shown = ledger.shown;
      final currency = pair.currency;
      final today = dayOf(shown.now);
      final name = partnerText(texts, pair);
      final isActive = pair.status == PairStatus.active;
      final isOffline = shown.offlineSince != null;
      final canChange = isActive && !record.isDeleted;
      final own = ledger.transactionOf(id);
      final scheme = Theme.of(context).colorScheme;

      return ScreenLayout(
        header: BackHeader(
          title: recordName(texts, record),
          subtitle: [
            record.isSettlement || pair.partner == null
                ? ledgerWithText(texts, pair)
                : texts.ledgerSharedWith(name),
            dayText(context, record.date, today: today),
          ].join(', '),
        ),
        actions: [
          if (canChange) ...[
            SecondaryButton(
              label: texts.transactionEdit,
              onPressed: isOffline
                  ? null
                  : () => _handleEdit(context, record, currency),
            ),
            TextButton(
              onPressed: isOffline
                  ? null
                  : () => _handleDelete(context, record),
              style: controlStyle(scheme, content: scheme.error),
              child: Text(texts.deleteAction),
            ),
            if (isOffline) ButtonNote(texts.connectionNeeded),
          ],
        ],
        children: [
          if (isOffline) OfflineMark(shown: shown),
          if (record.isDeleted)
            WarningBlock(
              tone: Tone.info,
              title: texts.ledgerRecordDeleted,
              text: texts.ledgerRecordDeletedText,
            )
          else if (!isActive)
            WarningBlock(
              tone: Tone.info,
              title: texts.ledgerBroken,
              text: brokenText(texts, pair),
            ),
          _Amount(
            record: record,
            name: name,
            currency: currency,
            showsCode: ledger.showsCode(currency),
            balanceAfter: _balanceAfter(ledger, record, currency),
          ),
          if (record.shares case final shares?)
            _Shares(
              amount: Money(record.minor, currency),
              shares: shares,
              payer: record.payer,
              name: name,
            ),
          if (own != null)
            AppCard(
              hasRows: true,
              child: Entry(
                title: texts.ledgerYourTransaction,
                text: [
                  transactionName(texts, own),
                  transactionMomentText(context, own, shown.now, timeZone),
                ].join(', '),
                value: moneyText(context, Money(own.minor, currency)),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TransactionScreen(
                      data: data,
                      currency: this.currency,
                      timeZone: timeZone,
                      id: own.id,
                    ),
                  ),
                ),
              ),
            ),
          if (record.isOtherCurrency)
            WarningBlock(
              tone: Tone.info,
              title: otherAccountText(texts, record.payer),
              text: otherAccountNote(
                texts,
                record.payer,
                currency,
                isSecond: currency != ledger.settings.primaryCurrency,
              ),
            )
          else if (ledger.isFree(record))
            WarningBlock(
              tone: Tone.info,
              title: texts.ledgerNoTransaction,
              text: texts.ledgerLinkHow(
                record.isSettlement
                    ? texts.ledgerSettlement
                    : texts.ledgerExpense,
              ),
            ),
          CardGroup(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 10, top: AppSpace.inline),
                child: Semantics(
                  header: true,
                  child: WholeWords(
                    texts.transactionHistory,
                    style: Theme.of(context).textTheme.titleLarge!,
                  ),
                ),
              ),
              HistoryRoad(
                events: [
                  for (final change in ledger.changesOf(id))
                    ..._events(context, change, name: name, now: shown.now),
                ],
              ),
            ],
          ),
        ],
      );
    },
  );

  /// Of the days up to the [record], as the ledger is now.
  Money _balanceAfter(
    LedgerData ledger,
    SharedRecord record,
    Currency currency,
  ) {
    final records = ledger.recordsOf(record.pairId);
    final index = records.indexWhere((other) => other.id == record.id);

    return balanceAfter(records.sublist(index), currency);
  }

  /// One for each field, so that every change says what it was before.
  List<RoadEvent> _events(
    BuildContext context,
    SharedChange change, {
    required String name,
    required DateTime now,
  }) {
    final texts = AppLocalizations.of(context);
    final SharedChange(:was, :became) = change;
    final who = change.isOwn ? texts.ledgerYou : name;
    final at = inTimeZone(change.at, timeZone);
    final moment = dayOf(at) == dayOf(now)
        ? momentText(context, at, now)
        : dayAndTimeText(texts, at, now);
    final time = '$who, $moment';
    String money(Money? amount) =>
        amount == null ? '' : moneyText(context, amount);
    String day(LocalDate? date) =>
        date == null ? '' : dayText(context, date, today: dayOf(now));
    String payer(Payer? payer) => payer == Payer.me ? texts.ledgerYou : name;
    String shares(ShareSpec? shares) =>
        shares == null ? '' : sharesText(context, shares);

    if (was == null) {
      return [
        RoadEvent(
          title: texts.ledgerMade,
          time: time,
          value: money(became.amount),
        ),
      ];
    }

    return [
      if (became.isDeleted ?? false)
        RoadEvent(title: texts.debtDeleted, time: time, isMuted: true),
      if (became.amount != null)
        RoadEvent(
          title: texts.transactionAmountChanged,
          time: time,
          change: (was: money(was.amount), became: money(became.amount)),
        ),
      if (became.shares != null)
        RoadEvent(
          title: texts.ledgerSharesChanged,
          time: time,
          change: (was: shares(was.shares), became: shares(became.shares)),
        ),
      if (became.payer != null)
        RoadEvent(
          title: texts.ledgerPayerChanged,
          time: time,
          change: (was: payer(was.payer), became: payer(became.payer)),
        ),
      if (became.date != null)
        RoadEvent(
          title: texts.ledgerDayChanged,
          time: time,
          change: (was: day(was.date), became: day(became.date)),
        ),
      if (became.whatFor case (text: final text))
        RoadEvent(
          title: texts.ledgerWhatForChanged,
          time: time,
          change: (
            was: was.whatFor?.text ?? texts.ledgerNothingSaid,
            became: text ?? texts.ledgerNothingSaid,
          ),
        ),
    ];
  }
}

/// Who has paid how much, and what that has made.
class _Amount extends StatelessWidget {
  const _Amount({
    required this.record,
    required this.name,
    required this.currency,
    required this.showsCode,
    required this.balanceAfter,
  });

  final SharedRecord record;
  final String name;
  final Currency currency;
  final bool showsCode;
  final Money balanceAfter;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);
        final textTheme = Theme.of(context).textTheme;
        final claim = claimOfRecord(record, currency);
        final label = payerText(
          texts,
          name,
          record.payer,
          isSettlement: record.isSettlement,
        );

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                showsCode ? currencyLabel(label, currency) : label,
                style: textTheme.bodyLarge,
              ),
              MainNumber(
                amount: Money(record.minor, currency),
                style: textTheme.displayMedium,
              ),
              if (!record.isDeleted)
                Text(
                  !record.isSettlement
                      ? texts.ledgerOfIt(
                          ledgerBalanceText(context, name, claim),
                        )
                      : balanceAfter.minor == 0
                      ? texts.ledgerBalanceBecame(
                          moneyText(context, balanceAfter),
                        )
                      : balanceAfter.isNegative
                      ? texts.debtOppositeByMe(
                          name,
                          debtMoneyText(context, balanceAfter),
                        )
                      : texts.debtOppositeToMe(
                          name,
                          debtMoneyText(context, balanceAfter),
                        ),
                  style: textTheme.bodyMedium,
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _Shares extends StatelessWidget {
  const _Shares({
    required this.amount,
    required this.shares,
    required this.payer,
    required this.name,
  });

  final Money amount;
  final ShareSpec shares;
  final Payer payer;
  final String name;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge!;
    final parts = partsOf(amount, shares, payer);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          for (final (label, part) in [
            (texts.ledgerYourShare, parts.own),
            (texts.ledgerShareOf(name), parts.partner),
          ])
            AmountLine(
              label: label,
              amount: part,
              style: style,
              amountStyle: style.copyWith(fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}
