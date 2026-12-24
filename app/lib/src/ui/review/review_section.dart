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
import '../history/edit_transaction_screen.dart';
import '../history/transaction_text.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../section.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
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
  /// The last one: its result is shown in the place of the card.
  ({String transactionId, ReviewChoice choice})? _last;

  void _handleChoose(
    AccountTransaction transaction,
    String itemId,
    ReviewChoice choice,
  ) {
    final data = widget.data;
    final id = data.newCommandId();

    _last = (transactionId: transaction.id, choice: choice);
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

  void _handleEdit(AccountTransaction transaction) {
    final ReviewSection(:data, :currency, :timeZone) = widget;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: transaction,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ReviewBuilder(
      data: widget.data,
      builder: (_, review) => FeedDataBuilder(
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
                    doneId: review.waiting.containsKey(_last?.transactionId)
                        ? null
                        : _last?.transactionId,
                    children: _content(
                      context,
                      review,
                      shown,
                      isRunning: isRunning,
                      error: error,
                    ),
                  ),
                ),
          );
        },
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
    FeedData shown, {
    required bool isRunning,
    required DomainError? error,
  }) {
    final texts = AppLocalizations.of(context);
    final (:waiting, :transactions) = review;
    final isOffline = shown.offlineSince != null;
    ReviewSummary summaryOf(AccountTransaction transaction) => ReviewSummary(
      transaction: transaction,
      accounts: shown.accounts,
      currency: widget.currency,
      now: shown.now,
      timeZone: widget.timeZone,
    );

    return [
      if (isOffline && waiting.isNotEmpty)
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
      for (final transaction in transactions)
        if (waiting[transaction.id] case final itemId?)
          if (!isOffline)
            ReviewCard(
              key: ValueKey(transaction.id),
              summary: summaryOf(transaction),
              isBusy: isRunning,
              running: isRunning && transaction.id == _last?.transactionId
                  ? _last?.choice
                  : null,
              refusal: error != null && transaction.id == _last?.transactionId
                  ? RefusalBlock(code: error.code)
                  : null,
              onChoose: (choice) => _handleChoose(transaction, itemId, choice),
              onEdit: transaction.canBeCorrected
                  ? () => _handleEdit(transaction)
                  : null,
            )
          else
            AppCard(
              key: ValueKey(transaction.id),
              child: summaryOf(transaction),
            )
        else if (transaction.id == _last?.transactionId)
          _done(context, transaction),
      if (waiting.isEmpty)
        if (!widget.data.isLoaded)
          WarningBlock(
            tone: Tone.info,
            title: texts.historyNotLoaded,
            text: texts.historyNotLoadedText,
          )
        else if (!shown.hasUnsent)
          EmptyState(
            isDone: true,
            title: texts.reviewEmpty,
            text: texts.reviewEmptyText,
          )
        else if (!isOffline)
          AppCard(child: Text(texts.devicesLoading)),
    ];
  }

  /// In the place of the card.
  Widget _done(BuildContext context, AccountTransaction transaction) {
    final texts = AppLocalizations.of(context);
    final amount = signedText(
      context,
      Money(transaction.minor, widget.currency),
    );
    final assignment = transaction.assignment;
    final title = switch (_last!.choice) {
      ReviewChoice.everyday when assignment is Everyday =>
        texts.reviewDoneEveryday(amount),
      ReviewChoice.keep when assignment is LargeOther => texts.reviewDoneLarge(
        amount,
      ),
      ReviewChoice.keep when assignment is OtherIncome =>
        texts.reviewDoneIncome(amount),
      _ => null,
    };

    return Focus(
      key: ValueKey('done ${transaction.id}'),
      // The button that had the keyboard focus is gone.
      autofocus: true,
      child: SeenWhole(
        child: Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: title == null ? Tone.info : Tone.ok,
            title: title ?? texts.reviewDoneElsewhere(amount),
            text: title == null
                ? transactionKindText(texts, transaction)
                : null,
          ),
        ),
      ),
    );
  }
}

class _Queue extends StatefulWidget {
  const _Queue({required this.doneId, required this.children});

  /// The transaction with the result of the last choice. Null while there is no
  /// result.
  final String? doneId;
  final List<Widget> children;

  @override
  State<_Queue> createState() => _QueueState();
}

class _QueueState extends State<_Queue> {
  @override
  void didUpdateWidget(_Queue oldWidget) {
    super.didUpdateWidget(oldWidget);

    // It is lower than the card was, and can be above the edge.
    if (widget.doneId != null && widget.doneId != oldWidget.doneId) {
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

Assignment _kept(AccountTransaction transaction) =>
    transaction.minor < 0 ? const LargeOther() : const OtherIncome();
