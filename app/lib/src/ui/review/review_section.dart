import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../assign/assign_screen.dart';
import '../assign/assign_steps.dart';
import '../assign/assign_subject.dart';
import '../assign/spend_screen.dart';
import '../assign/take_saved.dart';
import '../empty_state.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../history/delete_transaction_screen.dart';
import '../history/edit_transaction_screen.dart';
import '../plan/plan_item_name.dart';
import '../refusal_block.dart';
import '../savings/savings_text.dart';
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
  final _decided = <String, Assignment>{};

  /// The transaction of the last action, and whether it was an undo.
  ({String id, bool isUndo})? _last;

  /// The expenses that have taken their money out of the savings here.
  final _tookSaved = <String>{};

  void _handleChoose(AssignSubject subject, Assignment choice) {
    final data = widget.data;
    final id = data.newCommandId();
    final transactionId = subject.transaction.id;

    _decided[transactionId] = choice;
    _last = (id: transactionId, isUndo: false);
    start(() => data.submit(subject.command(id, choice)));
  }

  /// The rest of the answer is asked on another screen.
  Future<void> _handleStep(AssignSubject subject, AssignStep open) async {
    final saved = await open(context, subject);
    if (!mounted || saved == null) return;

    setState(() {
      _decided[subject.transaction.id] = saved;
      _last = (id: subject.transaction.id, isUndo: false);
    });
  }

  void _handleUndo(AccountTransaction transaction, Assignment? purpose) {
    final data = widget.data;
    final id = data.newCommandId();

    _last = (id: transaction.id, isUndo: true);
    start(
      () => data.submit(
        isTaken(purpose)
            ? CancelWithdrawal(id, transactionId: transaction.id)
            : Unassign(
                id,
                transactionId: transaction.id,
                assignment: purpose ?? transaction.assignment!,
              ),
      ),
    );
  }

  Future<void> _handleTakeSaved(
    AccountTransaction transaction,
    SavingsView saved,
    List<Account> accounts,
  ) async {
    final ReviewSection(:data, :currency, :timeZone) = widget;
    final isSaved = await openTakeSaved(
      context,
      data: data,
      currency: currency,
      timeZone: timeZone,
      transaction: transaction,
      saved: saved,
      accounts: accounts,
    );

    if (mounted && isSaved == true) {
      setState(() => _tookSaved.add(transaction.id));
    }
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
        builder: (_, settings) => StreamBuilder(
          stream: widget.data.planItems,
          builder: (_, items) => StreamBuilder(
            stream: widget.data.transfers,
            builder: (_, transfers) => StreamBuilder(
              stream: widget.data.savingsEvents,
              builder: (_, events) => FeedDataBuilder(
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
                          title: count == 0
                              ? texts.review
                              : texts.feedReview(count),
                          subtitle: shown.offlineSince != null
                              ? dataAsOfText(texts, shown)
                              : count == 0
                              ? null
                              : texts.reviewNote,
                          child: _Queue(
                            done:
                                last?.isUndo ==
                                    review.waiting.containsKey(last?.id)
                                ? last
                                : null,
                            children: _content(
                              context,
                              review,
                              shown,
                              settings.data?.threshold,
                              items.data ?? const [],
                              transfers.data ?? const [],
                              events.data ?? const [],
                              isRunning: isRunning,
                              error: error,
                            ),
                          ),
                        ),
                  );
                },
              ),
            ),
          ),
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
    Money? threshold,
    List<PlanItem> items,
    List<Transfer> transfers,
    List<SavingsEvent> events, {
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

              final transfer = transferOf(transfers, transaction);
              final purpose = transfer?.assignment;
              final saved = savedFor(transaction, shown);

              if (decided[transaction.id] case final choice?) {
                return DecidedCard(
                  transaction: transaction,
                  currency: widget.currency,
                  choice: choice,
                  isLast: isLast,
                  isRunning: isRunning && isUndo,
                  refusal: refusal,
                  transfer: transfer,
                  what: switch (purpose ?? transaction.assignment) {
                    FromGoal(:final goalId) => potName(texts, items, goalId),
                    FromCushion() => texts.savingsCushion,
                    EventSpend(:final itemId) =>
                      eventOn(items, itemId, transaction.occurredOn)?.name ??
                          texts.eventKind.toLowerCase(),
                    PaymentPaid(:final itemId, :final occurrence) =>
                      paymentOn(items, itemId, occurrence)?.name ??
                          texts.paymentKind.toLowerCase(),
                    _ => null,
                  },
                  byReserve: shown.feed?.current.reserve?.expenses
                      .where(
                        (expense) => expense.transactionId == transaction.id,
                      )
                      .firstOrNull
                      ?.byReserve,
                  recoveryDate: purpose is! FromCushion
                      ? null
                      : takenOf(events, transfers)
                            .where(
                              (event) => event.transactionId == transaction.id,
                            )
                            .firstOrNull
                            ?.recoveryDate,
                  today: dayOf(shown.now),
                  onTakeSaved:
                      isRunning ||
                          isOffline ||
                          saved == null ||
                          _tookSaved.contains(transaction.id)
                      ? null
                      : () => _handleTakeSaved(
                          transaction,
                          saved,
                          shown.accounts,
                        ),
                  onUndo: isRunning || isOffline
                      ? null
                      : () {
                          takeFocus();
                          _handleUndo(transaction, purpose);
                        },
                );
              }

              if (isOffline) return AppCard(child: summaryOf(transaction));

              final subject = AssignSubject(
                data: widget.data,
                currency: widget.currency,
                timeZone: widget.timeZone,
                transaction: transaction,
                transfer: transfer,
                all: transactions,
                items: items,
                shown: shown,
                itemId: waiting[transaction.id],
              );

              return ReviewCard(
                summary: summaryOf(transaction),
                threshold: threshold,
                isBusy: isRunning,
                isAgain: isUndo,
                refusal: refusal,
                actions: _actionsOf(
                  texts,
                  subject,
                  running: isRunning && isLast && !isUndo
                      ? _decided[transaction.id]
                      : null,
                  takeFocus: takeFocus,
                ),
                onEdit: transaction.canBeCorrected
                    ? () => _handleEdit(transaction)
                    : null,
                isSavedFor: saved != null,
              );
            },
          ),
    ];
  }

  /// [running] is on its way.
  List<ReviewAction> _actionsOf(
    AppLocalizations texts,
    AssignSubject subject, {
    required Assignment? running,
    required VoidCallback takeFocus,
  }) {
    final AssignSubject(
      :transaction,
      :otherSide,
      :isExpense,
      :isWhole,
      :purpose,
      :savings,
    ) = subject;
    final debit = isExpense ? transaction : otherSide;
    ReviewAction choice(Assignment assignment, String label) => (
      label: label,
      onPressed: () {
        takeFocus();
        _handleChoose(subject, assignment);
      },
      isRunning: assignment == running,
    );
    ReviewAction step(AssignStep open, String label) => (
      label: label,
      onPressed: () => _handleStep(subject, open),
      isRunning: false,
    );

    return [
      if (isExpense && subject.isInPlan)
        choice(const PeopleUnexpected(), texts.assignPeople),
      if (isWhole)
        choice(const OwnTransfer(), texts.reviewKeepTransfer)
      else if (isExpense)
        choice(const LargeOther(), texts.reviewKeepLarge),
      if (subject.events.isNotEmpty) step(openWhichEvent, texts.eventKind),
      if (subject.hasPayments) step(openWhichPayment, texts.paymentKind),
      if (subject.payout != null) step(openPayout, texts.assignPayout),
      if (subject.canBeSaved) step(openInflowSplit, texts.assignSavings),
      if (!isExpense && !isWhole)
        choice(const OtherIncome(), texts.reviewKeepIncome),
      if (!isWhole) choice(const Everyday(), texts.reviewEveryday),
      if (isWhole && subject.potsOn(subject.creditAccountId).isNotEmpty)
        step(openWholeSplit, texts.assignSavings),
      if (debit != null && canBeTaken(debit, purpose, savings))
        step(openWholeSpend, texts.entryFromPot),
      if (!isWhole) step(openAssign, texts.assignElse),
      if (otherSide != null && transaction.canDeleteTransfer(otherSide))
        (
          label: texts.reviewSeparate,
          onPressed: () => _handleSeparate(transaction, otherSide),
          isRunning: false,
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
