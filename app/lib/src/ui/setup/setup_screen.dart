import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/settings.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../accounts/account_list.dart';
import '../accounts/delete_account_screen.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../control.dart';
import '../day_text.dart';
import '../plan/payout_form.dart';
import '../screen_layout.dart';
import '../settings/threshold_form.dart';
import '../step_bar.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'basics_step.dart';
import 'modules_step.dart';
import 'notifications_step.dart';

/// Shows the step that the account is at. A saved step comes back through the
/// replica and opens the next one, so the setup goes on where it was left, also
/// on another device and after "back".
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    required this.data,
    required this.settings,
    this.onConnect,
    super.key,
  });

  final UserData data;
  final Settings settings;

  /// Connects the notifications. Null where none are read: there is no such
  /// step.
  final VoidCallback? onConnect;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  List<SetupStep> get _steps => [
    SetupStep.language,
    SetupStep.modules,
    SetupStep.accounts,
    SetupStep.threshold,
    SetupStep.income,
    if (widget.onConnect != null) SetupStep.notifications,
  ];

  /// Another device can have offered the notifications already.
  SetupStep get _open => switch (widget.settings.openStep) {
    SetupStep.notifications when widget.onConnect == null => SetupStep.income,
    final step => step,
  };

  /// What it was opened at.
  late final _first = _open;

  /// One before the open step, after "back". Null: the open one.
  SetupStep? _earlier;
  var _hasMoved = false;

  /// Only on this screen: what is saved does not go back.
  void _show(int index) => setState(() {
    final isOpen = index >= _steps.indexOf(_open);
    _earlier = isOpen ? null : _steps[index];
    _hasMoved = true;
  });

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final SetupScreen(:data, :settings) = widget;
    final steps = _steps;
    final open = _open;
    final earlier = _earlier;
    final step = earlier ?? open;
    final index = steps.indexOf(step);
    // An earlier step saves its values, but not itself as the last one.
    final nextStep = earlier == null
        ? steps.elementAtOrNull(index + 1) ?? SetupStep.done
        : null;
    void handleBack() => _show(index - 1);
    // Without "back" the replica opens the next step.
    void handleDone() {
      if (earlier != null) _show(index + 1);
    }

    Widget Function(bool) header(String title, [String? subtitle]) =>
        (isRunning) => _StepHeader(
          index: index,
          count: steps.length,
          title: title,
          subtitle: subtitle,
          isRunning: isRunning,
          onBack: index == 0 ? null : handleBack,
        );
    final resumed = step == _first && !_hasMoved && step != SetupStep.language
        ? WarningBlock(
            tone: Tone.ok,
            title: texts.setupResumed,
            text: texts.setupResumedText,
          )
        : null;

    return switch (step) {
      SetupStep.modules => ModulesStep(
        key: ValueKey(step),
        data: data,
        modules: settings.modules,
        header: header(texts.setupModules, texts.setupModulesText),
        nextStep: nextStep,
        onDone: handleDone,
        above: resumed,
      ),
      SetupStep.accounts => _AccountsStep(
        key: ValueKey(step),
        data: data,
        currency: settings.primaryCurrency!,
        timeZone: settings.timeZone!,
        header: header(texts.setupAccounts, texts.setupAccountsText),
        nextStep: nextStep,
        onDone: handleDone,
        above: resumed,
      ),
      SetupStep.threshold => ThresholdForm(
        key: ValueKey(step),
        data: data,
        currency: settings.primaryCurrency!,
        threshold: settings.threshold,
        header: header(texts.setupThreshold),
        label: texts.continueAction,
        nextStep: nextStep,
        onDone: handleDone,
        above: resumed,
        below: resumed != null
            ? null
            : WarningBlock(
                tone: Tone.info,
                icon: Icons.inbox_outlined,
                title: texts.setupThresholdNote,
                text: texts.setupThresholdNoteText,
              ),
      ),
      SetupStep.income => PayoutForm(
        key: ValueKey(step),
        data: data,
        currency: settings.primaryCurrency!,
        timeZone: settings.timeZone!,
        header: header(texts.setupIncome),
        setupStep: nextStep ?? steps[index + 1],
        onDone: handleDone,
        above: resumed,
      ),
      SetupStep.notifications => NotificationsStep(
        key: ValueKey(step),
        data: data,
        header: header(texts.setupNotifications),
        onConnect: widget.onConnect!,
      ),
      _ => BasicsStep(
        key: ValueKey(step),
        data: data,
        settings: settings,
        header: header,
        nextStep: nextStep,
        onDone: handleDone,
      ),
    };
  }
}

/// The back button of the system does the same as the arrow. The app does not
/// close while a step is being saved.
class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.index,
    required this.count,
    required this.title,
    required this.subtitle,
    required this.isRunning,
    required this.onBack,
  });

  final int index;
  final int count;
  final String title;
  final String? subtitle;
  final bool isRunning;

  /// Null on the first step.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !isRunning && onBack == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !isRunning) onBack?.call();
    },
    child: StepBar(
      step: index + 1,
      count: count,
      title: title,
      subtitle: subtitle,
      leading: onBack == null
          ? null
          : BackArrow(onPressed: isRunning ? null : onBack),
    ),
  );
}

/// Without accounts the main button adds one.
class _AccountsStep extends StatelessWidget {
  const _AccountsStep({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.header,
    required this.nextStep,
    required this.onDone,
    required this.above,
    super.key,
  });

  final UserData data;
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final Widget Function(bool isRunning) header;

  /// Null after "back": there is nothing to save.
  final SetupStep? nextStep;
  final VoidCallback onDone;
  final Widget? above;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    void handleAdd() => open(AccountFormScreen(data: data, currency: currency));

    return AccountsBuilder(
      data: data,
      builder: (context, accounts, balances) {
        if (accounts == null) {
          return ScreenLayout(header: header(false), children: [?above]);
        }

        final isEmpty = accounts.isEmpty;
        final label = isEmpty ? texts.addAccountLater : texts.continueAction;
        final list = isEmpty
            ? AppCard(child: Text(texts.accountsNone))
            : _Accounts(
                accounts: accounts,
                balances: balances,
                now: inTimeZone(data.now(), timeZone),
                timeZone: timeZone,
                onAdd: handleAdd,
                onDelete: (account) => open(
                  DeleteAccountScreen(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                    account: account,
                  ),
                ),
              );

        if (nextStep == null) {
          return ScreenLayout(
            header: header(false),
            actions: isEmpty
                ? [
                    MainButton(label: texts.addAccount, onPressed: handleAdd),
                    TextButton(onPressed: onDone, child: Text(label)),
                  ]
                : [MainButton(label: label, onPressed: onDone)],
            children: [list],
          );
        }

        return CommandForm(
          data: data,
          command: (id) => UpdateSettings(id, setupStep: nextStep),
          header: header,
          label: label,
          runningLabel: texts.saving,
          mainAction: isEmpty
              ? (label: texts.addAccount, onPressed: handleAdd)
              : null,
          onDone: onDone,
          builder: (_, _) => [?above, list],
        );
      },
    );
  }
}

class _Accounts extends StatelessWidget {
  const _Accounts({
    required this.accounts,
    required this.balances,
    required this.now,
    required this.timeZone,
    required this.onAdd,
    required this.onDelete,
  });

  final List<Account> accounts;
  final Map<String, BalanceView> balances;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;
  final VoidCallback onAdd;
  final ValueChanged<Account> onDelete;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isLocked = Locked.of(context);

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          for (final account in accounts)
            Padding(
              padding: const EdgeInsets.only(left: AppCard.rowPadding),
              child: AccountRow(
                account: account,
                balance: balances[account.id]?.available,
                text: [
                  switch (account.type) {
                    AccountType.everyday => texts.accountEverydayNote,
                    AccountType.savings => texts.accountSavingsNote,
                  },
                  if (balances[account.id] case BalanceView(:final asOf))
                    momentText(context, inTimeZone(asOf, timeZone), now),
                ].join(', '),
                trailing: IconButton(
                  tooltip: texts.deleteAccountNamed(account.name),
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: isLocked ? null : () => onDelete(account),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: isLocked ? null : onAdd,
              child: Text(texts.addAccount),
            ),
          ),
        ],
      ),
    );
  }
}
