import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../history/transaction_text.dart';
import '../pill.dart';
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
    required this.isLast,
    required this.onAnswer,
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

  /// The last action was about it.
  final bool isLast;

  /// The buttons will be gone.
  final VoidCallback onAnswer;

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
        final refusal = error == null
            ? null
            : RefusalBlock(
                code: error.code,
                unavailableText: error.code != DomainErrorCode.splitMismatch
                    ? null
                    : isWaiting
                    ? texts.duplicateMoved
                    : texts.duplicateMovedApart,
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
    final stays = signedText(context, amountAfter);
    final purpose = firstPurpose ?? item.purpose;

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
            context,
            first.transaction,
            what:
                transactionKindText(
                  texts,
                  first.transaction,
                  purpose: firstPurpose,
                ) ??
                texts.transactionToReview,
            isCounted: true,
          ),
          _record(
            context,
            later.transaction,
            // Of what the bank has sent nobody has said anything yet.
            what:
                item.purpose == null &&
                    later.transaction.source != BalanceSource.manual
                ? null
                : transactionKindText(
                    texts,
                    later.transaction,
                    purpose: item.purpose,
                  ),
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
          if (purpose != null && purpose is! Everyday)
            Text(
              texts.duplicatePurposeStays(
                purposeText(texts, first.transaction, purpose),
              ),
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
                  : widget.isLaterWaiting
                  ? texts.duplicateKeptWaits
                  : texts.duplicateKeptText,
              actions: [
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

  /// Where it is from, how much, when and on which account.
  Widget _record(
    BuildContext context,
    AccountTransaction transaction, {
    required String? what,
    required bool isCounted,
  }) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final DuplicateCard(:accounts, :now, :timeZone) = widget;
    final account = accounts
        .where((account) => account.id == transaction.accountId)
        .firstOrNull;
    final note = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final source = switch (transaction.source) {
      BalanceSource.notification => texts.balanceNotification,
      BalanceSource.statement => texts.balanceStatement,
      BalanceSource.manual => texts.balanceManual,
    };

    return MergeSemantics(
      child: SizedBox(
        width: double.infinity,
        // With a long name or a large font the amount goes to the next line.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpace.inline,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WholeWords(
                  transactionName(texts, transaction),
                  style: textTheme.bodyLarge!,
                ),
                Text(
                  '${account?.name ?? texts.transactionNoAccount} · '
                  '${transactionMomentText(context, transaction, now, timeZone)}',
                  style: note,
                ),
                Text([source, ?what].join(', '), style: note),
                Wrap(
                  spacing: AppSpace.inline,
                  children: [
                    Pill(
                      label: isCounted
                          ? texts.duplicateCounted
                          : texts.duplicateNotCounted,
                      tone: isCounted ? Tone.ok : Tone.info,
                    ),
                    if (transaction.isHold)
                      Pill(label: texts.transactionHold, tone: Tone.warn),
                  ],
                ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _amountOf(context, transaction),
                style: textTheme.titleLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _amountOf(BuildContext context, AccountTransaction transaction) =>
      signedText(context, Money(transaction.minor, widget.currency));
}
