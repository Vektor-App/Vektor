import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/confirmed_payout.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../empty_state.dart';
import '../entry/entry_screen.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../plan/date_field.dart';
import '../plan/one_offs.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../step_bar.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'allocation_card.dart';
import 'allocation_result.dart';
import 'close_items.dart';
import 'confirmed_payout_screen.dart';
import 'inflow_choice.dart';
import 'item_amount_screen.dart';
import 'payout_data_builder.dart';
import 'payout_plan.dart';
import 'payout_text.dart';

enum _Step { income, none, close, share }

/// Why the dialog went back to a step after a refusal.
enum _Change { list, inflow }

/// The dialog of a payout (UC-9): what came, what the period leaves, where the
/// money goes. Every answer stays here until one `ConfirmPayout` at the end, so
/// leaving it changes nothing.
class ConfirmPayoutScreen extends StatefulWidget {
  const ConfirmPayoutScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.expected,
    required this.today,
    this.inflow,
    this.amount = '',
    this.isNone = false,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// The day of the payout, by which it is known.
  final LocalDate expected;

  /// When the dialog was opened.
  final LocalDate today;

  /// The transaction that looks like the payout.
  final AccountTransaction? inflow;

  /// Of the [inflow], as the field shows it.
  final String amount;

  /// The user has said that there will be no payout.
  final bool isNone;

  @override
  State<ConfirmPayoutScreen> createState() => _ConfirmPayoutScreenState();
}

class _ConfirmPayoutScreenState extends State<ConfirmPayoutScreen> {
  late var _step = widget.isNone ? _Step.none : _Step.income;
  late var _isNone = widget.isNone;

  late var _inflow = widget.inflow;
  late final _amount = TextEditingController(text: widget.amount);
  late var _day = _inflow?.occurredOn ?? widget.today;

  final _marks = <ItemRef, ClosingMarkKind>{};

  /// The server does not have them open any more, this device may not know why.
  final _settled = <ItemRef>{};

  final _edited = <ItemRef, Money>{};
  SavingsTarget? _target;
  final _part = TextEditingController();
  var _isPart = false;

  _Change? _change;
  ConfirmPayout? _sent;

  /// Of the button that has sent it.
  var _sentLabel = '';
  DomainError? _refusal;
  var _isSending = false;

  /// What the steps showed when the last command was sent.
  PayoutData? _asked;
  var _isUnconfirmed = false;

  @override
  void dispose() {
    _amount.dispose();
    _part.dispose();
    super.dispose();
  }

  /// Null on the first one: leaving it closes the dialog.
  _Step? _before(FeedView feed) => switch (_step) {
    _Step.income => null,
    _Step.none => widget.isNone ? null : _Step.income,
    _Step.close => _isNone ? _Step.none : _Step.income,
    _Step.share =>
      _hasList(feed)
          ? _Step.close
          : _isNone
          ? _Step.none
          : _Step.income,
  };

  /// The initial period closes without one.
  bool _hasList(FeedView feed) => feed.current.kind == PeriodKind.regular;

  void _go(_Step step) => setState(() => _step = step);

  /// What would have to be entered again.
  bool get _hasAnswers =>
      _marks.isNotEmpty ||
      _edited.isNotEmpty ||
      _target != null ||
      _part.text.isNotEmpty ||
      _amount.text != widget.amount ||
      _inflow?.id != widget.inflow?.id ||
      _day != (_inflow?.occurredOn ?? widget.today);

  Future<void> _handleLeave() async {
    final texts = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final leaves = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => LeaveFormScreen(
          warning: texts.payoutAnswersLost,
          text: texts.payoutAnswersLostText,
        ),
      ),
    );

    if (mounted && leaves == true) navigator.pop();
  }

  void _handleNext(FeedView feed) => setState(() {
    _change = null;
    _step = _step != _Step.close && _hasList(feed) ? _Step.close : _Step.share;
  });

  void _handleNone(bool isNone) => setState(() {
    _isNone = isNone;
    _step = isNone ? _Step.none : _Step.income;
  });

  void _handleInflow(AccountTransaction? inflow) => setState(() {
    _change = null;
    _inflow = inflow;
    if (inflow == null) return;

    _amount.text = moneyInputText(
      context,
      Money(inflow.minor, widget.currency),
    );
    _day = inflow.occurredOn;
  });

  Future<void> _handleEdit(CanSpendItem item, String name) async {
    final CanSpendItem(:id, :occurrence, :amount, :planned) = item;
    Money positive(Money amount) => Money(amount.minor.abs(), amount.currency);
    final ref = ItemRef(id, occurrence);
    final plan = positive(_edited.containsKey(ref) ? planned! : amount);
    final next = await Navigator.of(context).push(
      MaterialPageRoute<Money>(
        builder: (_) => ItemAmountScreen(
          name: name,
          amount: positive(amount),
          planned: plan,
        ),
      ),
    );
    if (next == null || !mounted) return;

    setState(() => next == plan ? _edited.remove(ref) : _edited[ref] = next);
  }

  Future<void> _submit(ConfirmPayout command, String label) async {
    // Sent again, it is what it was, whatever the feed offers by now.
    if (!identical(command, _sent)) _sentLabel = label;
    _sent = command;
    _refusal = null;

    try {
      await widget.data.submit(command);
    } on DomainError catch (error) {
      _refusal = error;
      rethrow;
    }
  }

  void _handleFailed({required bool isUnconfirmed}) {
    final DomainError(:code, :params) = _refusal!;
    final field = '${params['field']}';
    final change = field.startsWith('payload.closingMarks')
        ? _Change.list
        // Else another device has said "no payout": the answer on the screen
        // says so, and soon its payout is here.
        : field == 'payload.transactionId' ||
              code == DomainErrorCode.alreadyReviewed &&
                  field != 'payload.expectedDate'
        ? _Change.inflow
        : null;

    setState(() {
      _isSending = false;
      _isUnconfirmed = isUnconfirmed;
      _change = change;

      if (change == _Change.list) {
        final index = RegExp(r'\[(\d+)\]').firstMatch(field)?.group(1);
        final item = index == null
            ? null
            : _sent!.closingMarks.elementAtOrNull(int.parse(index))?.item;
        if (item != null) _settled.add(item);
        _step = _Step.close;
      } else if (change == _Change.inflow) {
        _inflow = null;
        _step = _Step.income;
      }
    });
  }

  /// The server keeps the first confirmation of a payout, whatever the next one
  /// says.
  Future<void> _handleDone() async {
    final payouts = await widget.data.payouts.first;
    final items = await widget.data.planItems.first;
    if (!mounted) return;

    if (payouts.any(_isMine)) {
      final texts = AppLocalizations.of(context);

      return closeWith(
        context,
        _addedText(texts, items) ?? texts.payoutConfirmed,
      );
    }

    setState(() => _isSending = false);
  }

  /// The transfer that is to make for the surplus. Null without one.
  String? _addedText(AppLocalizations texts, List<PlanItem> items) =>
      switch (_sent?.surplusTo) {
        Split(:final target, :final amount) => texts.payoutAdded(
          moneyText(context, amount),
          targetName(texts, items, target),
        ),
        null => null,
      };

  /// It was confirmed from this dialog.
  bool _isMine(ConfirmedPayout payout) =>
      payout.commandId != null && payout.commandId == _sent?.id.value;

  @override
  Widget build(BuildContext context) => OneOffBuilder(
    data: widget.data,
    builder: (_, oneOffs) => _buildSteps(oneOffs),
  );

  Widget _buildSteps(OneOffs? oneOffs) => PayoutDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, latest) {
      final texts = AppLocalizations.of(context);
      // What was asked must not change under the hand.
      final shown = _isSending ? _asked : latest;
      final header = BackHeader(title: texts.payoutConfirm);
      // Without them an event that was moved would have its old day.
      if (shown == null || oneOffs == null) {
        return ScreenLayout(
          header: header,
          children: [AppCard(child: Text(texts.devicesLoading))],
        );
      }

      final PayoutData(shown: feedData, :payouts) = shown;
      final feed = feedData.feed;
      final confirmed = payouts
          .where((payout) => payout.expected == widget.expected)
          .firstOrNull;

      if (confirmed != null) {
        return _Confirmed(
          data: widget.data,
          currency: widget.currency,
          timeZone: widget.timeZone,
          payout: confirmed,
          today: dayOf(feedData.now),
          isMine: _isMine(confirmed),
          surplus: _addedText(texts, shown.items),
        );
      }

      if (feed == null) {
        return ScreenLayout(
          header: header,
          children: [
            if (feedData.offlineSince != null) OfflineMark(shown: feedData),
            NoFeedBlock(
              isUnreadable: feedData.isUnreadable,
              data: widget.data,
              currency: widget.currency,
              timeZone: widget.timeZone,
            ),
          ],
        );
      }

      // The schedule was changed, or another payout is the next one.
      if (feed.canSpend.nextExpectedPayout != widget.expected) {
        return ScreenLayout(
          header: header,
          children: [
            EmptyState(title: texts.payoutMoved, text: texts.payoutMovedText),
          ],
        );
      }

      // Then the form asks itself.
      final isSent = _isSending || _isUnconfirmed;
      final before = isSent ? null : _before(feed);

      return PopScope(
        canPop: before == null && (isSent || !_hasAnswers),
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || isSent) return;

          before == null ? _handleLeave() : _go(before);
        },
        // Each step begins at its top.
        child: KeyedSubtree(
          key: ValueKey(_step),
          child: switch (_step) {
            _Step.income => _buildIncome(shown, feed),
            _Step.none => _buildNone(shown, feed),
            _Step.close => _buildClose(shown, feed, oneOffs),
            _Step.share => _buildShare(shown, feed, oneOffs),
          },
        ),
      );
    },
  );

  Widget _header(FeedView feed, String title, {String? subtitle}) {
    final hasList = _hasList(feed);

    return StepBar(
      step: switch (_step) {
        _Step.income || _Step.none => 1,
        _Step.close => 2,
        _Step.share => hasList ? 3 : 2,
      },
      count: hasList ? 3 : 2,
      title: title,
      subtitle: subtitle,
      // One step back, or out of the dialog.
      leading: BackArrow(onPressed: () => Navigator.of(context).maybePop()),
    );
  }

  List<Widget> _offline(FeedData shown) => [
    if (shown.offlineSince != null) ...[
      OfflineMark(shown: shown),
      WarningBlock(
        tone: Tone.info,
        title: AppLocalizations.of(context).payoutOffline,
      ),
    ],
  ];

  /// What came and when.
  Widget _buildIncome(PayoutData data, FeedView feed) {
    final texts = AppLocalizations.of(context);
    final PayoutData(:shown, :items, :transactions) = data;
    final ConfirmPayoutScreen(:currency, :timeZone, :expected) = widget;
    final today = dayOf(shown.now);
    final start = feed.current.start;
    final inflows = inflowsOf(
      transactions,
      shown.accounts,
      items,
      expected: expected,
      start: start,
    );
    final inflow = _inflow;
    final amount = AmountField.parse(_amount.text, currency);
    final hasAmount = amount != null && amount.minor > 0;
    final isFuture = _day.compareTo(today) > 0;
    final missing = !hasAmount
        ? texts.thresholdMissing
        : isFuture
        ? texts.payoutArrivedMissing
        : null;
    void handleNext() => _handleNext(feed);
    final button = MainButton(
      label: texts.continueAction,
      onPressed: missing == null ? handleNext : null,
    );
    final note = missing == null ? null : ButtonNote(missing);

    return ScreenLayout(
      header: _header(feed, texts.payoutConfirm),
      actions: [
        ?note,
        button,
        // Before the payday it can still come.
        if (expected.compareTo(today) <= 0)
          TextButton(
            onPressed: () => _handleNone(true),
            child: Text(texts.payoutNone),
          ),
      ],
      keyboardAction: button,
      keyboardNote: note,
      children: [
        ..._offline(shown),
        if (_change == _Change.inflow)
          WarningBlock(
            tone: Tone.warn,
            title: texts.payoutInflowUsed,
            text: texts.payoutInflowUsedText,
          ),
        SunBlock(
          child: AmountField(
            label: texts.payoutReceived,
            controller: _amount,
            currency: currency,
            isLarge: true,
            autofocus: inflow == null,
            hint: _expected(context, feed),
            onChanged: (_) => setState(() {}),
            onSubmitted: missing == null ? handleNext : null,
          ),
        ),
        AppCard(
          child: CardFields(
            children: [
              _InflowField(
                inflow: inflow == null
                    ? null
                    : PaymentExpense(
                        transaction: inflow,
                        accounts: shown.accounts,
                        currency: currency,
                        now: shown.now,
                        timeZone: timeZone,
                      ),
                note:
                    inflow != null &&
                        amount != null &&
                        amount.minor != inflow.minor
                    ? texts.payoutInflowDiffers
                    : null,
                onChoose:
                    inflows.isEmpty || inflow != null && inflows.length == 1
                    ? null
                    : () async {
                        final chosen = await chooseInflow(
                          context,
                          inflows: inflows,
                          accounts: shown.accounts,
                          currency: currency,
                          now: shown.now,
                          timeZone: timeZone,
                          selected: inflow?.id,
                        );
                        if (chosen != null && mounted) _handleInflow(chosen);
                      },
                onRemove: inflow == null ? null : () => _handleInflow(null),
              ),
              DateField(
                label: texts.payoutArrived,
                value: _day,
                today: today,
                first: start,
                hint: texts.payoutArrivedHint,
                error: isFuture ? texts.payoutArrivedFuture : null,
                onChanged: (day) => setState(() => _day = day),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNone(PayoutData data, FeedView feed) {
    final texts = AppLocalizations.of(context);
    final shown = data.shown;

    return ScreenLayout(
      header: _header(feed, texts.payoutNone),
      actions: [
        MainButton(
          label: texts.payoutNoneContinue,
          onPressed: () => _handleNext(feed),
        ),
        TextButton(
          onPressed: () => _handleNone(false),
          child: Text(texts.payoutNoneBack),
        ),
      ],
      children: [
        ..._offline(shown),
        WarningBlock(
          tone: Tone.info,
          title: texts.payoutNoneTitle,
          text: texts.payoutNoneText(
            dayText(context, _actual(feed), today: dayOf(shown.now)),
          ),
        ),
      ],
    );
  }

  /// What the period leaves (UC-9.2).
  Widget _buildClose(PayoutData data, FeedView feed, OneOffs oneOffs) {
    final texts = AppLocalizations.of(context);
    final PayoutData(:shown, :items) = data;
    final ConfirmPayoutScreen(:currency, :timeZone) = widget;
    final today = dayOf(shown.now);
    final plan = _planOf(data, feed);
    final open = _openOf(plan);
    final actual = plan.actual;
    final start = feed.current.start!;
    final last = dayBefore(actual);
    String text(LocalDate day) => dayText(context, day, today: today);
    final views = {for (final view in feed.savings) view.itemId: view};
    final firstContribution = open
        .where((item) => item.kind == PayoutDeductionKind.contributions)
        .firstOrNull;
    final notice = [
      ..._offline(shown),
      if (_change == _Change.list)
        Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.warn,
            title: texts.payoutListChanged,
            text: texts.payoutListChangedText,
          ),
        ),
      if (open.isNotEmpty)
        Text(
          texts.payoutCloseNote,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
    ];

    return ScreenLayout(
      header: _header(
        feed,
        texts.payoutClose,
        // Two payouts can come on one day.
        subtitle: last.compareTo(start) <= 0
            ? text(start)
            : texts.payoutDays(text(start), text(last)),
      ),
      actions: [
        MainButton(
          label: texts.continueAction,
          onPressed: () => _handleNext(feed),
        ),
      ],
      notice: notice.isEmpty ? null : CardGroup(children: notice),
      children: [
        if (open.isEmpty)
          EmptyState(
            title: texts.payoutAllMarked,
            text: texts.payoutAllMarkedText,
            isDone: true,
          ),
        for (final item in open)
          OpenItemCard(
            key: ValueKey(item.ref),
            item: item,
            plan: items,
            oneOffs: oneOffs,
            view: views[item.ref.itemId],
            mark: _marks[item.ref],
            today: today,
            actual: actual,
            hasHint: item == firstContribution,
            onMark: (mark) => setState(
              () => mark == null
                  ? _marks.remove(item.ref)
                  : _marks[item.ref] = mark,
            ),
            onTransfer: switch (views[item.ref.itemId]) {
              // No day of a period that is empty is before the new one.
              final view?
                  when shown.offlineSince == null &&
                      actual.compareTo(start) > 0 =>
                () => openTransfer(
                  context,
                  data: widget.data,
                  currency: currency,
                  timeZone: timeZone,
                  toId: view.accountId,
                  target: view.target,
                  amount: item.amount,
                  before: actual,
                ),
              _ => null,
            },
          ),
        if (plan.toReserve case final amount when amount.minor > 0)
          WarningBlock(
            tone: Tone.ok,
            icon: Icons.shield_outlined,
            title: texts.payoutToReserve(moneyText(context, amount)),
            text: texts.payoutToReserveText,
          ),
      ],
    );
  }

  /// Where the money goes (UC-9.3), and the only button that saves.
  Widget _buildShare(PayoutData data, FeedView feed, OneOffs oneOffs) {
    final texts = AppLocalizations.of(context);
    final PayoutData(:shown, :items) = data;
    final today = dayOf(shown.now);
    final plan = _planOf(data, feed);
    final amount = _received;
    final allocation = plan.allocation(
      amount,
      carried: {
        for (final OpenItem(:ref) in _openOf(plan))
          if (_marks[ref] == ClosingMarkKind.carried) ref,
      },
      edited: _edited,
    );
    final rooms = allocation == null || allocation.free.minor <= 0
        ? const <SavingsTarget, Money>{}
        : surplusRooms(
            plan.order,
            feed.savings,
            allocation.free,
            (view) => plan.roomOf(view, allocation),
          );
    final target = rooms.containsKey(_target)
        ? _target
        : rooms.keys.firstOrNull;
    final surplus = target == null
        ? null
        : surplusOf(room: rooms[target]!, isPart: _isPart, part: _part.text);
    Command Function(CommandId id) to({
      List<AllocationCut> cuts = const [],
      Split? surplusTo,
    }) =>
        (id) =>
            _command(id, plan, allocation, cuts: cuts, surplusTo: surplusTo);

    final cuts = allocation?.cuts ?? const <AllocationCut>[];
    final hasChoice = cuts.isNotEmpty || target != null;
    // Only what was sent can be sent again: another button may have done it.
    final sent = _isUnconfirmed ? _sent : null;
    final isMissing = sent == null && target != null && surplus == null;
    final command = sent != null
        ? (CommandId _) => sent
        : isMissing
        ? null
        : to(
            cuts: cuts,
            surplusTo: target == null ? null : Split(target, surplus!),
          );

    final label = cuts.isNotEmpty
        ? texts.payoutCutConfirm
        : target != null
        ? texts.payoutAddConfirm(
            moneyText(context, surplus ?? rooms[target]!),
            targetName(texts, items, target),
          )
        : texts.payoutConfirm;

    return CommandForm(
      data: widget.data,
      command: command,
      missing: isMissing ? texts.payoutPartMissing : null,
      send: (command) {
        final ConfirmPayout(:surplusTo, :deviations) = command as ConfirmPayout;

        return _submit(
          command,
          surplusTo != null || !hasChoice
              ? label
              : cuts.isEmpty
              ? texts.payoutLeaveConfirm
              : deviations.any(
                  (change) => cuts.any((cut) => cut.item == change.$1),
                )
              ? label
              : texts.payoutNoCuts,
        );
      },
      header: (_) => _header(
        feed,
        texts.payoutShareOut,
        subtitle: texts.payoutPeriodFrom(
          dayText(context, plan.actual, today: today),
        ),
      ),
      label: label,
      runningLabel: texts.saving,
      others: [
        if (hasChoice && !_isUnconfirmed)
          (
            label: cuts.isNotEmpty
                ? texts.payoutNoCuts
                : texts.payoutLeaveConfirm,
            command: to(),
            isFilled: false,
          ),
      ],
      unconfirmedText: texts.payoutUnconfirmed(_sentLabel),
      unconfirmedLeave: (_) => LeaveFormScreen(
        warning: texts.payoutLeaveWarning,
        text: texts.payoutLeaveWarningText,
      ),
      finalRefusal: (error) => switch (error.code) {
        DomainErrorCode.invalidPayload
            when '${error.params['field']}'.startsWith('payload.surplusTo') =>
          WarningBlock(
            tone: Tone.warn,
            title: texts.payoutSurplusChanged,
            text: texts.payoutSurplusChangedText,
          ),
        DomainErrorCode.alreadyReviewed => WarningBlock(
          tone: Tone.warn,
          title: texts.payoutNoneElsewhere,
          text: texts.payoutElsewhereText,
        ),
        DomainErrorCode.invalidPayload ||
        DomainErrorCode.notFound ||
        DomainErrorCode.closedPeriodsNotRewritten ||
        DomainErrorCode.futureDate => WarningBlock(
          tone: Tone.bad,
          title: texts.payoutRefused,
          text: texts.payoutRefusedText,
        ),
        _ => null,
      },
      onSubmit: () {
        _isSending = true;
        _asked = data;
      },
      onFailed: _handleFailed,
      onDone: _handleDone,
      builder: (_, _) => [
        // What to do now is seen together with the button for it.
        if (!_isUnconfirmed)
          ..._offline(shown)
        else if (shown.offlineSince != null)
          OfflineMark(shown: shown),
        AllocationSum(
          label: _isNone ? texts.payoutNone : texts.payoutYouReceived,
          amount: amount,
          note: _expected(context, feed),
          allocation: allocation,
        ),
        if (!_isUnconfirmed)
          if (allocation == null)
            WarningBlock(
              tone: Tone.info,
              title: texts.payoutNoForecast,
              text: texts.payoutNoForecastText,
            )
          else ...[
            AllocationResult(allocation: allocation),
            if (target != null)
              SurplusField(
                rooms: rooms,
                plan: items,
                chosen: target,
                part: _part,
                isPart: _isPart,
                onChoose: (target) => setState(() => _target = target),
                onPart: (isPart) => setState(() => _isPart = isPart),
                onChanged: () => setState(() {}),
              ),
            CardGroup(
              children: [
                // In line with the texts above it, which have no card either.
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.screenEdge,
                  ),
                  child: AtMost.of(
                    Text(
                      texts.payoutEditHint,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                AllocationCard(
                  allocation: allocation,
                  plan: items,
                  oneOffs: oneOffs,
                  onEdit: _handleEdit,
                ),
              ],
            ),
          ],
      ],
    );
  }

  Money get _received => _isNone
      ? Money(0, widget.currency)
      : AmountField.parse(_amount.text, widget.currency)!;

  /// The first day of the new period. Without a payout it is the payday, but
  /// not before this period.
  LocalDate _actual(FeedView feed) {
    if (!_isNone) return _day;

    final start = feed.current.start;

    return start != null && widget.expected.compareTo(start) < 0
        ? start
        : widget.expected;
  }

  PayoutPlan _planOf(PayoutData data, FeedView feed) => PayoutPlan(
    feed: feed,
    items: data.items,
    accounts: data.shown.accounts,
    inflowId: _isNone ? null : _inflow?.id,
    marks: data.marks,
    transfers: data.transfers,
    savingsEvents: data.savingsEvents,
    transactions: data.transactions,
    timeZone: widget.timeZone,
    expected: widget.expected,
    actual: _actual(feed),
  );

  List<OpenItem> _openOf(PayoutPlan plan) => [
    for (final item in plan.openItems)
      if (!_settled.contains(item.ref)) item,
  ];

  ConfirmPayout _command(
    CommandId id,
    PayoutPlan plan,
    AllocationView? allocation, {
    required List<AllocationCut> cuts,
    required Split? surplusTo,
  }) {
    final amounts = {
      for (final PayoutDeduction(:items) in allocation?.deductions ?? const [])
        for (final CanSpendItem(:id, :occurrence) in items)
          ItemRef(id, occurrence): ?_edited[ItemRef(id, occurrence)],
      for (final AllocationCut(:item, :to) in cuts) item: to,
    };

    return ConfirmPayout(
      id,
      expectedDate: widget.expected,
      amount: _received,
      actualDate: plan.actual,
      transactionId: _isNone ? null : _inflow?.id,
      noPayout: _isNone,
      closingMarks: [
        for (final OpenItem(:ref, :canBeCarried) in _openOf(plan))
          if (_marks[ref] case final mark?
              when canBeCarried || mark != ClosingMarkKind.carried)
            ClosingMark(ref, mark),
      ],
      deviations: [
        for (final MapEntry(key: item, value: amount) in amounts.entries)
          (item, SetAmount(amount)),
      ],
      surplusTo: surplusTo,
    );
  }

  String? _expected(BuildContext context, FeedView feed) =>
      switch (feed.payouts.firstOrNull) {
        PayoutView(:final expectedDate, :final income)
            when expectedDate == widget.expected =>
          expectedText(context, income),
        _ => null,
      };
}

/// The transaction of the payout, or that none is recorded.
class _InflowField extends StatelessWidget {
  const _InflowField({
    required this.inflow,
    required this.note,
    required this.onChoose,
    required this.onRemove,
  });

  final Widget? inflow;
  final String? note;

  /// Null: there is nothing else to choose.
  final VoidCallback? onChoose;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        Semantics(
          header: true,
          child: WholeWords(texts.payoutInflow, style: textTheme.titleMedium!),
        ),
        inflow ??
            Text(
              onChoose == null
                  ? texts.payoutInflowNone
                  : texts.payoutInflowNotChosen,
              style: muted,
            ),
        if (note case final note?) Text(note, style: muted),
        if (onChoose != null || onRemove != null)
          Wrap(
            children: [
              if (onChoose != null)
                TextButton(
                  onPressed: onChoose,
                  child: Text(
                    inflow == null
                        ? texts.paymentChoose
                        : texts.paymentChooseOther,
                  ),
                ),
              if (onRemove != null)
                TextButton(
                  onPressed: onRemove,
                  child: Text(texts.payoutInflowRemove),
                ),
            ],
          ),
      ],
    );
  }
}

/// This payout is confirmed already, here or on another device.
class _Confirmed extends StatelessWidget {
  const _Confirmed({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.payout,
    required this.today,
    required this.isMine,
    required this.surplus,
  });

  final UserData data;
  final Currency currency;
  final String timeZone;
  final ConfirmedPayout payout;
  final LocalDate today;

  /// It says what was sent from here.
  final bool isMine;

  /// What has to be transferred for it.
  final String? surplus;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final amount = Money(payout.amount, currency);
    final day = dayText(context, payout.actual, today: today);

    return ScreenLayout(
      header: BackHeader(title: texts.payoutConfirm),
      actions: [
        MainButton(
          label: texts.payoutOpen,
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => ConfirmedPayoutScreen(
                data: data,
                currency: currency,
                timeZone: timeZone,
              ),
            ),
          ),
        ),
      ],
      children: [
        Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: isMine ? Tone.ok : Tone.warn,
            title: isMine
                ? texts.payoutConfirmed
                : amount.minor == 0
                ? texts.payoutNoneElsewhere
                : texts.payoutElsewhere,
            text: [
              amount.minor == 0
                  ? texts.payoutElsewhereNone(day)
                  : texts.payoutElsewhereAmount(
                      moneyText(context, amount),
                      day,
                    ),
              if (!isMine) texts.payoutElsewhereText else ?surplus,
            ].join(' '),
          ),
        ),
      ],
    );
  }
}
