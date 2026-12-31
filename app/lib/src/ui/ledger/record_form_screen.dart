import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/pair.dart';
import '../../local/shared_record.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../assign/assign_parts.dart';
import '../assign/assign_subject.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../debts/account_choice.dart';
import '../debts/debt_form_screen.dart' show DebtEntry;
import '../done_message.dart';
import '../entry/closed_period.dart';
import '../feed/feed_notes.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../pairs/pair_text.dart';
import '../pairs/pairs_off_block.dart';
import '../plan/date_field.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'ledger_builder.dart';
import 'ledger_text.dart';
import 'shares_field.dart';

/// How far a record of the other one can be from a transaction to be its money
/// without a question, in days.
const _maxDaysApart = 3;

/// A shared expense or a settlement: a new one, the content of a [record], or
/// what a transaction was for. Closes with true when it is saved (UC-23).
class RecordFormScreen extends StatefulWidget {
  const RecordFormScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.isSettlement,
    this.pairId,
    this.record,
    this.subject,
    this.entry,
    this.onMayBeSaved,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final bool isSettlement;

  /// Null: it is asked, or it is that of the [record].
  final String? pairId;

  /// As it was when the form was opened: only what differs from it is sent.
  final SharedRecord? record;

  /// The transaction that is asked about.
  final AssignSubject? subject;
  final DebtEntry? entry;

  /// Whether it may have been saved, though the form does not say so.
  final ValueChanged<bool>? onMayBeSaved;

  @override
  State<RecordFormScreen> createState() => _RecordFormScreenState();
}

class _RecordFormScreenState extends State<RecordFormScreen> {
  late final _whatFor = TextEditingController(text: widget.record?.whatFor);

  /// Null until the form is shown.
  TextEditingController? _amount;

  /// Null until there is somebody to share with.
  SharesDraft? _draft;

  /// The shares are not the usual ones any more.
  late var _isShared = widget.record != null;
  late String? _pairId = widget.pairId ?? widget.record?.pairId;

  /// Null until the form is shown.
  Payer? _payer;

  /// Null: today.
  late LocalDate? _day = widget.record?.date ?? widget.entry?.day;

  /// Null until another one is chosen.
  ({Account? account})? _account;

  /// The record of the other one that the transaction is linked to, or null in
  /// it for a new record. Null until the form is shown.
  ({String? id})? _there;

  /// What the form was drawn from when the command was sent: the new data can
  /// come before the answer.
  LedgerData? _sent;

  /// A change of this user can be the answer that was lost.
  var _wasSent = false;

  /// Whose money it is, when the transaction says it.
  late final Payer? _fixedPayer = switch (widget) {
    RecordFormScreen(:final subject?) =>
      subject.isExpense ? Payer.me : Payer.partner,
    RecordFormScreen(:final entry?) => entry.isGiven ? Payer.me : Payer.partner,
    _ => null,
  };

  @override
  void dispose() {
    _whatFor.dispose();
    _amount?.dispose();
    _draft?.dispose();
    super.dispose();
  }

  void _handlePair(Pair pair) => setState(() {
    _pairId = pair.id;
    if (_isShared) return;

    _draft?.dispose();
    _draft = null;
  });

  /// The one that is linked already, else one with the same amount: nothing says
  /// that another one is the same money.
  static SharedRecord? _fitting(
    AssignSubject subject,
    List<SharedRecord> candidates,
  ) =>
      candidates
          .where((record) => record.id == subject.purpose?.sharedRecordId)
          .firstOrNull ??
      candidates
          .where(
            (record) =>
                record.minor == subject.amount.minor &&
                record.date.daysUntil(subject.transaction.occurredOn).abs() <=
                    _maxDaysApart,
          )
          .firstOrNull;

  String _title(AppLocalizations texts) => widget.record != null
      ? texts.debtEdit
      : widget.isSettlement
      ? texts.ledgerSettlement
      : texts.ledgerExpense;

  @override
  Widget build(BuildContext context) => LedgerDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, live) {
      final texts = AppLocalizations.of(context);

      return live == null
          ? ScreenLayout(
              header: BackHeader(title: _title(texts)),
              children: [AppCard(child: Text(texts.devicesLoading))],
            )
          : _buildForm(context, _sent ?? live, isOn: live.isOn);
    },
  );

  Widget _buildForm(
    BuildContext context,
    LedgerData ledger, {
    required bool isOn,
  }) {
    final texts = AppLocalizations.of(context);
    final RecordFormScreen(
      :data,
      :currency,
      :isSettlement,
      :record,
      :subject,
      :entry,
    ) = widget;
    final shown = ledger.shown;
    final today = dayOf(shown.now);
    final isOffline = shown.offlineSince != null;
    final active = ledger.active;
    final asksPair = subject != null || entry != null;
    if (asksPair && active.length == 1) _pairId ??= active.single.id;

    final pair = _pairId == null ? null : ledger.pair(_pairId!);
    final name = pair == null ? null : partnerText(texts, pair);
    final isBroken = _pairId != null && pair?.status != PairStatus.active;
    final balance = pair == null
        ? Money(0, currency)
        : ledger.balanceOf(pair.id, currency);
    // What is shown does not change with the data that come later.
    final payer = _payer ??=
        _fixedPayer ??
        record?.payer ??
        (!isSettlement || balance.isNegative ? Payer.me : Payer.partner);
    final amountField = _amount ??= TextEditingController(
      text: switch (record?.minor ??
          entry?.amount.minor ??
          (isSettlement ? balance.minor.abs() : 0)) {
        0 => null,
        final minor => moneyInputText(context, Money(minor, currency)),
      },
    );
    final draft = isSettlement || pair == null
        ? null
        : _draft ??= SharesDraft(context, record?.shares ?? pair.defaultShares);

    final amount =
        subject?.amount ?? AmountField.parse(amountField.text, currency);
    final hasAmount = amount != null && amount.minor > 0;
    final day = subject?.transaction.occurredOn ?? _day ?? today;
    final isFuture = day.compareTo(today) > 0;
    final whatFor = _whatFor.text.trim();
    final isLong = whatFor.length > maxReasonLength;
    final shares = draft?.read(currency);
    final mismatch =
        hasAmount && shares is AmountShares && !isWhole(amount, shares)
        ? shares
        : null;

    final now = record == null ? null : ledger.record(record.id);
    final isDeleted = record != null && (now == null || now.isDeleted);
    final isChangedMeanwhile =
        now != null &&
        !_isSame(now, record!) &&
        !(_wasSent && ledger.changesOf(now.id).first.isOwn);
    final own = record == null ? null : ledger.transactionOf(record.id);

    final candidates = subject == null
        ? const <SharedRecord>[]
        : ledger.candidatesFor(subject.transaction, isSettlement: isSettlement);
    // One that comes later does not take the place of what is typed.
    final (id: thereId) = _there ??= (
      id: subject == null ? null : _fitting(subject, candidates)?.id,
    );
    final there = candidates
        .where((record) => record.id == thereId)
        .firstOrNull;
    final isThereGone = there == null && thereId != null;
    final isNew = there == null && !isThereGone;

    final accounts = [
      for (final account in shown.accounts)
        if (account.isPrimary) account,
    ];
    final hasAccount =
        subject == null &&
        record == null &&
        (isSettlement || payer == Payer.me);
    final account = !hasAccount
        ? null
        : switch (_account) {
            (:final account) => account,
            null =>
              entry?.account ??
                  accounts
                      .where((one) => one.type == AccountType.everyday)
                      .firstOrNull ??
                  accounts.firstOrNull,
          };
    final isAccountGone =
        account != null && accounts.every((one) => one.id != account.id);

    final changes = record == null
        ? null
        : (
            amount: amount?.minor == record.minor ? null : amount,
            date: day == record.date ? null : day,
            payer: payer == record.payer ? null : payer,
            shares: _isSameShares(shares, record.shares) ? null : shares,
            whatFor: whatFor == (record.whatFor ?? '') ? null : whatFor,
          );
    final isUnchanged =
        changes ==
            (
              amount: null,
              date: null,
              payer: null,
              shares: null,
              whatFor: null,
            ) ||
        there != null && there.id == subject!.purpose?.sharedRecordId;

    final missing = isOffline
        ? texts.connectionNeeded
        : isThereGone
        ? texts.ledgerThereGone
        : isUnchanged && !isBroken && !isDeleted
        ? texts.planUnchanged
        : there != null
        ? null
        : isBroken
        ? texts.ledgerWhomGone
        : isDeleted
        ? texts.ledgerRecordDeleted
        : !hasAmount
        ? texts.thresholdMissing
        : pair == null
        ? texts.ledgerWhomMissing
        : isLong
        ? texts.ledgerWhatForLong
        : isFuture
        ? texts.debtFutureMissing
        : isAccountGone
        ? texts.entryAccountMissing
        : isSettlement
        ? null
        : shares == null
        ? draft!.kind == SharesKind.percent
              ? texts.ledgerPercentMissing
              : texts.ledgerSharesMissing
        : mismatch != null
        ? texts.sharesMismatch
        : null;

    // What goes when this is saved: the record itself, or what the transaction was
    // recorded as before.
    final replaced =
        now ??
        switch (ledger.linkedTo(subject?.purpose)) {
          (:final record, pair: Pair(:final id), follows: true, balance: _)
              when id == pair?.id =>
            record,
          _ => null,
        };
    final without = replaced == null
        ? balance
        : balance - claimOfRecord(replaced, currency);
    // Of what is not changed here the other one can have changed something.
    final claim = !hasAmount || !isSettlement && shares == null
        ? null
        : claimOf(
            changes == null || changes.amount != null || now == null
                ? amount
                : Money(now.minor, currency),
            changes == null ? payer : changes.payer ?? now?.payer ?? payer,
            changes == null ? shares : changes.shares ?? now?.shares ?? shares,
          );
    final expectStatus = subject?.itemId == null
        ? null
        : ExpectedStatus.waiting;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => there != null
                ? Assign(
                    id,
                    transactionId: subject!.transaction.id,
                    assignment: there.purpose,
                    expectStatus: expectStatus,
                  )
                : changes != null
                ? isSettlement
                      ? EditSettlement(
                          id,
                          settlementId: record!.id,
                          amount: changes.amount,
                          date: changes.date,
                          payer: changes.payer,
                        )
                      : EditSharedExpense(
                          id,
                          expenseId: record!.id,
                          amount: changes.amount,
                          date: changes.date,
                          payer: changes.payer,
                          shares: changes.shares,
                          whatFor: changes.whatFor,
                        )
                : isSettlement
                ? RecordSettlement(
                    id,
                    pairId: pair!.id,
                    amount: amount!,
                    date: day,
                    payer: payer,
                    transactionId: subject?.transaction.id,
                    accountId: account?.id,
                    expectStatus: expectStatus,
                  )
                : RecordSharedExpense(
                    id,
                    pairId: pair!.id,
                    amount: amount!,
                    date: day,
                    payer: payer,
                    shares: shares!,
                    whatFor: whatFor.isEmpty ? null : whatFor,
                    transactionId: subject?.transaction.id,
                    accountId: account?.id,
                    expectStatus: expectStatus,
                  ),
      missing: isOn ? missing : texts.moduleOff(texts.sharedExpenses),
      moduleOff: isOn ? null : [PairsOffBlock(data: data)],
      header: (_) => BackHeader(
        title: _title(texts),
        subtitle: !isOn
            ? null
            : record != null
            ? '${isSettlement ? texts.ledgerSettlement : texts.ledgerExpense}, '
                  '${dayText(context, record.date, today: today)}'
            : widget.pairId != null && name != null
            ? texts.ledgerWith(name)
            : null,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: record != null
          ? texts.save
          : there != null
          ? texts.ledgerLink
          : isSettlement
          ? texts.ledgerRecordSettlement
          : texts.debtRecordAction,
      runningLabel: texts.saving,
      // The one of a transaction has no field here.
      fieldErrors: {if (subject == null) 'amount': texts.amountRefused},
      finalRefusal: (error) => _refusal(texts, error),
      unconfirmedText: record == null ? texts.splitUnconfirmed : null,
      unconfirmedLeave: record != null
          ? null
          : (_) => LeaveFormScreen(
              warning: texts.debtLeaveWarning,
              text: texts.ledgerLeaveText,
            ),
      onSubmit: () {
        setState(() {
          _sent = ledger;
          _wasSent = true;
        });
        widget.onMayBeSaved?.call(true);
      },
      onFailed: ({required isUnconfirmed}) {
        // The fields of an edit are not locked then.
        if (!isUnconfirmed || record != null) setState(() => _sent = null);
        widget.onMayBeSaved?.call(isUnconfirmed);
      },
      onDone: subject != null
          ? () => Navigator.of(context).pop(true)
          : () => closeWith(context, texts.debtSaved, true),
      builder: (errorOf, submit) => [
        if (isOffline) OfflineMark(shown: shown),
        if (isBroken && !asksPair)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.ledgerBroken,
              text: texts.ledgerBrokenText,
            ),
          )
        else if (isDeleted)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.ledgerRecordDeleted,
              text: texts.ledgerRecordDeletedText,
            ),
          )
        else if (isChangedMeanwhile)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.ledgerChangedMeanwhile,
              text: texts.ledgerChangedMeanwhileText,
            ),
          ),
        if (subject != null)
          SubjectBlock(subject: subject)
        else
          SunBlock(
            child: AmountField(
              label: isSettlement && name != null
                  ? payerText(texts, name, payer, isSettlement: true)
                  : texts.entryAmount,
              controller: amountField,
              currency: currency,
              isLarge: true,
              autofocus: record == null && entry == null,
              hint: changes?.amount == null
                  ? null
                  : texts.ledgerWas(
                      moneyText(context, Money(record!.minor, currency)),
                    ),
              error: errorOf('amount'),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
            ),
          ),
        if (candidates.isNotEmpty || isThereGone)
          _There(
            ledger: ledger,
            candidates: candidates,
            chosen: there,
            isNew: isNew,
            currency: currency,
            today: today,
            onChanged: (id) => setState(() => _there = (id: id)),
          ),
        if (there != null && there.minor != subject!.amount.minor)
          WarningBlock(
            tone: Tone.info,
            title: texts.ledgerDiffer(
              moneyText(context, subject.amount),
              moneyText(context, Money(there.minor, currency)),
            ),
            text: texts.ledgerDifferText,
          ),
        if (isNew) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                if (asksPair)
                  ChipField(
                    label: texts.ledgerWithWhom,
                    error: isBroken ? texts.ledgerWhomGone : null,
                    chips: [
                      for (final one in active)
                        Chip(
                          label: partnerText(texts, one),
                          isSelected: one.id == _pairId,
                          onTap: () => _handlePair(one),
                        ),
                    ],
                  ),
                if (!isSettlement)
                  LabeledField(
                    label: texts.ledgerWhatFor,
                    controller: _whatFor,
                    error: isLong ? texts.ledgerWhatForLong : null,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => submit(),
                  ),
                if (subject == null)
                  DateField(
                    label: texts.entryWhen,
                    value: day,
                    today: today,
                    error: isFuture ? texts.debtFuture : null,
                    onChanged: (day) => setState(() => _day = day),
                  ),
                if (_fixedPayer == null && name != null)
                  ChipField(
                    label: isSettlement
                        ? texts.ledgerWhoGave
                        : texts.ledgerWhoPaid,
                    chips: [
                      for (final (one, label) in [
                        (Payer.me, texts.ledgerYou),
                        (Payer.partner, name),
                      ])
                        Chip(
                          label: label,
                          isSelected: one == payer,
                          onTap: () => setState(() => _payer = one),
                        ),
                    ],
                  ),
                if (hasAccount)
                  AccountChoice(
                    label: payer == Payer.me
                        ? texts.debtFromAccount
                        : texts.debtToAccount,
                    accounts: accounts,
                    value: account,
                    error: isAccountGone ? texts.entryAccountGone : null,
                    onChanged: (account) =>
                        setState(() => _account = (account: account)),
                  ),
                if (draft != null)
                  SharesField(
                    draft: draft,
                    name: name!,
                    currency: currency,
                    amount: hasAmount ? amount : null,
                    payer: payer,
                    onChanged: () => setState(() => _isShared = true),
                  ),
              ],
            ),
          ),
          if (mismatch != null)
            SharesMismatch(shares: mismatch, amount: amount!),
          if (name != null &&
              claim != null &&
              without + claim != balance &&
              !isDeleted &&
              !isBroken &&
              shown.feed != null)
            AppCard(
              child: LedgerChange(
                name: name,
                was: balance,
                becomes: without + claim,
                isSettlement: isSettlement,
              ),
            ),
          if (isSettlement && record == null)
            WarningBlock(
              tone: Tone.info,
              title: texts.ledgerSettlementNote,
              text: texts.ledgerSettlementNoteText,
            ),
          if (record != null && name != null && !isDeleted && !isBroken)
            WarningBlock(
              tone: Tone.info,
              title: texts.ledgerPartnerSees(name),
              text: [
                texts.ledgerHistoryKeeps,
                if (own != null && changes!.payer != null)
                  texts.ledgerPayerDetaches
                else if (own != null &&
                    (changes!.amount != null || changes.date != null))
                  texts.ledgerTransactionStays(
                    moneyText(context, Money(own.minor.abs(), currency)),
                  ),
              ].join(' '),
            ),
          if (record == null && isInClosedPeriod(shown.feed, day))
            const ClosedPeriodNote(),
        ],
      ],
    );
  }

  static bool _isSame(SharedRecord a, SharedRecord b) =>
      a.minor == b.minor &&
      a.date == b.date &&
      a.payer == b.payer &&
      a.whatFor == b.whatFor &&
      _isSameShares(a.shares, b.shares);

  static bool _isSameShares(ShareSpec? a, ShareSpec? b) =>
      jsonEncode(a?.toJson()) == jsonEncode(b?.toJson());

  Widget? _refusal(AppLocalizations texts, DomainError error) =>
      switch (error.code) {
        DomainErrorCode.invalidPayload
            when widget.subject == null &&
                '${error.params['field']}'.startsWith('payload.amount') =>
          null,
        DomainErrorCode.notFound || DomainErrorCode.invalidPayload => Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.bad,
            title: texts.ledgerRefused,
            text: texts.ledgerRefusedText,
          ),
        ),
        _ => null,
      };
}

/// The records of the others that the transaction can be the money of, or a new
/// one.
class _There extends StatelessWidget {
  const _There({
    required this.ledger,
    required this.candidates,
    required this.chosen,
    required this.isNew,
    required this.currency,
    required this.today,
    required this.onChanged,
  });

  final LedgerData ledger;
  final List<SharedRecord> candidates;
  final SharedRecord? chosen;
  final bool isNew;
  final Currency currency;
  final LocalDate today;

  /// The id. Null: a new one.
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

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
              child: Text(
                texts.ledgerThere,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          for (final record in candidates)
            ChoiceOption(
              label:
                  '${recordName(texts, record)}, '
                  '${moneyText(context, Money(record.minor, currency))}',
              note: texts.ledgerThereNote(
                partnerText(texts, ledger.pair(record.pairId)!),
                dayText(context, record.date, today: today),
              ),
              isSelected: record.id == chosen?.id,
              onTap: () => onChanged(record.id),
            ),
          ChoiceOption(
            label: texts.debtNew,
            note: null,
            isSelected: isNew,
            onTap: () => onChanged(null),
          ),
        ],
      ),
    );
  }
}
