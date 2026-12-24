import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before the form of an account is left that may have been added. Closes
/// with true to leave it.
class LeaveAccountScreen extends StatelessWidget {
  const LeaveAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.accountLeaveTitle),
      actions: [
        MainButton(
          label: texts.accountLeave,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(texts.accountLeaveStay),
        ),
      ],
      children: [
        WarningBlock(
          tone: Tone.warn,
          title: texts.accountLeaveWarning,
          text: texts.accountLeaveWarningText,
        ),
      ],
    );
  }
}
