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
import 'transaction_text.dart';

/// Undoes what the user has decided in the review about the [transaction], or
/// says that it waits there.
class BackToReview extends StatefulWidget {
  const BackToReview({
    required this.data,
    required this.transaction,
    required this.transfer,
    required this.currency,
    required this.isOffline,
    super.key,
  });

  final UserData data;

  /// One from the review: it waits, or its decision can be undone.
  final AccountTransaction transaction;

  /// The one that it is a side of.
  final Transfer? transfer;

  /// Of the account.
  final Currency currency;

  final bool isOffline;

  @override
  State<BackToReview> createState() => _BackToReviewState();
}

class _BackToReviewState extends State<BackToReview> with SingleAction {
  /// What the last try was to undo.
  Assignment? _undone;

  Assignment? get _purpose =>
      widget.transfer?.assignment ?? widget.transaction.assignment;

  void _handlePressed() {
    final BackToReview(:data, :transaction) = widget;
    final id = data.newCommandId();
    final assignment = _purpose!;

    _undone = assignment;
    start(
      () => data.submit(
        Unassign(id, transactionId: transaction.id, assignment: assignment),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isWaiting = widget.transaction.isWaiting;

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
            if (!isWaiting)
              Builder(
                builder: (context) => SecondaryButton(
                  label: isRunning ? texts.saving : texts.backToReview,
                  onPressed: isRunning || widget.isOffline
                      ? null
                      : () {
                          Focus.of(context).requestFocus();
                          _handlePressed();
                        },
                ),
              ),
            if (!isWaiting && widget.isOffline)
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

    if (transaction.isWaiting) {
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

    return error == null ? null : RefusalBlock(code: error.code);
  }

  Widget _block({required String title, required String? text}) => SeenWhole(
    child: Semantics(
      liveRegion: true,
      child: WarningBlock(tone: Tone.info, title: title, text: text),
    ),
  );
}
