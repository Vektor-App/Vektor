import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../screen_layout.dart';
import 'debts_off_block.dart';

/// A new person outside the app, or another name of the [person]. Closes with
/// the [Counterparty] that is saved (UC-20).
class PersonFormScreen extends StatefulWidget {
  const PersonFormScreen({required this.data, this.person, super.key});

  final UserData data;
  final Counterparty? person;

  @override
  State<PersonFormScreen> createState() => _PersonFormScreenState();
}

class _PersonFormScreenState extends State<PersonFormScreen> {
  late final _name = TextEditingController(text: widget.person?.name);
  Counterparty? _saved;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _send(Command command) async {
    final result = await widget.data.submit(command);

    if (result?.result case {'counterpartyId': final String id}) {
      _saved = Counterparty(id: id, name: (command as SaveCounterparty).name);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.engine.status,
      builder: (context, status) => _build(
        context,
        isOffline: !(status.data?.online ?? true),
        isOff: settings.data?.hasDebts == false,
      ),
    ),
  );

  Widget _build(
    BuildContext context, {
    required bool isOffline,
    required bool isOff,
  }) {
    final texts = AppLocalizations.of(context);
    final PersonFormScreen(:data, :person) = widget;
    final name = _name.text.trim();
    final missing = isOffline
        ? texts.connectionNeeded
        : name.isEmpty
        ? texts.personNameMissing
        : name == person?.name
        ? texts.planUnchanged
        : null;

    return CommandForm(
      data: data,
      command: missing == null
          ? (id) => SaveCounterparty(id, counterpartyId: person?.id, name: name)
          : null,
      missing: isOff ? texts.moduleOff(texts.debts) : missing,
      moduleOff: isOff ? [DebtsOffBlock(data: data)] : null,
      send: _send,
      header: (_) => BackHeader(
        title: person == null ? texts.personAddTitle : texts.personRename,
        subtitle: isOff ? null : person?.name,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: person == null ? texts.personAdd : texts.save,
      runningLabel: texts.saving,
      fieldErrors: {'name': texts.accountNameRefused},
      unconfirmedText: person == null ? texts.personUnconfirmed : null,
      unconfirmedLeave: person != null
          ? null
          : (_) => LeaveFormScreen(
              warning: texts.personLeaveWarning,
              text: texts.debtLeaveWarningText,
            ),
      onDone: () => Navigator.of(context).pop(_saved),
      builder: (errorOf, submit) => [
        AppCard(
          child: LabeledField(
            label: texts.personName,
            controller: _name,
            hint: texts.personNameHint,
            error: errorOf('name'),
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => submit(),
          ),
        ),
      ],
    );
  }
}
