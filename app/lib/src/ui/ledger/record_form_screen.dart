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
import '../card_columns.dart';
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

/// How far a record can be from a transaction to be its money without a question,
/// in days.
const _maxDaysApart = 3;

/// The same for a record with exactly the amount of the transaction: a bank can
/// show it days later.
const _maxDaysApartSameAmount = 14;

/// How much the amounts can differ then, for example by a fee, in percent of the
/// record. The same as of a planned payment (UC-4).
const _maxPercentApart = 5;

/// So many of the other records are shown with every "Show more".
const _pageSize = 20;

/// Of an edit, each is sent by itself.
enum _Field { amount, date, payer, shares, whatFor, isOtherCurrency }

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

  /// Of the ledger.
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

  /// Null until the form is shown. Null in it: nothing says who gives the money.
  ({Payer? value})? _payer;

  /// Null: today.
  late LocalDate? _day = widget.record?.date ?? widget.entry?.day;

  /// Null until another one is chosen. Null in it: none of these, `isOther` says
  /// whether it is one in another currency.
  ({Account? account, bool isOther})? _account;

  /// The record that the transaction is linked to, or null in it for a new one.
  /// Null until it is chosen.
  ({String? id})? _there;

  /// How many of the records that are not near are shown.
  var _farCount = 0;

  /// What the form was drawn from when the command was sent: the new data can
  /// come before the answer.
  LedgerData? _sent;

  /// A change of this user can be the answer that was lost.
  var _wasSent = false;

  /// What the command that was sent last has changed.
  var _sentFields = const <_Field>{};

  /// The server can have what was typed here before, or what the other one has
  /// said since, so the old values are changes too.
  final _unconfirmed = <_Field>{};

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

  void _handleMore() => setState(() => _farCount += _pageSize);

  /// It can be the money of the transaction without a question about others.
  static bool _isNear(AssignSubject subject, SharedRecord record) {
    final days = _daysApart(subject, record);
    final difference = (record.minor - subject.amount.minor).abs();

    return difference == 0 && days <= _maxDaysApartSameAmount ||
        days <= _maxDaysApart &&
            difference * 100 <= record.minor * _maxPercentApart;
  }

  static int _daysApart(AssignSubject subject, SharedRecord record) =>
      record.date.daysUntil(subject.transaction.occurredOn).abs();

  /// The one that is linked already, else one with the same amount and about the
  /// same day: nothing says that another one is the same money.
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
                _daysApart(subject, record) <= _maxDaysApart,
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
          : _buildForm(
              context,
              _sent ?? live,
              off: live.offFor(widget.currency),
            );
    },
  );

  Widget _buildForm(
    BuildContext context,
    LedgerData ledger, {
    // See `LedgerData.offFor`.
    required Module? off,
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
    final active = ledger.activeIn(currency);
    final asksPair = subject != null || entry != null;
    if (asksPair && active.length == 1) _pairId ??= active.single.id;

    final pair = _pairId == null ? null : ledger.pair(_pairId!);
    final name = pair == null ? null : partnerText(texts, pair);
    final isBroken = _pairId != null && pair?.status != PairStatus.active;
    final balance = pair == null ? Money(0, currency) : ledger.balanceOf(pair);
    // What is shown does not change with the data that come later.
    final (value: payer) = _payer ??= (
      value:
          _fixedPayer ??
          record?.payer ??
          (!isSettlement || balance.isNegative
              ? Payer.me
              : balance.minor == 0
              ? null
              : Payer.partner),
    );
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

    final now = record == null ? null : ledger.record(record.id);
    final isDeleted = record != null && (now == null || now.isDeleted);
    final changedMeanwhile = now == null || name == null
        ? const <String>[]
        : _changedMeanwhile(
            context,
            ledger,
            record!,
            now,
            name: name,
            today: today,
          );
    final own = record == null ? null : ledger.transactionOf(record.id);

    final candidates = subject == null
        ? const <SharedRecord>[]
        : ledger.candidatesFor(
            subject.transaction,
            currency,
            isSettlement: isSettlement,
          );
    final fitting = subject == null ? null : _fitting(subject, candidates);
    final hasNear =
        subject != null && candidates.any((one) => _isNear(subject, one));
    // One that comes later does not take the place of what is typed.
    if (!hasNear || fitting != null) _there ??= (id: fitting?.id);

    final isThereAsked = _there == null;
    final thereId = _there?.id;
    final there = candidates
        .where((record) => record.id == thereId)
        .firstOrNull;
    final isThereGone = there == null && thereId != null;
    final near = [
      for (final one in candidates)
        if (one.id == thereId || _isNear(subject!, one)) one,
    ];
    final far = [
      for (final one in candidates)
        if (!near.contains(one)) one,
    ];
    final isNew = !isThereAsked && thereId == null;

    final accounts = [
      for (final account in shown.accounts)
        if (ledger.settings.currencyOf(account) == currency) account,
    ];
    final isSecond = currency != ledger.settings.primaryCurrency;
    final hasAccount =
        subject == null &&
        record == null &&
        (isSettlement ? payer != null : payer == Payer.me);
    final account = !hasAccount
        ? null
        : switch (_account) {
            (:final account, isOther: _) => account,
            null =>
              entry?.account ??
                  accounts
                      .where((one) => one.type == AccountType.everyday)
                      .firstOrNull ??
                  accounts.firstOrNull,
          };
    final isAccountGone =
        account != null && accounts.every((one) => one.id != account.id);

    bool isKept(_Field field, bool isSame) =>
        isSame && !_unconfirmed.contains(field);
    final changedPayer =
        record == null || isKept(_Field.payer, payer == record.payer)
        ? null
        : payer;
    // Of what is not changed here the other one can have changed something.
    final savedPayer = changedPayer ?? now?.payer ?? payer;

    final wasOther = now?.isOtherCurrency ?? false;
    final isOther = _account?.isOther ?? wasOther;
    final canBeOther = record == null
        ? hasAccount
        : !ledger.hasTransaction(record.id) &&
              (isSettlement || savedPayer == Payer.me);
    final hasOther =
        canBeOther &&
        // It can be taken off also when the module is off meanwhile.
        (ledger.settings.hasSecondCurrency || isOther || wasOther);
    // The server can still have the choice from before the other one became the
    // payer, and does not say it: it would count again. The module can be off
    // since then, the currency stays.
    final mayBeOther =
        !isSettlement &&
        changedPayer == Payer.me &&
        ledger.settings.secondCurrency != null;

    final changes = record == null
        ? null
        : (
            amount: isKept(_Field.amount, amount?.minor == record.minor)
                ? null
                : amount,
            date: isKept(_Field.date, day == record.date) ? null : day,
            payer: changedPayer,
            shares: isKept(_Field.shares, _isSameShares(shares, record.shares))
                ? null
                : shares,
            whatFor: isKept(_Field.whatFor, whatFor == (record.whatFor ?? ''))
                ? null
                : whatFor,
            isOtherCurrency:
                !canBeOther ||
                    isKept(
                      _Field.isOtherCurrency,
                      isOther == wasOther && !mayBeOther,
                    )
                ? null
                : isOther,
          );
    // The other one does not see that.
    final isOnlyOther =
        changes ==
        (
          amount: null,
          date: null,
          payer: null,
          shares: null,
          whatFor: null,
          isOtherCurrency: isOther,
        );
    final isUnchanged =
        changes ==
            (
              amount: null,
              date: null,
              payer: null,
              shares: null,
              whatFor: null,
              isOtherCurrency: null,
            ) ||
        there != null && there.id == subject!.purpose?.sharedRecordId;

    final savedAmount = changes == null || changes.amount != null || now == null
        ? amount
        : Money(now.minor, currency);
    final savedShares = changes == null
        ? shares
        : changes.shares ?? now?.shares ?? shares;
    final mismatch =
        hasAmount &&
            savedShares is AmountShares &&
            !isWhole(savedAmount!, savedShares)
        ? savedShares
        : null;

    final missing = isOffline
        ? texts.connectionNeeded
        : isThereGone
        ? texts.ledgerThereGone
        : isThereAsked
        ? texts.ledgerThereMissing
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
        : payer == null
        ? texts.ledgerWhoGaveMissing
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
    final before = ledger.linkedTo(subject?.purpose);
    final isBeforeKnown = before == null || before.follows != null;
    final replaced =
        now ??
        (before != null &&
                (before.follows ?? false) &&
                before.pair.id == pair?.id
            ? before.record
            : null);
    final without = replaced == null
        ? balance
        : balance - claimOfRecord(replaced, currency);
    final claim =
        !hasAmount || savedPayer == null || !isSettlement && shares == null
        ? null
        : claimOf(savedAmount!, savedPayer, savedShares);
    final settlementNotes = [
      // Without an account the everyday spending changes too.
      if (!hasAccount || account != null || isSecond || isOther)
        texts.ledgerSettlementNoteText,
      if (name != null) texts.ledgerPartnerSeesSettlement(name),
    ];
    final amountLabel = isSettlement && name != null && payer != null
        ? payerText(texts, name, payer, isSettlement: true)
        : texts.entryAmount;
    final showsCode = ledger.showsCode(currency);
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
                          isOtherCurrency: changes.isOtherCurrency,
                        )
                      : EditSharedExpense(
                          id,
                          expenseId: record!.id,
                          amount: changes.amount,
                          date: changes.date,
                          payer: changes.payer,
                          shares: changes.shares,
                          whatFor: changes.whatFor,
                          isOtherCurrency: changes.isOtherCurrency,
                        )
                : isSettlement
                ? RecordSettlement(
                    id,
                    pairId: pair!.id,
                    amount: amount!,
                    date: day,
                    payer: payer!,
                    transactionId: subject?.transaction.id,
                    accountId: account?.id,
                    expectStatus: expectStatus,
                    isOtherCurrency: hasOther && isOther ? true : null,
                  )
                : RecordSharedExpense(
                    id,
                    pairId: pair!.id,
                    amount: amount!,
                    date: day,
                    payer: payer!,
                    shares: shares!,
                    whatFor: whatFor.isEmpty ? null : whatFor,
                    transactionId: subject?.transaction.id,
                    accountId: account?.id,
                    expectStatus: expectStatus,
                    isOtherCurrency: hasOther && isOther ? true : null,
                  ),
      missing: off == null ? missing : ledgerOffText(texts, off),
      moduleOff: off == null ? null : [PairsOffBlock(data: data, module: off)],
      header: (_) => BackHeader(
        title: _title(texts),
        subtitle: off != null
            ? null
            : record != null
            ? '${isSettlement ? texts.ledgerSettlement : texts.ledgerExpense}, '
                  '${dayText(context, record.date, today: today)}'
            : widget.pairId != null && name != null
            ? ledgerWithText(texts, pair!)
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
      refusalNote: (_) => texts.ledgerRefused,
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
          _sentFields = {
            if (changes?.amount != null) _Field.amount,
            if (changes?.date != null) _Field.date,
            if (changes?.payer != null) _Field.payer,
            if (changes?.shares != null) _Field.shares,
            if (changes?.whatFor != null) _Field.whatFor,
            if (changes?.isOtherCurrency != null) _Field.isOtherCurrency,
          };
        });
        widget.onMayBeSaved?.call(true);
      },
      onFailed: ({required isUnconfirmed}) {
        // The fields of an edit are not locked then.
        if (!isUnconfirmed || record != null) setState(() => _sent = null);
        if (isUnconfirmed) _unconfirmed.addAll(_sentFields);
        widget.onMayBeSaved?.call(isUnconfirmed);
      },
      onDone: subject != null
          ? () => Navigator.of(context).pop(true)
          : () => closeWith(
              context,
              record == null ? texts.debtSaved : texts.assignSaved,
              true,
            ),
      builder: (errorOf, submit) => [
        if (isOffline) OfflineMark(shown: shown),
        if (isBroken && !asksPair)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.ledgerBroken,
              text: brokenText(texts, pair),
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
        else if (changedMeanwhile.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.ledgerChangedMeanwhile,
              text: [
                texts.ledgerNow(changedMeanwhile.join(', ')),
                texts.ledgerChangedMeanwhileText,
              ].join('\n'),
            ),
          ),
        CardGroup(
          children: [
            if (subject != null)
              SubjectBlock(subject: subject)
            else
              SunBlock(
                child: AmountField(
                  label: showsCode
                      ? currencyLabel(amountLabel, currency)
                      : amountLabel,
                  controller: amountField,
                  currency: currency,
                  isLarge: true,
                  autofocus: record == null && entry == null,
                  hint:
                      amount?.minor == record?.minor || changes?.amount == null
                      ? null
                      : texts.ledgerWas(
                          moneyText(context, Money(record!.minor, currency)),
                        ),
                  error: errorOf('amount'),
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            if (near.isNotEmpty || isThereGone || _farCount > 0)
              _There(
                ledger: ledger,
                candidates: [...near, ...far.take(_farCount)],
                chosen: there,
                isNew: isNew,
                currency: currency,
                today: today,
                onChanged: (id) => setState(() => _there = (id: id)),
                onMore: far.length > _farCount ? _handleMore : null,
              )
            else if (far.isNotEmpty)
              TextButton(
                onPressed: _handleMore,
                child: Text(texts.ledgerThereChoose),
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
          ],
        ),
        if (isNew) ...[
          CardGroup(
            children: [
              AppCard(
                child: CardFields(
                  children: [
                    if (asksPair)
                      ChipField(
                        label: texts.ledgerWithWhom,
                        error: isBroken ? texts.ledgerWhomGone : null,
                        chips: [
                          for (final one in active)
                            Chip(
                              label: breakableLogin(partnerText(texts, one)),
                              isName: true,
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
                            (Payer.partner, breakableLogin(name)),
                          ])
                            Chip(
                              label: label,
                              isName: one == Payer.partner,
                              isSelected: one == payer,
                              onTap: () =>
                                  setState(() => _payer = (value: one)),
                            ),
                        ],
                      ),
                    if (hasAccount || hasOther)
                      AccountChoice(
                        label: savedPayer == Payer.me
                            ? texts.debtFromAccount
                            : texts.debtToAccount,
                        // An edit does not record a transaction.
                        accounts: record == null ? accounts : const [],
                        value: account,
                        error: isAccountGone ? texts.entryAccountGone : null,
                        noneNote: isSecond
                            ? null
                            : _noneNote(
                                context,
                                savedPayer!,
                                claim,
                                name: name,
                              ),
                        other: !hasOther
                            ? null
                            : (
                                label: otherAccountText(texts, savedPayer!),
                                note: otherAccountNote(
                                  texts,
                                  savedPayer,
                                  currency,
                                  isSecond: isSecond,
                                ),
                                isChosen: isOther,
                                onChosen: () => setState(
                                  () =>
                                      _account = (account: null, isOther: true),
                                ),
                              ),
                        onChanged: (account) => setState(
                          () => _account = (account: account, isOther: false),
                        ),
                      ),
                    if (draft != null)
                      SharesField(
                        draft: draft,
                        name: name!,
                        currency: currency,
                        showsCode: showsCode,
                        amount: hasAmount ? amount : null,
                        payer: payer!,
                        onChanged: () => setState(() {
                          _isShared = true;
                          // Also the old ones, when the other one has others now.
                          if (now != null &&
                              !_isSameShares(now.shares, record!.shares)) {
                            _unconfirmed.add(_Field.shares);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              if (mismatch != null)
                SharesMismatch(shares: mismatch, amount: savedAmount!),
            ],
          ),
          if (name != null &&
              claim != null &&
              isBeforeKnown &&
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
              text: settlementNotes.isEmpty ? null : settlementNotes.join(' '),
            )
          else if (record == null && name != null)
            WarningBlock(
              tone: Tone.info,
              title: texts.ledgerPartnerSeesExpense(name),
              text: texts.ledgerPartnerSeesNot,
            ),
          if (record != null &&
              name != null &&
              !isDeleted &&
              !isBroken &&
              !isOnlyOther)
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

  /// What the record has [now] and had not when it [was] opened, but not what
  /// was sent from here.
  List<String> _changedMeanwhile(
    BuildContext context,
    LedgerData ledger,
    SharedRecord was,
    SharedRecord now, {
    required String name,
    required LocalDate today,
  }) {
    final texts = AppLocalizations.of(context);
    final changes = ledger.changesOf(now.id);
    bool isOfOther(bool Function(SharedFields became) hasIt) =>
        !_wasSent ||
        changes.where((change) => hasIt(change.became)).firstOrNull?.isOwn !=
            true;

    return [
      if (now.minor != was.minor && isOfOther((it) => it.amount != null))
        moneyText(context, Money(now.minor, widget.currency)),
      if (!_isSameShares(now.shares, was.shares) &&
          isOfOther((it) => it.shares != null))
        sharesText(context, now.shares!),
      if (now.payer != was.payer && isOfOther((it) => it.payer != null))
        payerText(texts, name, now.payer, isSettlement: now.isSettlement),
      if (now.date != was.date && isOfOther((it) => it.date != null))
        dayText(context, now.date, today: today),
      if (now.whatFor != was.whatFor && isOfOther((it) => it.whatFor != null))
        now.whatFor ?? texts.ledgerNowNoWhatFor,
    ];
  }

  static bool _isSameShares(ShareSpec? a, ShareSpec? b) =>
      jsonEncode(a?.toJson()) == jsonEncode(b?.toJson());

  /// What a record without an account does to the everyday spending: a [claim]
  /// above zero makes it smaller. Null: nothing.
  String? _noneNote(
    BuildContext context,
    Payer payer,
    Money? claim, {
    required String? name,
  }) {
    if (claim?.minor == 0) return null;

    final texts = AppLocalizations.of(context);
    final amount = claim == null
        ? null
        : moneyText(context, Money(claim.minor.abs(), claim.currency));

    return switch ((widget.isSettlement, payer)) {
      (false, _) when name == null => null,
      (false, _) =>
        amount == null
            ? texts.ledgerNoAccountShare(name!)
            : texts.ledgerNoAccountShareOf(amount, name!),
      (true, Payer.me) =>
        amount == null
            ? texts.ledgerNoAccountGave
            : texts.ledgerNoAccountGaveOf(amount),
      (true, Payer.partner) =>
        amount == null
            ? texts.ledgerNoAccountGot
            : texts.ledgerNoAccountGotOf(amount),
    };
  }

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

/// The records that the transaction can be the money of, or a new one.
class _There extends StatelessWidget {
  const _There({
    required this.ledger,
    required this.candidates,
    required this.chosen,
    required this.isNew,
    required this.currency,
    required this.today,
    required this.onChanged,
    required this.onMore,
  });

  final LedgerData ledger;
  final List<SharedRecord> candidates;
  final SharedRecord? chosen;
  final bool isNew;
  final Currency currency;
  final LocalDate today;

  /// The id. Null: a new one.
  final ValueChanged<String?> onChanged;

  /// Null: there are no others.
  final VoidCallback? onMore;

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
              note:
                  (ledger.isOwn(record.id)
                  ? texts.ledgerThereNoteOwn
                  : texts.ledgerThereNote)(
                    partnerText(texts, ledger.pair(record.pairId)!),
                    dayText(context, record.date, today: today),
                  ),
              hasMark: true,
              isSelected: record.id == chosen?.id,
              onTap: () => onChanged(record.id),
            ),
          ChoiceOption(
            label: texts.debtNew,
            note: null,
            hasMark: true,
            isSelected: isNew,
            onTap: () => onChanged(null),
          ),
          if (onMore != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onMore,
                child: Text(texts.ledgerThereMore),
              ),
            ),
        ],
      ),
    );
  }
}
