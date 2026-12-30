import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../empty_state.dart';
import '../screen_layout.dart';
import 'income_fields.dart';
import 'income_input.dart';
import 'plan_item_name.dart';
import 'schedule_fields.dart';

/// What the user has set up of the payouts. Null: not yet.
typedef _Saved = ({PlanItem? schedule, PlanItem? income});

/// The first payout schedule and expected income: the last step of the setup and
/// a screen of its own. Asks only for what there is none of yet.
class PayoutForm extends StatefulWidget {
  const PayoutForm({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.header,
    this.setupStep,
    this.onDone,
    this.above,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final Widget Function(bool isRunning) header;

  /// The step of the setup after it, also without payouts. Null outside the
  /// setup.
  final SetupStep? setupStep;

  /// Closes the screen by default.
  final VoidCallback? onDone;

  /// Not above the fields: they and the buttons take a whole phone.
  final Widget? above;

  @override
  State<PayoutForm> createState() => _PayoutFormState();
}

class _PayoutFormState extends State<PayoutForm> {
  final _income = IncomeInput();
  int? _day;
  String? _accountId;

  /// The last one that was sent. With the same id it is not applied twice.
  AddPlanItem? _schedule;

  /// What there was when the button was pressed: until everything is saved, the
  /// screen does not change.
  _Saved? _sending;

  @override
  void dispose() {
    _income.dispose();
    super.dispose();
  }

  bool get _isSetup => widget.setupStep != null;

  Command _done(CommandId id) =>
      UpdateSettings(id, setupStep: widget.setupStep);

  /// Everything that is missing, one after another.
  Future<void> _handleSend(Command command, AddPlanItem? schedule) async {
    final data = widget.data;

    if (command is AddPlanItem) {
      if (schedule != null) {
        if ('${_schedule?.data.toJson()}' != '${schedule.data.toJson()}') {
          _schedule = schedule;
        }

        await data.submit(_schedule!);
      }

      await data.submit(command);
      if (!_isSetup) return;

      command = _done(data.newCommandId());
    }

    await data.submit(command);
  }

  @override
  Widget build(BuildContext context) {
    final PayoutForm(:data, :header, :above) = widget;

    return StreamBuilder(
      stream: data.accounts,
      builder: (_, accounts) => StreamBuilder(
        stream: data.planItems,
        builder: (context, planItems) {
          final list = accounts.data;
          final items = planItems.data;

          return list == null || items == null
              ? ScreenLayout(header: header(false), children: [?above])
              : _buildForm(context, [
                  // The plan is in the primary currency.
                  for (final account in list)
                    if (account.isPrimary) account,
                ], items);
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    List<Account> accounts,
    List<PlanItem> items,
  ) {
    final texts = AppLocalizations.of(context);
    final PayoutForm(:data, :currency, :header, :onDone, :above) = widget;
    final isSetup = _isSetup;
    final today = dayOf(inTimeZone(data.now(), widget.timeZone));
    final saved = (
      schedule: planItemOf<IncomeSchedule>(items, today),
      income: planItemOf<ExpectedIncome>(items, today),
    );
    final (:schedule, :income) = _sending ?? saved;
    final later = isSetup
        ? (label: texts.setupIncomeLater, command: _done, isFilled: false)
        : null;
    final isDone = schedule != null && income != null;

    if (accounts.isEmpty && !isDone) {
      return _NoAccount(
        data: data,
        currency: currency,
        header: header,
        later: later,
        onDone: onDone,
        above: above,
      );
    }

    if (isDone) {
      return CommandForm(
        data: data,
        command: isSetup ? _done : null,
        missing: isSetup ? null : texts.payoutsAreSetUp,
        header: header,
        label: isSetup ? texts.continueAction : texts.save,
        runningLabel: texts.saving,
        onDone: onDone,
        builder: (_, _) => [?above],
      );
    }

    final account =
        accounts.where((account) => account.id == _accountId).firstOrNull ??
        accounts
            .where((account) => account.type == AccountType.everyday)
            .firstOrNull ??
        accounts.first;
    final day = _day;
    final newSchedule = schedule != null || day == null
        ? null
        : IncomeSchedule(day: day, accountId: account.id);
    final missing = schedule == null && day == null
        ? texts.payoutDayMissing
        : income == null
        ? _income.missing(texts, currency)
        : null;
    AddPlanItem add(CommandId id, PlanItemData data) =>
        AddPlanItem(id, data: data, effectiveFrom: today);

    return CommandForm(
      data: data,
      send: (command) => _handleSend(
        command,
        income != null || newSchedule == null
            ? null
            : add(data.newCommandId(), newSchedule),
      ),
      command: missing != null
          ? null
          : (id) => add(
              id,
              income == null ? _income.read(currency)! : newSchedule!,
            ),
      missing: missing,
      header: header,
      label: isSetup ? texts.continueAction : texts.save,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      others: [?later],
      onDone: onDone,
      onSubmit: () => _sending = saved,
      onFailed: ({required isUnconfirmed}) => setState(() => _sending = null),
      builder: (_, _) => [
        if (schedule == null)
          AppCard(
            child: ScheduleFields(
              day: day,
              account: account,
              accounts: accounts,
              onDay: (day) => setState(() => _day = day),
              onAccount: (id) => setState(() => _accountId = id),
            ),
          ),
        if (income == null)
          AppCard(
            child: IncomeFields(
              input: _income,
              currency: currency,
              onChanged: () => setState(() {}),
            ),
          ),
      ],
    );
  }
}

/// The payouts need an account first.
class _NoAccount extends StatelessWidget {
  const _NoAccount({
    required this.data,
    required this.currency,
    required this.header,
    required this.later,
    required this.onDone,
    required this.above,
  });

  final UserData data;
  final Currency currency;
  final Widget Function(bool isRunning) header;

  /// Null outside the setup.
  final OtherCommand? later;
  final VoidCallback? onDone;
  final Widget? above;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    void handleAdd() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AccountFormScreen(data: data, currency: currency),
      ),
    );
    final note = EmptyState(
      title: texts.payoutsNeedAccount,
      text: texts.payoutsNeedAccountText,
    );

    return switch (later) {
      null => ScreenLayout(
        header: header(false),
        actions: [MainButton(label: texts.addAccount, onPressed: handleAdd)],
        children: [note],
      ),
      (:final label, :final command, isFilled: _) => CommandForm(
        data: data,
        command: command,
        header: header,
        label: label,
        runningLabel: texts.saving,
        mainAction: (label: texts.addAccount, onPressed: handleAdd),
        onDone: onDone,
        builder: (_, _) => [?above, note],
      ),
    };
  }
}
