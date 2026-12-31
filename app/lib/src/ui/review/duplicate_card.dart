import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../debts/debt_text.dart';
import '../debts/debts_builder.dart';
import '../history/record_summary.dart';
import '../history/transaction_text.dart';
import '../ledger/ledger_builder.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'review_card.dart';

/// Two records that may be one transaction, and then what the user has said
/// (UC-18).
class DuplicateCard extends StatefulWidget {
  const DuplicateCard({
    required this.data,
    required this.pair,
    required this.amountAfter,
    required this.firstPurpose,
    required this.accounts,
    required this.currency,
    required this.now,
    required this.timeZone,
    required this.isOffline,
    required this.isLaterWaiting,
    required this.isLaterAwaited,
    required this.isLast,
    required this.onAnswer,
    required this.onOpen,
    this.debts,
    this.ledger,
    this.hasSecond = false,
    super.key,
  });

  final UserData data;
  final DuplicatePair pair;

  /// Of the one transaction, if they are one.
  final Money amountAfter;

  /// Also that of its transfer.
  final Assignment? firstPurpose;
  final List<Account> accounts;

  /// Of the account.
  final Currency currency;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;
  final bool isOffline;

  /// It has a card of its own now.
  final bool isLaterWaiting;

  /// It is the second one of another pair.
  final bool isLaterAwaited;

  /// The last action was about it.
  final bool isLast;

  /// The buttons will be gone.
  final VoidCallback onAnswer;

  /// Opens the page of the transaction with this id.
  final ValueChanged<String> onOpen;

  /// Null until they are read.
  final DebtsData? debts;

  /// Null until it is read.
  final LedgerData? ledger;

  /// The module of the second currency is on.
  final bool hasSecond;

  @override
  State<DuplicateCard> createState() => _DuplicateCardState();
}

class _DuplicateCardState extends State<DuplicateCard> with SingleAction {
  DuplicateDecision? _choice;

  void _send(DuplicateDecision choice, Command command) {
    widget.onAnswer();
    _choice = choice;
    start(() => widget.data.submit(command));
  }

  void _handleAnswer(DuplicateDecision choice) => _send(
    choice,
    ResolveDuplicate(
      widget.data.newCommandId(),
      reviewItemId: widget.pair.item.id,
      decision: choice,
    ),
  );

  void _handleSeparate() => _send(
    DuplicateDecision.different,
    Unmerge(widget.data.newCommandId(), transactionId: widget.pair.later.id),
  );

  @override
  Widget build(BuildContext context) =>
      buildAction(({required isRunning, required isEdited, required error}) {
        final texts = AppLocalizations.of(context);
        final isWaiting = widget.pair.item.isWaiting;
        final isMoved = error?.code == DomainErrorCode.splitMismatch;
        final moved = _amountOf(context, widget.pair.first.transaction);
        final block = error == null
            ? null
            : RefusalBlock(
                code: error.code,
                params: error.params,
                unavailableText: !isMoved
                    ? null
                    : isWaiting
                    ? texts.duplicateMoved(moved)
                    : texts.duplicateMovedApart(moved),
              );

        final refusal = !isMoved
            ? block
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpace.inline,
                children: [
                  ?block,
                  SecondaryButton(
                    label: texts.duplicateOpenFirst,
                    onPressed: () => widget.onOpen(widget.pair.first.id),
                  ),
                ],
              );

        return isWaiting
            ? _question(context, isRunning: isRunning, refusal: refusal)
            : _answer(context, isRunning: isRunning, refusal: refusal);
      });

  Widget _question(
    BuildContext context, {
    required bool isRunning,
    required Widget? refusal,
  }) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final DuplicateCard(:pair, :amountAfter, :firstPurpose) = widget;
    final (:item, :first, :later) = pair;
    final reason = reasonOf(pair);
    final amount = _amountOf(context, later.transaction);
    final stays = signedText(context, amountAfter, showsCode: _showsCode);
    final firstDebt = widget.debts?.linkedTo(first.id);
    final laterDebt = widget.debts?.linkedTo(later.id);
    final firstRecord = widget.debts?.recordOf(first.id);
    final laterRecord = widget.debts?.recordOf(later.id);
    // The record can be deleted while they wait.
    final laterShared = widget.ledger?.recordFor(item.purpose);
    final laterPurpose =
        item.purpose is Debt && laterRecord == null ||
            (laterShared?.record.isDeleted ?? false)
        ? null
        : item.purpose;
    final purpose = firstPurpose ?? laterPurpose;
    String kindOf(LinkedDebt debt) =>
        debtKindText(texts, debt.record.kind).toLowerCase();
    // The rule of `ResolveDuplicate`: the same debt is there once.
    final staysApart =
        laterRecord != null &&
        firstPurpose != null &&
        !(firstRecord?.counterpartyId == laterRecord.counterpartyId &&
            firstRecord?.kind == laterRecord.kind);

    final firstShared = widget.ledger?.recordFor(firstPurpose);
    // The same rule: one purchase or settlement is in one ledger once.
    final isSharedTwice =
        laterShared != null &&
        firstShared?.pair.id == laterShared.pair.id &&
        firstShared?.record.isSettlement == laterShared.record.isSettlement;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: WholeWords(
                  reason == DuplicateReason.hold
                      ? texts.duplicateHold
                      : texts.duplicateTitle,
                  style: textTheme.titleMedium!,
                ),
              ),
              Text(switch (reason) {
                DuplicateReason.hold => texts.duplicateWhyHold,
                DuplicateReason.unknown => texts.duplicateWhyUnknown,
                DuplicateReason.phones => texts.duplicateWhyPhones,
                DuplicateReason.statements => texts.duplicateWhyStatements,
                DuplicateReason.sources => texts.duplicateWhySources,
              }),
            ],
          ),
          _record(
            first.transaction,
            what: firstDebt != null
                ? texts.debtLinked(kindOf(firstDebt), firstDebt.person.name)
                : transactionKindText(
                        texts,
                        first.transaction,
                        purpose: firstPurpose,
                      ) ??
                      texts.transactionToReview,
            isCounted: true,
          ),
          _record(
            later.transaction,
            what: laterDebt != null
                ? texts.debtLinked(kindOf(laterDebt), laterDebt.person.name)
                : laterPurposeText(texts, later.transaction, laterPurpose),
            isCounted: false,
          ),
          Text(
            first.transaction.minor == later.transaction.minor &&
                    first.transaction.minor == amountAfter.minor
                ? texts.duplicateMergeSame
                : first.transaction.minor == amountAfter.minor
                ? texts.duplicateMergeKeeps(stays)
                : texts.duplicateMergeAmount(stays),
          ),
          Text(texts.duplicateMergeLater),
          // The rule of `ResolveDuplicate`: what was entered as everyday is.
          if (firstPurpose == null &&
              item.purpose == null &&
              first.transaction.isWaiting &&
              later.transaction.source == BalanceSource.manual &&
              later.transaction.kind == TransactionKind.everyday)
            Text(texts.duplicateMergeAnswers),
          if (purpose != null && purpose is! Everyday)
            Text(switch (firstDebt ??
                (firstPurpose == null ? laterDebt : null)) {
              null => texts.duplicatePurposeStays(
                purposeText(texts, first.transaction, purpose),
              ),
              final debt => texts.debtStays(kindOf(debt), debt.person.name),
            }),
          if (staysApart)
            Text(
              laterDebt == null
                  ? texts.debtOffStaysApart
                  : texts.debtStaysApart(
                      kindOf(laterDebt),
                      laterDebt.person.name,
                    ),
            ),
          if (laterShared != null &&
              laterPurpose != null &&
              firstPurpose != null)
            Text(switch (isSharedTwice &&
                    laterShared.pair.status == PairStatus.active
                ? later.transaction.isRecordAuthor
                : false) {
              true => texts.ledgerOneGoes,
              false => texts.ledgerStaysApart,
              null => texts.ledgerMayFollow,
            }),
          if (item.purpose is Exchange && firstPurpose != null)
            Text(
              widget.hasSecond
                  ? texts.duplicateExchangeApart
                  : texts.exchangeModuleOff,
            ),
          Text(texts.duplicateDifferentText),
          ?refusal,
          if (!widget.isOffline)
            Wrap(
              spacing: AppSpace.inline,
              runSpacing: AppSpace.inline,
              children: [
                FilledButton(
                  onPressed: isRunning
                      ? null
                      : () => _handleAnswer(DuplicateDecision.merge),
                  // As high as the other one.
                  style: FilledButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                  child: Text(
                    isRunning && _choice == DuplicateDecision.merge
                        ? texts.saving
                        : texts.duplicateMerge,
                    semanticsLabel: '${texts.duplicateMerge}, $amount',
                  ),
                ),
                SecondaryButton(
                  label: isRunning && _choice == DuplicateDecision.different
                      ? texts.saving
                      : texts.duplicateDifferent,
                  semanticsLabel: '${texts.duplicateDifferent}, $amount',
                  onPressed: isRunning
                      ? null
                      : () => _handleAnswer(DuplicateDecision.different),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _answer(
    BuildContext context, {
    required bool isRunning,
    required Widget? refusal,
  }) {
    final texts = AppLocalizations.of(context);
    final (item: _, :first, :later) = widget.pair;
    final isMerged = later.row.mergedInto != null;
    // A lost answer is here after all, or another device was first: then only a
    // refusal to take them apart is left to tell.
    final shownRefusal = isMerged && _choice == DuplicateDecision.different
        ? refusal
        : null;
    final isOther =
        !isRunning &&
        shownRefusal == null &&
        isMerged != (_choice == DuplicateDecision.merge);
    final amount = _amountOf(
      context,
      isMerged ? first.transaction : later.transaction,
    );
    final name = transactionName(texts, later.transaction);
    final moment = transactionMomentText(
      context,
      later.transaction,
      widget.now,
      widget.timeZone,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        ?shownRefusal,
        SeenWhole(
          hasMessage: widget.isLast,
          child: Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: isOther ? Tone.info : Tone.ok,
              title: isOther
                  ? texts.reviewDoneBefore(amount)
                  : isMerged
                  ? texts.duplicateMerged(amount)
                  : texts.duplicateKept(amount),
              text: isMerged
                  ? texts.duplicateMergedText
                  : widget.isLaterAwaited
                  ? texts.duplicateSecondWaits(name, moment)
                  : widget.isLaterWaiting
                  ? texts.duplicateKeptWaits
                  : texts.duplicateKeptText(name, moment),
              actions: [
                if (!isMerged)
                  for (final (label, id) in [
                    (texts.duplicateOpenFirst, first.id),
                    if (!widget.isLaterAwaited)
                      (texts.duplicateOpenSecond, later.id),
                  ])
                    TextButton(
                      onPressed: () => widget.onOpen(id),
                      child: Text(label, semanticsLabel: '$label, $amount'),
                    ),
                if (isMerged)
                  TextButton(
                    onPressed: isRunning || widget.isOffline
                        ? null
                        : _handleSeparate,
                    child: Text(
                      isRunning ? texts.saving : texts.duplicateSeparate,
                      semanticsLabel: '${texts.duplicateSeparate}, $amount',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _record(
    AccountTransaction transaction, {
    required String? what,
    required bool isCounted,
  }) => RecordSummary(
    transaction: transaction,
    amount: Money(transaction.minor, widget.currency),
    what: what,
    isHold: transaction.isHold,
    accounts: widget.accounts,
    now: widget.now,
    timeZone: widget.timeZone,
    isCounted: isCounted,
  );

  String _amountOf(BuildContext context, AccountTransaction transaction) =>
      signedText(
        context,
        Money(transaction.minor, widget.currency),
        showsCode: _showsCode,
      );

  /// In the second currency.
  bool get _showsCode => widget.accounts.any(
    (account) =>
        account.id == widget.pair.first.transaction.accountId &&
        !account.isPrimary,
  );
}
