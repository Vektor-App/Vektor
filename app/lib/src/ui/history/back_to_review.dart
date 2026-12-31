import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../money_text.dart';
import '../refusal_block.dart';
import '../review/review_card.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'cancel_assignment_screen.dart';
import 'transaction_text.dart';

/// Undoes what the [transaction] was for, says what it is then, or that it waits
/// in the review. Nothing when there is nothing to undo or to say.
class BackToReview extends StatefulWidget {
  const BackToReview({
    required this.data,
    required this.transaction,
    required this.transfer,
    required this.currency,
    required this.timeZone,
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

  /// Of the user.
  final String timeZone;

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

  /// What the screen that asked before says that it has changed.
  String? _changed;

  Assignment? get _purpose =>
      widget.transfer?.assignment ?? widget.transaction.assignment;

  @override
  void didUpdateWidget(BackToReview oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.canUndo != oldWidget.canUndo) edited();
  }

  void _handlePressed() {
    final BackToReview(:data, :transaction) = widget;
    final id = data.newCommandId();
    final assignment = _purpose!;

    _undone = assignment;
    _isDone = false;
    _changed = null;
    start(() async {
      final result = await data.submit(
        Unassign(id, transactionId: transaction.id, assignment: assignment),
      );
      _isDone = result != null;
    });
  }

  /// Nothing asks about it again in the review, or the record of a debt or of a
  /// shared ledger goes, or an exchange is taken apart, so it is asked before.
  Future<void> _handleCancel() async {
    final BackToReview(:data, :currency, :timeZone, :transaction) = widget;
    final assignment = _purpose!;
    final changed = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => CancelAssignmentScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: transaction,
          assignment: assignment,
        ),
      ),
    );
    if (changed == null || !mounted) return;

    setState(() {
      _undone = assignment;
      _isDone = true;
      _changed = changed;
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
            ?_message(
              isRunning: isRunning,
              // The page knows of the archive by now, or the account is back.
              error: isEdited && error?.code == DomainErrorCode.accountArchived
                  ? null
                  : error,
            ),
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
                          wasInReview &&
                                  _purpose is! Debt &&
                                  _purpose is! Exchange &&
                                  _purpose?.sharedRecordId == null
                              ? _handlePressed()
                              : _handleCancel();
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
            if (_changed case final changed? when changed.isNotEmpty) changed,
            texts.reviewWaitsText,
            if (settings.data?.thresholdIn(currency) case final threshold?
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
        text: [
          if (_changed case final changed? when changed.isNotEmpty) changed,
          if (transaction.isTransfer)
            texts.byRuleNowTransfer
          else
            transaction.minor < 0 ? texts.byRuleNowSpent : texts.byRuleNowCame,
        ].join(' '),
      );
    }

    // Another device has decided since.
    if (!isRunning &&
        undone != null &&
        undone.runtimeType != _purpose.runtimeType) {
      return StreamBuilder(
        stream: data.settings,
        builder: (context, settings) => _block(
          title: texts.reviewDoneBefore(
            signedText(
              context,
              Money(transaction.minor, currency),
              showsCode: settings.data?.showsCode(currency, null) ?? false,
            ),
          ),
          text: transactionKindText(texts, transaction, purpose: _purpose),
        ),
      );
    }

    return error == null
        ? null
        : unassignRefusal(context, data, widget.savings, error) ??
              RefusalBlock(code: error.code, params: error.params);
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
