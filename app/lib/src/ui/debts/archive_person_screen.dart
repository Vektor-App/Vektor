import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../feed/feed_builder.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'debt_text.dart';

/// Asks before a person goes to the archive, with what that changes. Closes with
/// true.
class ArchivePersonScreen extends StatelessWidget {
  const ArchivePersonScreen({
    required this.data,
    required this.timeZone,
    required this.person,
    required this.balance,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Counterparty person;

  /// As it was when this was opened.
  final Money balance;

  @override
  Widget build(BuildContext context) => FeedDataBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, shown) =>
        _build(context, isOffline: shown?.offlineSince != null),
  );

  Widget _build(BuildContext context, {required bool isOffline}) {
    final texts = AppLocalizations.of(context);

    return CommandForm(
      data: data,
      command: isOffline
          ? null
          : (id) => ArchiveCounterparty(id, counterpartyId: person.id),
      missing: isOffline ? texts.connectionNeeded : null,
      header: (_) =>
          BackHeader(title: texts.personArchiveTitle, subtitle: person.name),
      label: texts.archiveAction,
      runningLabel: texts.saving,
      onDone: () => Navigator.of(context).pop(true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        if (balance.minor != 0)
          WarningBlock(
            tone: Tone.warn,
            title: texts.personArchiveBalance(debtMoneyText(context, balance)),
            text: balance.isNegative
                ? texts.personArchiveByMe
                : texts.personArchiveToMe,
          ),
        AppCard(child: Text(texts.personArchiveText)),
      ],
    );
  }
}
