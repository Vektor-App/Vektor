import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/auth.dart';
import '../../local/duplicate.dart';
import '../../local/review_item.dart';
import '../../local/savings_event.dart';
import '../../local/settings.dart';
import '../../local/template_row.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../assign/assign_screen.dart';
import '../assign/assign_steps.dart';
import '../assign/assign_subject.dart';
import '../assign/spend_screen.dart';
import '../assign/take_saved.dart';
import '../day_text.dart';
import '../debts/debts_builder.dart';
import '../empty_state.dart';
import '../entry/entry_screen.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../history/delete_transaction_screen.dart';
import '../history/edit_transaction_screen.dart';
import '../history/history_screen.dart';
import '../history/transaction_screen.dart';
import '../ledger/ledger_builder.dart';
import '../ledger/ledger_text.dart';
import '../notifications/source_screen.dart';
import '../plan/plan_item_name.dart';
import '../refusal_block.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../section.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../templates/open_template.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'decided_card.dart';
import 'dismiss_screen.dart';
import 'duplicate_card.dart';
import 'review_builder.dart';
import 'review_card.dart';
import 'unrecognized_card.dart';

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

  /// The items of the possible duplicates that were answered here: their cards
  /// stay as well.
  final _answered = <String>{};

  /// The transaction, the notification or the possible duplicate of the last
  /// action, and whether it was an undo.
  ({String id, bool isUndo})? _last;

  /// What was done here with the notifications, by the id of the item. Their
  /// lines stay like the cards of [_decided].
  final _dismissed = <String>{};
  final _entered = <String>{};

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

  Future<void> _handleDismiss(
    UnrecognizedItem item,
    String origin,
    String? text,
  ) async {
    final isDismissed = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => DismissScreen(
          data: widget.data,
          item: item,
          origin: origin,
          text: text,
        ),
      ),
    );

    if (mounted && isDismissed == true) {
      setState(() {
        _entered.remove(item.id);
        _dismissed.add(item.id);
        _last = (id: item.id, isUndo: false);
      });
    }
  }

  /// Without a source its account is the one of the last entry.
  Future<void> _handleEnter(
    UnrecognizedItem item,
    NotificationSource? source,
    String? text,
  ) async {
    final ReviewSection(:data, :currency, :timeZone) = widget;
    final last = await data.entryAccount();
    final accounts = await data.accounts.first;
    final account =
        accounts
            .where((account) => account.id == source?.accountId)
            .firstOrNull ??
        last;
    if (!mounted || account == null) return;
    // A second quick tap: the screen is open already.
    if (ModalRoute.isCurrentOf(context) == false) return;

    final isEntered = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => EntryScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          account: account,
          instead: item,
          insteadText: text,
        ),
      ),
    );

    if (mounted && isEntered == true) {
      setState(() {
        _entered.add(item.id);
        _last = (id: item.id, isUndo: false);
      });
    }
  }

  /// Then the saved notifications of the app are read.
  void _handleAccount(Session session, NotificationSource source) {
    final ReviewSection(:currency, :timeZone) = widget;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SourceScreen(
          session: session,
          currency: currency,
          timeZone: timeZone,
          package: source.package,
        ),
      ),
    );
  }

  Future<void> _handleTemplate(
    Session session,
    UnrecognizedItem item,
    NotificationSource? source,
    String sample,
  ) async {
    final currency = widget.currency;
    final saved = _templateOf(
      item,
      source,
      await session.data.notificationSources.first,
      await session.data.templates.first,
    );
    if (!mounted || ModalRoute.isCurrentOf(context) == false) return;

    if (saved != null) {
      return openTemplate(
        context,
        session: session,
        currency: currency,
        saved: saved,
        appLabel: source?.appLabel,
        device: session.deviceId,
        sample: sample,
      );
    }

    final route = await draftRoute(
      context,
      session: session,
      currency: currency,
      sample: sample,
      package: item.package,
      appLabel: source?.appLabel,
      device: session.deviceId,
    );

    if (mounted && route != null && ModalRoute.isCurrentOf(context) != false) {
      await Navigator.of(context).push(route);
    }
  }

  void _handleOpen(String id) {
    final ReviewSection(:data, :currency, :timeZone) = widget;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          id: id,
        ),
      ),
    );
  }

  void _handleOpenHistory(Account account) {
    final ReviewSection(:data, :currency, :timeZone) = widget;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          account: account,
        ),
      ),
    );
  }

  void _handleEdit(
    AccountTransaction transaction,
    AccountTransaction? otherSide,
    Currency currency,
  ) {
    final ReviewSection(:data, :timeZone) = widget;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: transaction,
          otherSide: otherSide,
          canDelete: true,
        ),
      ),
    );
  }

  void _handleSeparate(
    AccountTransaction transaction,
    AccountTransaction otherSide,
    Currency currency,
  ) {
    final ReviewSection(:data, :timeZone) = widget;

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
              builder: (_, events) => StreamBuilder(
                stream: widget.data.notificationSources,
                builder: (_, sources) => StreamBuilder(
                  stream: widget.data.templates,
                  builder: (_, templates) => DebtsDataBuilder(
                    data: widget.data,
                    timeZone: widget.timeZone,
                    builder: (_, debts) => LedgerDataBuilder(
                      data: widget.data,
                      timeZone: widget.timeZone,
                      builder: (context, ledger) {
                        final shown = debts?.shown;
                        // Without the sources a card would have the wrong app and
                        // account, without the others wrong names and answers.
                        if (review == null ||
                            shown == null ||
                            ledger == null ||
                            !settings.hasData ||
                            !items.hasData ||
                            !transfers.hasData ||
                            !events.hasData ||
                            !sources.hasData ||
                            !templates.hasData) {
                          return _layout(
                            title: texts.review,
                            child: AppCard(child: Text(texts.devicesLoading)),
                          );
                        }

                        final count = waitingCount(review);
                        // The others are in no balance yet.
                        final isAllCounted =
                            count > 0 && count == review.waiting.length;
                        final last = _last;

                        return buildAction(
                          ({
                            required isRunning,
                            required isEdited,
                            required error,
                          }) => _layout(
                            title: count == 0
                                ? texts.review
                                : texts.feedReview(count),
                            subtitle: shown.offlineSince != null
                                ? dataAsOfText(texts, shown)
                                : !isAllCounted
                                ? null
                                : texts.reviewNote,
                            child: _Queue(
                              done: last?.isUndo == isWaiting(review, last?.id)
                                  ? last
                                  : null,
                              children: _content(
                                context,
                                review,
                                shown,
                                settings.requireData!,
                                items.requireData,
                                transfers.requireData,
                                events.requireData,
                                sources.requireData,
                                templates.requireData,
                                debts: debts!,
                                ledger: ledger,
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
    Settings settings,
    List<PlanItem> items,
    List<Transfer> transfers,
    List<SavingsEvent> events,
    List<NotificationSource> sources,
    List<SavedTemplate> templates, {
    required DebtsData debts,
    required LedgerData ledger,
    required bool isRunning,
    required DomainError? error,
  }) {
    final texts = AppLocalizations.of(context);
    final (
      :waiting,
      :transactions,
      :waitingUnrecognized,
      :unrecognized,
      :pairs,
      :records,
    ) = review;
    final isEmpty = waitingCount(review) == 0;
    final shownPairs = [
      for (final pair in pairs)
        if (pair.item.isWaiting || _answered.contains(pair.item.id)) pair,
    ];
    final isOffline = shown.offlineSince != null;
    Currency currencyOf(AccountTransaction transaction) =>
        settings.currencyOf(
          shown.allAccounts
              .where((account) => account.id == transaction.accountId)
              .firstOrNull,
        ) ??
        widget.currency;
    ReviewSummary summaryOf(AccountTransaction transaction) => ReviewSummary(
      transaction: transaction,
      otherSide: transaction.otherSideIn(transactions),
      accounts: shown.allAccounts,
      currency: currencyOf(transaction),
      now: shown.now,
      timeZone: widget.timeZone,
    );

    final decided = {
      for (final transaction in transactions)
        if (!waiting.containsKey(transaction.id))
          transaction.id: ?_decided[transaction.id],
    };

    return [
      if (isOffline &&
          (!isEmpty || decided.isNotEmpty || shownPairs.isNotEmpty))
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
      if (isEmpty)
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
      for (final pair in shownPairs)
        _Place(
          key: ValueKey(pair.item.id),
          builder: (takeFocus) => DuplicateCard(
            data: widget.data,
            pair: pair,
            amountAfter: Money(
              minorAfterMerge(pair, records),
              currencyOf(pair.first.transaction),
            ),
            firstPurpose:
                transferOf(transfers, pair.first.transaction)?.assignment ??
                pair.first.transaction.assignment,
            accounts: shown.allAccounts,
            currency: currencyOf(pair.first.transaction),
            now: shown.now,
            timeZone: widget.timeZone,
            isOffline: isOffline,
            debts: debts,
            ledger: ledger,
            hasSecond: settings.hasSecondCurrency,
            isLaterWaiting: waiting.containsKey(pair.later.id),
            isLaterAwaited: pairs.any(
              (other) =>
                  other.item.isWaiting && other.later.id == pair.later.id,
            ),
            isLast: pair.item.id == _last?.id,
            onOpen: _handleOpen,
            onAnswer: () {
              takeFocus();
              _answered.add(pair.item.id);
              _last = (id: pair.item.id, isUndo: false);
            },
          ),
        ),
      for (final transaction in transactions)
        if (waiting.containsKey(transaction.id) ||
            decided.containsKey(transaction.id))
          _Place(
            key: ValueKey(transaction.id),
            builder: (takeFocus) {
              final currency = currencyOf(transaction);
              final isLast = transaction.id == _last?.id;
              final isUndo = isLast && _last!.isUndo;
              final isDecided = decided.containsKey(transaction.id);
              // After a lost answer the change can still come.
              final refusal = isLast && isUndo == isDecided && error != null
                  ? RefusalBlock(code: error.code, params: error.params)
                  : null;

              final transfer = transferOf(transfers, transaction);
              final purpose = transfer?.assignment;
              final saved = savedFor(transaction, shown);

              if (decided[transaction.id] case final choice?) {
                return DecidedCard(
                  transaction: transaction,
                  currency: currency,
                  showsCode: settings.showsCode(
                    currency,
                    purpose ?? transaction.assignment,
                  ),
                  choice: choice,
                  isLast: isLast,
                  isRunning: isRunning && isUndo,
                  refusal: refusal,
                  transfer: transfer,
                  debt: debts.linkedTo(transaction.id),
                  isDebtOff: transaction.assignment is Debt && !debts.isOn,
                  linked: ledger.linkedTo(transaction.assignment),
                  isSharedOff:
                      transaction.assignment?.sharedRecordId != null &&
                      !ledger.isOn,
                  isExchangeOff:
                      transaction.assignment is Exchange &&
                      !settings.hasSecondCurrency,
                  what: switch (purpose ?? transaction.assignment) {
                    FromGoal(:final goalId) => potName(texts, items, goalId),
                    FromCushion() => texts.savingsCushion,
                    ToSavings(splits: [final split]) => targetName(
                      texts,
                      items,
                      split.target,
                    ),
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
                currency: currency,
                timeZone: widget.timeZone,
                transaction: transaction,
                transfer: transfer,
                all: transactions,
                items: items,
                shown: shown,
                hasDebts: settings.hasDebts,
                hasSecond: settings.hasSecondCurrency,
                ledger: ledger,
                itemId: waiting[transaction.id],
              );

              final sorted = sortedBefore(transaction, records);
              final late = sorted == null
                  ? null
                  : lateFor(sorted, transactions, records);
              final account = shown.accounts
                  .where((account) => account.id == transaction.accountId)
                  .firstOrNull;

              return ReviewCard(
                summary: summaryOf(transaction),
                threshold: settings.thresholdIn(currency),
                isBusy: isRunning,
                isAgain: isUndo,
                undone: undoneText(texts, ledger, transaction),
                refusal: refusal,
                actions: _actionsOf(
                  texts,
                  subject,
                  running: isRunning && isLast && !isUndo
                      ? _decided[transaction.id]
                      : null,
                  takeFocus: takeFocus,
                ),
                onEdit:
                    transaction.correctable(
                          subject.otherSide,
                          subject.purpose,
                        ) ==
                        Correctable.nothing
                    ? null
                    : () =>
                          _handleEdit(transaction, subject.otherSide, currency),
                isSavedFor: saved != null,
                sorted: sorted,
                late: late,
                onOpenLate: late != null
                    ? () => _handleOpen(late.id)
                    : sorted != null && account != null
                    ? () => _handleOpenHistory(account)
                    : null,
              );
            },
          ),
      for (final item in unrecognized)
        if (waitingUnrecognized.contains(item.id))
          _unrecognized(
            context,
            item,
            shown,
            sources,
            templates,
            isBusy: isRunning,
          )
        else if (_entered.contains(item.id) ||
            // Another device can have been first, with a transaction.
            _dismissed.contains(item.id) && item.isDismissed)
          UnrecognizedDone(
            key: ValueKey(item.id),
            origin: _originOf(context, item, shown, sources),
            isEntered: _entered.contains(item.id),
            isLast: item.id == _last?.id,
          ),
    ];
  }

  Widget _unrecognized(
    BuildContext context,
    UnrecognizedItem item,
    FeedData shown,
    List<NotificationSource> sources,
    List<SavedTemplate> templates, {
    required bool isBusy,
  }) {
    final session = switch (AppScope.of(context).auth.state) {
      SignedIn(:final session) => session,
      _ => null,
    };
    final isOwn = session?.deviceId.value == item.deviceId;
    final isOffline = shown.offlineSince != null;
    final source = _sourceOf(item, sources);
    final origin = _originOf(context, item, shown, sources);

    return _Place(
      key: ValueKey(item.id),
      builder: (takeFocus) => UnrecognizedCard(
        data: widget.data,
        item: item,
        origin: origin,
        isOwn: isOwn,
        hasTemplate:
            isOwn && _templateOf(item, source, sources, templates) != null,
        isBusy: isBusy,
        onAccount:
            session == null ||
                !isOwn ||
                source == null ||
                source.accountId != null
            ? null
            : () => _handleAccount(session, source),
        onTemplate: isOffline || session == null
            ? null
            : (text) => _handleTemplate(session, item, source, text),
        onEnter: (text) => _handleEnter(item, source, text),
        onDismiss: isOffline
            ? null
            : (text) {
                takeFocus();
                _handleDismiss(item, origin, text);
              },
      ),
    );
  }

  /// Of the app: the one that it is read with, or one that waits for that. Not
  /// the one of another device: it would read differently there.
  static SavedTemplate? _templateOf(
    UnrecognizedItem item,
    NotificationSource? source,
    List<NotificationSource> sources,
    List<SavedTemplate> templates,
  ) =>
      templates.where((saved) => saved.id == source?.templateId).firstOrNull ??
      templates
          .where(
            (saved) =>
                saved.template.package == item.package &&
                sources.every((other) => other.templateId != saved.id),
          )
          .firstOrNull;

  /// Of the device that has caught it.
  static NotificationSource? _sourceOf(
    UnrecognizedItem item,
    List<NotificationSource> sources,
  ) => sources
      .where(
        (source) =>
            source.package == item.package && source.deviceId == item.deviceId,
      )
      .firstOrNull;

  String _originOf(
    BuildContext context,
    UnrecognizedItem item,
    FeedData shown,
    List<NotificationSource> sources,
  ) {
    final app = _sourceOf(item, sources)?.appLabel ?? item.package;
    final moment = inTimeZone(item.postedAt, widget.timeZone);

    return '$app, ${momentText(context, moment, shown.now)}';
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
      // For the others it is among the rest.
      if (subject.canBeExchange && !(subject.account?.isPrimary ?? true))
        step(openExchange, texts.exchange),
      if (!isWhole) step(openAssign, texts.assignElse),
      if (otherSide != null)
        (
          label: texts.reviewSeparate,
          onPressed: () =>
              _handleSeparate(transaction, otherSide, subject.currency),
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
