import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../refusal_block.dart';
import '../review/review_card.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'record_summary.dart';
import 'transaction_text.dart';

/// The records that were merged into the [transaction], with a way back (UC-18).
/// Nothing for one without them.
class JoinedRecords extends StatefulWidget {
  const JoinedRecords({
    required this.data,
    required this.transaction,
    required this.accounts,
    required this.currency,
    required this.now,
    required this.timeZone,
    required this.isOffline,
    required this.isWaiting,
    required this.onOpen,
    super.key,
  });

  final UserData data;
  final AccountTransaction transaction;
  final List<Account> accounts;

  /// Of the account.
  final Currency currency;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;
  final bool isOffline;

  /// Whether the transaction with this id waits in the review.
  final bool Function(String id) isWaiting;

  /// Opens the page of the transaction with this id.
  final ValueChanged<String> onOpen;

  @override
  State<JoinedRecords> createState() => _JoinedRecordsState();
}

class _JoinedRecordsState extends State<JoinedRecords> with SingleAction {
  /// The record of the last try.
  String? _separated;

  void _handleSeparate(String id) {
    final data = widget.data;
    final command = data.newCommandId();

    _separated = id;
    start(() async {
      final result = await data.submit(Unmerge(command, transactionId: id));
      // Null: another device was first, its change comes by itself.
      if (result == null) return;

      await data.records.firstWhere(
        (records) => !records.any(
          (record) => record.id == id && record.row.mergedInto != null,
        ),
      );
      await showMessage(null);
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.records,
    builder: (_, records) => StreamBuilder(
      stream: widget.data.duplicates,
      builder: (_, duplicates) => buildAction(
        ({required isRunning, required isEdited, required error}) => _build(
          context,
          records.data ?? const [],
          duplicates.data ?? const [],
          isRunning: isRunning,
          error: error,
        ),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    List<TransactionRecord> records,
    List<DuplicateItem> duplicates, {
    required bool isRunning,
    required DomainError? error,
  }) {
    final texts = AppLocalizations.of(context);
    final JoinedRecords(:transaction, :isOffline) = widget;
    final first = records
        .where((record) => record.id == transaction.id)
        .firstOrNull;
    final merged = [
      for (final record in records)
        if (record.row.mergedInto == transaction.id && !record.row.isGone)
          record,
    ];
    final separated = records
        .where(
          (record) =>
              record.id == _separated &&
              record.row.mergedInto == null &&
              !record.row.isGone,
        )
        .firstOrNull;

    if (first == null || merged.isEmpty && separated == null) {
      return const SizedBox.shrink();
    }

    // The button will be gone: the keyboard goes on from this place.
    return Focus(
      skipTraversal: true,
      includeSemantics: false,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: [
            if (separated != null) _done(context, separated, duplicates),
            if (merged.isNotEmpty)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenCards,
                  children: [
                    Semantics(
                      header: true,
                      child: WholeWords(
                        texts.joinedTitle,
                        style: Theme.of(context).textTheme.titleMedium!,
                      ),
                    ),
                    _summary(first, what: null),
                    for (final record in merged) ...[
                      _summary(
                        record,
                        what: laterPurposeText(
                          texts,
                          record.transaction,
                          duplicates
                              .where((item) => item.laterId == record.id)
                              .map((item) => item.purpose)
                              .nonNulls
                              .firstOrNull,
                        ),
                      ),
                      if (record.id == merged.first.id) Text(texts.joinedText),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SecondaryButton(
                          label: isRunning && record.id == _separated
                              ? texts.saving
                              : texts.duplicateSeparate,
                          semanticsLabel:
                              '${texts.duplicateSeparate}, '
                              '${signedText(context, _amountOf(record), showsCode: _showsCode)}',
                          onPressed: isRunning || isOffline
                              ? null
                              : () {
                                  Focus.of(context).requestFocus();
                                  _handleSeparate(record.id);
                                },
                        ),
                      ),
                    ],
                    // A lost answer can be here after all.
                    if (error != null && separated == null)
                      unmergeRefusal(
                            context,
                            error.code,
                            Money(transaction.minor, widget.currency),
                            showsCode: _showsCode,
                          ) ??
                          RefusalBlock(code: error.code, params: error.params),
                    if (isOffline) ButtonNote(texts.connectionNeeded),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _summary(TransactionRecord record, {required String? what}) =>
      RecordSummary(
        transaction: record.transaction,
        amount: _amountOf(record),
        what: what,
        isHold: !record.isOwnPosted,
        accounts: widget.accounts,
        now: widget.now,
        timeZone: widget.timeZone,
      );

  Widget _done(
    BuildContext context,
    TransactionRecord record,
    List<DuplicateItem> duplicates,
  ) {
    final texts = AppLocalizations.of(context);
    // Then it is in no list, and has no page.
    final isAwaited = duplicates.any(
      (item) => item.isWaiting && item.laterId == record.id,
    );
    final name = transactionName(texts, record.transaction);
    final moment = transactionMomentText(
      context,
      record.transaction,
      widget.now,
      widget.timeZone,
    );

    return SeenWhole(
      child: Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.ok,
          title: texts.duplicateKept(
            signedText(context, _amountOf(record), showsCode: _showsCode),
          ),
          text: isAwaited || widget.isWaiting(record.id)
              ? texts.duplicateSecondWaits(name, moment)
              : texts.duplicateKeptText(name, moment),
          actions: [
            if (!isAwaited)
              TextButton(
                onPressed: () => widget.onOpen(record.id),
                child: Text(texts.duplicateOpenSecond),
              ),
          ],
        ),
      ),
    );
  }

  /// In the second currency.
  bool get _showsCode => widget.accounts.any(
    (account) =>
        account.id == widget.transaction.accountId && !account.isPrimary,
  );

  Money _amountOf(TransactionRecord record) =>
      Money(record.ownMinor, widget.currency);
}

/// Why a record of a transaction of [amount] is not taken apart. Null: another
/// try can help.
Widget? unmergeRefusal(
  BuildContext context,
  DomainErrorCode code,
  Money amount, {
  required bool showsCode,
}) {
  final texts = AppLocalizations.of(context);

  return switch (code) {
    DomainErrorCode.closedPeriodsNotRewritten => SeenWhole(
      child: Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: texts.planClosed,
          text: texts.joinedClosed,
        ),
      ),
    ),
    DomainErrorCode.splitMismatch => RefusalBlock(
      code: code,
      unavailableText: texts.duplicateMovedApart(
        signedText(context, amount, showsCode: showsCode),
      ),
    ),
    _ => null,
  };
}
