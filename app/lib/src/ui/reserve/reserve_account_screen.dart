import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../entry/entry_builder.dart';
import '../plan/date_field.dart';
import '../plan/plan_note.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../theme.dart';

/// Another account of the contingency reserve (UC-5, UC-10).
class ReserveAccountScreen extends StatefulWidget {
  const ReserveAccountScreen({
    required this.data,
    required this.accounts,
    required this.accountId,
    required this.item,
    required this.today,
    required this.firstDay,
    super.key,
  });

  final UserData data;

  /// The everyday ones, at least one.
  final List<Account> accounts;

  /// Where the reserve is now.
  final String accountId;

  /// Null: the server keeps it on the account of the payouts.
  final PlanItem? item;

  /// Of the user.
  final LocalDate today;

  /// Of the current period: closed ones are not rewritten. Null without one.
  final LocalDate? firstDay;

  @override
  State<ReserveAccountScreen> createState() => _ReserveAccountScreenState();
}

class _ReserveAccountScreenState extends State<ReserveAccountScreen> {
  final _reason = TextEditingController();
  late var _accountId = widget.accountId;
  late var _from = widget.today;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ReserveAccountScreen(:data, :accounts, :item, :today, :firstDay) =
        widget;
    final account = accounts.firstWhere(
      (account) => account.id == _accountId,
      orElse: () => accounts.first,
    );
    final was =
        (item?.at(_from) as ReserveAccount?)?.accountId ?? widget.accountId;
    final reason = _reason.text.trim();
    final missing = account.id == was
        ? texts.planUnchanged
        : reason.isEmpty
        ? texts.planReasonMissing
        : null;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => item == null
                ? AddPlanItem(
                    id,
                    data: ReserveAccount(account.id),
                    effectiveFrom: _from,
                    reason: reason,
                  )
                : RevisePlanItem(
                    id,
                    itemId: item.id,
                    data: ReserveAccount(account.id),
                    effectiveFrom: _from,
                    reason: reason,
                  ),
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: texts.breakdownReserve,
        subtitle: texts.planChange,
      ),
      label: texts.planChangeSave,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {'reason': texts.planReasonRefused},
      unconfirmedText: planUnconfirmed(texts, isNew: item == null),
      unconfirmedLeave: planLeave(texts, isNew: item == null),
      finalRefusal: (error) => planRefusal(texts, error),
      onDone: () => closeWith(context, texts.planSaved),
      builder: (errorOf, _) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenFields,
            children: [
              AccountField(
                label: texts.lineAccount,
                accounts: accounts,
                value: account,
                onChanged: (account) => setState(() => _accountId = account.id),
              ),
              DateField(
                label: texts.planFrom,
                value: _from,
                today: today,
                first: firstDay,
                hint: texts.planFromHint,
                onChanged: (day) => setState(() => _from = day),
              ),
              ReasonField(
                controller: _reason,
                error: errorOf('reason'),
                onChanged: () => setState(() {}),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
