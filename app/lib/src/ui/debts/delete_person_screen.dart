import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'debts_off_block.dart';

/// Asks before a person without records is deleted. Closes with true.
class DeletePersonScreen extends StatelessWidget {
  const DeletePersonScreen({
    required this.data,
    required this.person,
    super.key,
  });

  final UserData data;
  final Counterparty person;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: data.engine.status,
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

    return CommandForm(
      data: data,
      command: isOffline
          ? null
          : (id) => DeleteCounterparty(id, counterpartyId: person.id),
      missing: isOff
          ? texts.moduleOff(texts.debts)
          : isOffline
          ? texts.connectionNeeded
          : null,
      moduleOff: isOff ? [DebtsOffBlock(data: data)] : null,
      header: (_) => BackHeader(
        title: texts.personDeleteTitle,
        subtitle: isOff ? null : person.name,
      ),
      label: texts.deleteAction,
      runningLabel: texts.deleteRunning,
      isDestructive: true,
      // Another device has recorded something meanwhile.
      finalRefusal: (error) => switch (error.code) {
        DomainErrorCode.counterpartyHasBalance ||
        DomainErrorCode.counterpartyHasRecords => Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.bad,
            title: texts.personHasRecords,
            text: texts.personHasRecordsText,
          ),
        ),
        _ => null,
      },
      onDone: () => Navigator.of(context).pop(true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [AppCard(child: Text(texts.personDeleteText))],
    );
  }
}
