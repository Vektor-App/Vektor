import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../local/user_data.dart';
import 'settings/settings_screen.dart';
import 'tone.dart';
import 'warning_block.dart';

/// Says that a module is off, and opens the settings, where it is turned on.
class ModuleOffBlock extends StatelessWidget {
  const ModuleOffBlock({
    required this.data,
    required this.title,
    this.text,
    super.key,
  });

  final UserData data;
  final String title;
  final String? text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: WarningBlock(
      tone: Tone.info,
      title: title,
      text: text,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SettingsScreen(data: data)),
          ),
          child: Text(AppLocalizations.of(context).connectOpenSettings),
        ),
      ],
    ),
  );
}
