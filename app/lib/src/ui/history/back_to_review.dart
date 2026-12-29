import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../money_text.dart';
import '../refusal_block.dart';
import '../review/review_card.dart';
import '../savings/savings_used.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'transaction_text.dart';

/// Undoes what the [transaction] was for, says what it is then, or that it waits
/// in the review. Nothing when there is nothing to undo or to say.
class BackToReview extends StatefulWidget {
  const BackToReview({
    required this.data,
    required this.transaction,
    required this.transfer,
    required this.currency,
    required this.savings,
    required this.wasInReview,
    required this.isWaiting,
    required this.canUndo,
    required this.isOffline,
    super.key,
  });

  final UserData data;

  final AccountTransaction transaction;

  /// The one that it is a side of.
  final Transfer? transfer;

  /// Of the account.
  final Currency currency;

  /// The goals and the cushion of the plan. Null when there is no feed.
  final List<SavingsView>? savings;

  /// It goes back there.
  final bool wasInReview;
  final bool isWaiting;
  final bool canUndo;
  final bool isOffline;

  @override
  State<BackToReview> createState() => _BackToReviewState();
}

class _BackToReviewState extends State<BackToReview> with SingleAction {
  /// What the last try was to undo.
  Assignment? _undone;

  /// It is undone, and not by another device.
  var _isDone = false;

  Assignment? get _purpose =>
      widget.transfer?.assignment ?? widget.transaction.assignment;

  void _handlePressed() {
    final BackToReview(:data, :transaction) = widget;
    final id = data.newCommandId();
    final assignment = _purpose!;

    _undone = assignment;
    _isDone = false;
    start(() async {
      final result = await data.submit(
        Unassign(id, transactionId: transaction.id, assignment: assignment),
      );
      _isDone = result != null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final BackToReview(:wasInReview, :isWaiting, :canUndo) = widget;
    if (!isWaiting && !canUndo && _undone == null) {
      return const SizedBox.shrink();
    }

    // The button will be gone: the keyboard goes on from this place.
    return Focus(
      skipTraversal: true,
      includeSemantics: false,
      child: buildAction(
        ({required isRunning, required isEdited, required error}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpace.betweenCards,
          children: [
            ?_message(isRunning: isRunning, error: error),
            if (canUndo)
              Builder(
                builder: (context) => SecondaryButton(
                  label: isRunning
                      ? texts.saving
                      : wasInReview
                      ? texts.backToReview
                      : texts.byRuleUndo,
                  onPressed: isRunning || widget.isOffline
                      ? null
                      : () {
                          Focus.of(context).requestFocus();
                          _handlePressed();
                        },
                ),
              ),
            if (canUndo && widget.isOffline)
              Text(
                texts.connectionNeeded,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }

  Widget? _message({required bool isRunning, required DomainError? error}) {
    final BackToReview(:data, :transaction, :currency) = widget;
    final texts = AppLocalizations.of(context);
    final undone = _undone;

    if (widget.isWaiting) {
      return StreamBuilder(
        stream: data.settings,
        builder: (context, settings) => _block(
          title: texts.reviewWaits,
          text: [
            texts.reviewWaitsText,
            if (settings.data?.threshold case final threshold?
                when isBelowThreshold(transaction, threshold))
              texts.reviewBelowThreshold(moneyText(context, threshold)),
          ].join(' '),
        ),
      );
    }

    if (_isDone && undone.runtimeType != _purpose.runtimeType) {
      return _block(
        tone: Tone.ok,
        title: texts.assignCancelled,
        text: transaction.isTransfer
            ? texts.byRuleNowTransfer
            : transaction.minor < 0
            ? texts.byRuleNowSpent
            : texts.byRuleNowCame,
      );
    }

    // Another device has decided since.
    if (!isRunning &&
        undone != null &&
        undone.runtimeType != _purpose.runtimeType) {
      return _block(
        title: texts.reviewDoneBefore(
          signedText(context, Money(transaction.minor, currency)),
        ),
        text: transactionKindText(texts, transaction, purpose: _purpose),
      );
    }

    return switch (error) {
      null => null,
      DomainError(code: DomainErrorCode.savingsUsed) => SavingsUsedBlock(
        data: data,
        ids: error.params['list'],
        savings: widget.savings,
      ),
      DomainError(code: DomainErrorCode.closedPeriodsNotRewritten) => _block(
        tone: Tone.bad,
        title: texts.assignClosed,
        text: texts.assignClosedText,
      ),
      _ => RefusalBlock(code: error.code),
    };
  }

  Widget _block({
    required String title,
    required String? text,
    Tone tone = Tone.info,
  }) => SeenWhole(
    child: Semantics(
      liveRegion: true,
      child: WarningBlock(tone: tone, title: title, text: text),
    ),
  );
}

/// Whether [assignment], that was never in the review, is something to take back:
/// not when it is what the transaction would be without it. [isWhole]: both
/// sides of its transfer are known.
bool canCancel(Assignment? assignment, {required bool isWhole}) =>
    switch (assignment) {
      Everyday() => false,
      OwnTransfer() => !isWhole,
      _ => assignment != null,
    };
