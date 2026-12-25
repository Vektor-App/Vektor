import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../empty_state.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../history/delete_transaction_screen.dart';
import '../history/edit_transaction_screen.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../section.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'decided_card.dart';
import 'review_builder.dart';
import 'review_card.dart';

/// What waits for the user to say what it was (UC-14).
class ReviewSection extends StatefulWidget {
  const ReviewSection({
    required this.data,
    required this.currency,
    required this.timeZone,
    this.isScreen = false,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Opened from another screen, with a way back.
  final bool isScreen;

  @override
  State<ReviewSection> createState() => _ReviewSectionState();
}

class _ReviewSectionState extends State<ReviewSection> with SingleAction {
  /// What was decided here, by the id of the transaction. Its card stays until
  /// the user leaves, so that the list does not move and it can be undone.
  final _decided = <String, ReviewChoice>{};

  /// The transaction of the last action, and whether it was an undo.
  ({String id, bool isUndo})? _last;

  void _handleChoose(
    AccountTransaction transaction,
    String itemId,
    ReviewChoice choice,
  ) {
    final data = widget.data;
    final id = data.newCommandId();

    _decided[transaction.id] = choice;
    _last = (id: transaction.id, isUndo: false);
    start(
      () => data.submit(switch (choice) {
        ReviewChoice.everyday => MarkEveryday(id, reviewItemId: itemId),
        ReviewChoice.keep => Assign(
          id,
          transactionId: transaction.id,
          assignment: _kept(transaction),
          expectStatus: ExpectedStatus.waiting,
        ),
      }),
    );
  }

  void _handleUndo(AccountTransaction transaction) {
    final data = widget.data;
    final id = data.newCommandId();

    _last = (id: transaction.id, isUndo: true);
    start(
      () => data.submit(
        Unassign(
          id,
          transactionId: transaction.id,
          assignment: transaction.assignment!,
        ),
      ),
    );
  }

  void _handleEdit(AccountTransaction transaction) {
    final ReviewSection(:data, :currency, :timeZone) = widget;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: transaction,
          canDelete: true,
        ),
      ),
    );
  }

  void _handleSeparate(
    AccountTransaction transaction,
    AccountTransaction otherSide,
  ) {
    final ReviewSection(:data, :currency, :timeZone) = widget;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeleteTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: transaction,
          otherSide: otherSide,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ReviewBuilder(
      data: widget.data,
      builder: (_, review) => StreamBuilder(
        stream: widget.data.settings,
        builder: (_, settings) => FeedDataBuilder(
          data: widget.data,
          timeZone: widget.timeZone,
          builder: (context, shown) {
            if (review == null || shown == null) {
              return _layout(
                title: texts.review,
                child: AppCard(child: Text(texts.devicesLoading)),
              );
            }

            final count = review.waiting.length;
            final last = _last;

            return buildAction(
              ({required isRunning, required isEdited, required error}) =>
                  _layout(
                    title: count == 0 ? texts.review : texts.feedReview(count),
                    subtitle: shown.offlineSince != null
                        ? dataAsOfText(texts, shown)
                        : count == 0
                        ? null
                        : texts.reviewNote,
                    child: _Queue(
                      done: last?.isUndo == review.waiting.containsKey(last?.id)
                          ? last
                          : null,
                      children: _content(
                        context,
                        review,
                        shown,
                        settings.data?.threshold,
                        isRunning: isRunning,
                        error: error,
                      ),
                    ),
                  ),
            );
          },
        ),
      ),
    );
  }

  Widget _layout({
    required String title,
    String? subtitle,
    required Widget child,
  }) => widget.isScreen
      ? ScreenLayout(
          header: BackHeader(title: title, subtitle: subtitle),
          children: [child],
        )
      : Section(title: title, subtitle: subtitle, child: child);

  List<Widget> _content(
    BuildContext context,
    ReviewData review,
    FeedData shown,
    Money? threshold, {
    required bool isRunning,
    required DomainError? error,
  }) {
    final texts = AppLocalizations.of(context);
    final (:waiting, :transactions) = review;
    final isOffline = shown.offlineSince != null;
    ReviewSummary summaryOf(AccountTransaction transaction) => ReviewSummary(
      transaction: transaction,
      otherSide: transaction.otherSideIn(transactions),
      accounts: shown.accounts,
      currency: widget.currency,
      now: shown.now,
      timeZone: widget.timeZone,
    );

    final decided = {
      for (final transaction in transactions)
        if (!waiting.containsKey(transaction.id))
          transaction.id: ?_decided[transaction.id],
    };

    return [
      if (isOffline && (waiting.isNotEmpty || decided.isNotEmpty))
        WarningBlock(
          tone: Tone.warn,
          title: texts.connectionNeeded,
          text: texts.reviewOfflineText,
        ),
      // With a connection they are sent in a moment.
      if (isOffline && shown.hasUnsent)
        WarningBlock(
          tone: Tone.info,
          title: texts.historyUnsent,
          text: texts.reviewUnsentText,
        ),
      if (waiting.isEmpty)
        if (!widget.data.isLoaded)
          WarningBlock(
            tone: Tone.info,
            title: texts.historyNotLoaded,
            text: texts.historyNotLoadedText,
          )
        else if (!shown.hasUnsent)
          // Above what was decided, so that it is seen after the last decision.
          SeenWhole(
            // The refusal of an "Undo" is below.
            hasMessage: error == null,
            child: EmptyState(
              isDone: true,
              title: texts.reviewEmpty,
              text: texts.reviewEmptyText,
            ),
          )
        else if (!isOffline)
          AppCard(child: Text(texts.devicesLoading)),
      for (final transaction in transactions)
        if (waiting.containsKey(transaction.id) ||
            decided.containsKey(transaction.id))
          _Place(
            key: ValueKey(transaction.id),
            builder: (takeFocus) {
              final isLast = transaction.id == _last?.id;
              final isUndo = isLast && _last!.isUndo;
              final isDecided = decided.containsKey(transaction.id);
              // After a lost answer the change can still come.
              final refusal = isLast && isUndo == isDecided && error != null
                  ? RefusalBlock(code: error.code)
                  : null;

              if (decided[transaction.id] case final choice?) {
                return DecidedCard(
                  transaction: transaction,
                  currency: widget.currency,
                  choice: choice,
                  isLast: isLast,
                  isRunning: isRunning && isUndo,
                  refusal: refusal,
                  onUndo: isRunning || isOffline
                      ? null
                      : () {
                          takeFocus();
                          _handleUndo(transaction);
                        },
                );
              }

              if (isOffline) return AppCard(child: summaryOf(transaction));

              final otherSide = transaction.otherSideIn(transactions);

              return ReviewCard(
                summary: summaryOf(transaction),
                threshold: threshold,
                isBusy: isRunning,
                isAgain: isUndo,
                running: isRunning && isLast && !isUndo
                    ? _decided[transaction.id]
                    : null,
                refusal: refusal,
                onChoose: (choice) {
                  takeFocus();
                  _handleChoose(transaction, waiting[transaction.id]!, choice);
                },
                onEdit: transaction.canBeCorrected
                    ? () => _handleEdit(transaction)
                    : null,
                onSeparate:
                    otherSide != null &&
                        transaction.canDeleteTransfer(otherSide)
                    ? () => _handleSeparate(transaction, otherSide)
                    : null,
              );
            },
          ),
    ];
  }
}

/// A transaction in the list, first to decide about and then decided.
class _Place extends StatelessWidget {
  const _Place({required this.builder, super.key});

  /// `takeFocus` is for a button that will be gone: the keyboard goes on from
  /// this place.
  final Widget Function(VoidCallback takeFocus) builder;

  @override
  Widget build(BuildContext context) => Focus(
    skipTraversal: true,
    includeSemantics: false,
    child: Builder(
      builder: (context) => builder(Focus.of(context).requestFocus),
    ),
  );
}

class _Queue extends StatefulWidget {
  const _Queue({required this.done, required this.children});

  /// The last action. Null until its result is there.
  final ({String id, bool isUndo})? done;
  final List<Widget> children;

  @override
  State<_Queue> createState() => _QueueState();
}

class _QueueState extends State<_Queue> {
  @override
  void didUpdateWidget(_Queue oldWidget) {
    super.didUpdateWidget(oldWidget);

    // The button was at the end of the card: the result can be above the edge.
    if (widget.done != null && widget.done != oldWidget.done) {
      unawaited(_showResult());
    }
  }

  Future<void> _showResult() async {
    await WidgetsBinding.instance.endOfFrame;

    if (mounted) SeenWhole.showMessage(context.findRenderObject()!);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpace.betweenCards,
    children: widget.children,
  );
}

Assignment _kept(AccountTransaction transaction) => transaction.isTransfer
    ? const OwnTransfer()
    : transaction.minor < 0
    ? const LargeOther()
    : const OtherIncome();
