import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../history/became_text.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../plan/plan_note.dart';
import '../plan/reason_field.dart';
import '../savings/close_pot_screen.dart';
import '../savings/savings_text.dart';
import '../savings/savings_used.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'status_line.dart';

/// What the money was spent on, for the head of the [SpendScreen].
typedef Spending = ({
  /// The transaction, when it is recorded already.
  String? id,
  String name,

  /// Above 0.
  Money amount,

  /// It left.
  String accountId,
  String accountName,
  LocalDate day,
});

/// What was said and saved, and when the cushion is full again after it.
typedef SavedSpending = ({Assignment assignment, LocalDate? fullOn});

/// Which savings pot the money of an expense or of a transfer was taken from, or
/// that it was the cushion, with the reason. Closes with a [SavedSpending]
/// (UC-11).
class SpendScreen extends StatefulWidget {
  const SpendScreen({
    required this.data,
    required this.timeZone,
    required this.spending,
    required this.savings,
    required this.command,
    this.assignment,
    this.target,
    this.after,
    this.note,
    this.done,
    this.onMayBeSaved,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Spending spending;

  /// Of every account.
  final List<SavingsView> savings;

  /// Saves where the money comes from.
  final Command Function(CommandId id, Assignment assignment) command;

  /// What was said before.
  final Assignment? assignment;

  /// What is chosen at first.
  final SavingsTarget? target;

  /// Goes after the [command]: the other side of a transfer.
  final Command? after;

  /// What else the user has to do.
  final String? note;

  /// Says that it is saved. Null: the screen below shows it.
  final String? done;

  /// Whether something new may be recorded, see `SplitScreen.onMayBeSaved`. Null:
  /// it is there already.
  final ValueChanged<bool>? onMayBeSaved;

  @override
  State<SpendScreen> createState() => _SpendScreenState();
}

class _SpendScreenState extends State<SpendScreen> {
  late final _reason = TextEditingController(
    text: switch (widget.assignment) {
      FromCushion(:final reason) => reason,
      _ => '',
    },
  );
  late var _target = switch (widget.assignment) {
    FromGoal(:final goalId) => SavingsTarget.goal(goalId),
    FromCushion() => SavingsTarget.cushion,
    _ =>
      widget.target ??
          switch (_potsOf(widget.savings)) {
            [final only] => only.target,
            _ => null,
          },
  };

  /// What was sent, while the answer is not known: the numbers have changed
  /// already, and the goal can be gone. `before` is what the savings had.
  ({Widget? effect, Assignment saved, List<SavingsEvent> before})? _sent;

  /// The money can come only from the account that it left.
  List<SavingsView> _potsOf(List<SavingsView> savings) => [
    for (final view in savings)
      if (view.accountId == widget.spending.accountId) view,
  ];

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send(Command command) async {
    final SpendScreen(:data, :after) = widget;
    await data.submit(command);
    if (after == null) return;

    try {
      await data.submit(after);
    } on ServerUnavailable {
      rethrow;
    } on DomainError catch (error) {
      // The first one is saved: only the same two may be sent again.
      if (undecidedCodes.contains(error.code)) throw const ServerUnavailable();

      // The other account is gone, and its balance with it.
    }
  }

  Future<void> _handleDone() async {
    final (effect: _, :saved, :before) = _sent!;
    final SpendScreen(:data, :timeZone, :done) = widget;
    final texts = AppLocalizations.of(context);
    if (saved is! FromCushion) {
      final result = (assignment: saved, fullOn: null);

      return done == null
          ? Navigator.of(context).pop<SavedSpending>(result)
          : closeWith(context, done, result);
    }

    final known = {for (final event in before) event.id};
    final events = await data.savingsEvents.first;
    if (!mounted) return;

    final day = events
        .where((event) => !event.isCancel && !known.contains(event.id))
        .firstOrNull
        ?.recoveryDate;
    final today = dayOf(inTimeZone(data.now(), timeZone));
    final result = (assignment: saved, fullOn: day);
    if (done == null) return Navigator.of(context).pop<SavedSpending>(result);

    closeWith(
      context,
      day == null
          ? done
          : texts.spendSavedFull(dayText(context, day, today: today)),
      result,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, items) => StreamBuilder(
        stream: data.savingsEvents,
        builder: (_, events) => StreamBuilder(
          stream: data.transfers,
          builder: (_, transfers) => StreamBuilder(
            stream: data.transactions,
            builder: (_, transactions) => StreamBuilder(
              stream: data.feed,
              builder: (context, feed) => switch ((
                items.data,
                events.data,
                transfers.data,
                transactions.data,
              )) {
                (
                  final items?,
                  final events?,
                  final transfers?,
                  final transactions?,
                ) =>
                  _build(
                    context,
                    feed.data?.view?.savings ?? widget.savings,
                    items,
                    events,
                    transfers,
                    {for (final side in transactions) side.id: side},
                  ),
                // Without all of them the pot would look empty.
                _ => ScreenLayout(
                  header: BackHeader(
                    title: AppLocalizations.of(context).spendTitle,
                  ),
                  children: [
                    AppCard(
                      child: Text(AppLocalizations.of(context).devicesLoading),
                    ),
                  ],
                ),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(
    BuildContext context,
    List<SavingsView> savings,
    List<PlanItem> items,
    List<SavingsEvent> events,
    List<Transfer> transfers,
    Map<String, AccountTransaction> transactions,
  ) {
    final texts = AppLocalizations.of(context);
    final SpendScreen(
      :data,
      :timeZone,
      :spending,
      :command,
      :assignment,
      :note,
      :onMayBeSaved,
    ) = widget;
    final (:id, :name, :amount, accountId: _, :accountName, :day) = spending;
    final own = takenOf(
      events,
      transfers,
    ).where((event) => event.transactionId == id).firstOrNull;
    int availableIn(SavingsView view) => availableFor(
      day,
      view.target,
      now: view.accumulated.minor,
      own: own,
      events: events,
      transfers: transfers,
      transactions: transactions,
      timeZone: timeZone,
    );

    final pots = _potsOf(savings);
    final target = _target;
    final isCushion = target != null && target.itemId == null;
    final view = pots.where((view) => view.target == target).firstOrNull;
    final reason = _reason.text.trim();
    final next = view == null
        ? null
        : isCushion
        ? FromCushion(reason)
        : FromGoal(view.itemId);
    final missing = next == null
        ? texts.spendTargetMissing
        : isCushion && reason.isEmpty
        ? texts.spendReasonMissing
        : isCushion && reason.length > 1000
        ? texts.planReasonRefused
        : switch (assignment) {
            FromCushion(reason: final was) when isCushion && was == reason =>
              texts.planUnchanged,
            FromGoal(:final goalId) when goalId == target!.itemId =>
              texts.planUnchanged,
            _ => null,
          };

    final today = dayOf(inTimeZone(data.now(), timeZone));
    final effect =
        _sent?.effect ??
        (view == null
            ? null
            : _Effect(
                view: view,
                name: targetName(texts, items, view.target),
                amount: amount,
                available: Money(availableIn(view), amount.currency),
                own: own?.target == target ? own!.amount : 0,
                day: dayText(context, day, today: today),
                reason: isCushion
                    ? ReasonField(
                        controller: _reason,
                        error: null,
                        onChanged: () => setState(() {}),
                      )
                    : null,
              ));

    return CommandForm(
      data: data,
      send: _send,
      command: missing == null ? (id) => command(id, next!) : null,
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: texts.spendTitle,
      ),
      label: isCushion
          ? texts.spendWithdraw(moneyText(context, amount))
          : texts.save,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      unconfirmedText: onMayBeSaved == null ? null : texts.splitUnconfirmed,
      unconfirmedLeave: onMayBeSaved == null
          ? null
          : (_) => LeaveFormScreen(
              warning: texts.spendLeaveWarning,
              text: texts.transferLeaveWarningText,
            ),
      onSubmit: () {
        setState(
          // Sent again, it is what it was.
          () => _sent ??= (effect: effect, saved: next!, before: events),
        );
        onMayBeSaved?.call(true);
      },
      onFailed: ({required isUnconfirmed}) {
        // Else the fields can be changed again.
        if (!isUnconfirmed || onMayBeSaved == null) {
          setState(() => _sent = null);
        }

        onMayBeSaved?.call(isUnconfirmed);
      },
      finalRefusal: (error) => error.code == DomainErrorCode.savingsUsed
          ? SavingsUsedBlock(
              data: data,
              ids: error.params['list'],
              savings: savings,
            )
          : planRefusal(texts, error),
      onDone: _handleDone,
      builder: (_, _) => [
        SunBlock(
          child: Builder(
            builder: (context) {
              final textTheme = Theme.of(context).textTheme;

              return MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(name, style: textTheme.titleMedium),
                    MainNumber(amount: amount, style: textTheme.displayMedium),
                    Text(
                      texts.splitFrom(
                        accountName,
                        dayText(context, day, today: today),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final pot in pots)
                ChoiceOption(
                  label: targetName(texts, items, pot.target),
                  note: texts.spendAccumulated(
                    moneyText(
                      context,
                      own?.target == pot.target
                          ? Money(
                              pot.accumulated.minor - own!.amount,
                              amount.currency,
                            )
                          : pot.accumulated,
                    ),
                  ),
                  isSelected: pot.target == target,
                  onTap: () => setState(() => _target = pot.target),
                ),
            ],
          ),
        ),
        ?effect,
        if (note != null) WarningBlock(tone: Tone.info, title: note),
      ],
    );
  }
}

/// What it does to the goal or to the cushion.
class _Effect extends StatelessWidget {
  const _Effect({
    required this.view,
    required this.name,
    required this.amount,
    required this.available,
    required this.own,
    required this.day,
    required this.reason,
  });

  final SavingsView view;
  final String name;

  /// Of the purchase.
  final Money amount;

  /// The most that can be taken for it.
  final Money available;

  /// What this purchase has taken before, below 0.
  final int own;
  final String day;

  /// The field for it.
  final Widget? reason;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final currency = amount.currency;
    final isCushion = view.target.itemId == null;
    final was = Money(view.accumulated.minor - own, currency);
    final taken = (amount - available).isNegative ? amount : available;
    final became = was - taken;
    final rest = amount - taken;
    final isLower =
        was.minor >= view.size.minor && became.minor < view.size.minor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              ?reason,
              EndLine(
                label: name,
                style: textTheme.bodyMedium!,
                end: BecameText(
                  was: moneyText(context, was),
                  became: moneyText(context, became),
                  style: textTheme.bodyLarge!,
                ),
              ),
              if (isCushion && isLower)
                StatusLine(
                  was: texts.savingsFull,
                  became: texts.savingsRecovering,
                ),
              if (isCushion && became.minor < view.size.minor)
                Text(texts.spendFullLater, style: textTheme.bodySmall),
            ],
          ),
        ),
        if (rest.minor > 0)
          WarningBlock(
            tone: Tone.warn,
            title: became.minor > 0
                ? texts.spendLate(
                    day,
                    moneyText(context, taken),
                    moneyText(context, rest),
                  )
                : isCushion
                ? texts.spendAboveCushion(moneyText(context, rest))
                : texts.spendAbove(moneyText(context, rest)),
          ),
      ],
    );
  }
}

/// Whether the money of [debit] can have come from a goal or from the cushion:
/// it left their account, and has no other meaning than a transfer. What a
/// difference was is recorded first.
/// [assignment] is what was said about it.
bool canBeTaken(
  AccountTransaction debit,
  Assignment? assignment,
  List<SavingsView> savings,
) =>
    debit.minor < 0 &&
    debit.kind != TransactionKind.discrepancy &&
    savings.any((view) => view.accountId == debit.accountId) &&
    switch (assignment) {
      null ||
      Everyday() ||
      LargeOther() ||
      OwnTransfer() ||
      FromGoal() ||
      FromCushion() => true,
      _ => false,
    };

/// Asks where the money of [debit] came from, and after that whether to close the
/// goal that it has emptied. Gives what is saved.
Future<Assignment?> openSpend(
  BuildContext context, {
  required UserData data,
  required Currency currency,
  required String timeZone,
  required AccountTransaction debit,
  required String name,
  required FeedData shown,
  required Assignment? assignment,

  /// The account that the money left, when only the other side is known.
  String? fromId,

  /// Not when another device was faster.
  bool isReview = false,
}) async {
  final navigator = Navigator.of(context);
  final accountId = fromId ?? debit.accountId;
  final saved = await navigator.push(
    MaterialPageRoute<SavedSpending>(
      builder: (context) => SpendScreen(
        data: data,
        timeZone: timeZone,
        spending: (
          id: debit.id,
          name: name,
          amount: Money(debit.minor.abs(), currency),
          accountId: accountId,
          accountName: accountName(
            AppLocalizations.of(context),
            shown.allAccounts,
            accountId,
          ),
          day: debit.occurredOn,
        ),
        savings: shown.feed?.savings ?? const [],
        assignment: assignment,
        command: (id, assignment) => Assign(
          id,
          transactionId: debit.id,
          assignment: assignment,
          expectStatus: isReview ? ExpectedStatus.waiting : null,
        ),
        done: isReview ? null : AppLocalizations.of(context).spendSaved,
      ),
    ),
  );
  if (saved != null) {
    await offerClosing(navigator, data, saved.assignment, timeZone: timeZone);
  }

  return saved?.assignment;
}
