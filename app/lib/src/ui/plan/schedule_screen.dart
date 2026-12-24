import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'reason_field.dart';
import 'schedule_fields.dart';

/// Another payout day or account, from today on (UC-3).
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    required this.data,
    required this.itemId,
    required this.schedule,
    required this.accounts,
    required this.today,
    required this.nextPayout,
    super.key,
  });

  final UserData data;
  final String itemId;

  /// The one in force.
  final IncomeSchedule schedule;
  final List<Account> accounts;

  /// Of the user.
  final LocalDate today;

  /// Keeps its date. Null while there is none.
  final LocalDate? nextPayout;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final _reason = TextEditingController();
  late var _day = widget.schedule.day;
  late var _accountId = widget.schedule.accountId;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ScheduleScreen(
      :data,
      :itemId,
      :schedule,
      :accounts,
      :today,
      :nextPayout,
    ) = widget;

    final reason = _reason.text.trim();
    final isSame = _day == schedule.day && _accountId == schedule.accountId;
    final missing = isSame
        ? texts.planUnchanged
        : reason.isEmpty
        ? texts.planReasonMissing
        : null;
    String text(LocalDate day) => dayText(context, day, today: today);

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => RevisePlanItem(
              id,
              itemId: itemId,
              data: IncomeSchedule(day: _day, accountId: _accountId),
              effectiveFrom: today,
              reason: reason,
            ),
      missing: missing,
      header: (_) =>
          BackHeader(title: texts.payoutDay, subtitle: texts.planChange),
      label: texts.planChangeSave,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {'reason': texts.planReasonRefused},
      onDone: () => closeWith(context, texts.planSaved),
      builder: (errorOf, _) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              ScheduleFields(
                day: _day,
                account: accounts.firstWhere(
                  (account) => account.id == _accountId,
                  orElse: () => accounts.first,
                ),
                accounts: accounts,
                onDay: (day) => setState(() => _day = day),
                onAccount: (id) => setState(() => _accountId = id),
              ),
              ReasonField(
                controller: _reason,
                error: errorOf('reason'),
                onChanged: () => setState(() {}),
              ),
            ],
          ),
        ),
        if (nextPayout != null && _day != schedule.day)
          WarningBlock(
            tone: Tone.info,
            icon: Icons.flag_outlined,
            // After a delayed payout the server decides which month is next.
            title: nextPayout.compareTo(today) < 0
                ? texts.payoutDayStays(text(nextPayout))
                : texts.payoutDayStaysThen(
                    text(nextPayout),
                    text(_inNextMonth(nextPayout, _day)),
                  ),
            text: texts.payoutDayStaysText,
          ),
      ],
    );
  }
}

/// [day] of the month after [date], or the last one of a shorter month.
LocalDate _inNextMonth(LocalDate date, int day) {
  final last = DateTime.utc(date.year, date.month + 2, 0);

  return LocalDate(last.year, last.month, day < last.day ? day : last.day);
}
