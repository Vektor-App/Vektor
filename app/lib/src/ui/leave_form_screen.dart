import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'screen_layout.dart';
import 'tone.dart';
import 'warning_block.dart';

/// Asks before a form is left whose command may have been applied. Closes with
/// true to leave it.
class LeaveFormScreen extends StatelessWidget {
  const LeaveFormScreen({
    required this.warning,
    required this.text,
    this.title,
    super.key,
  });

  /// Names what is left when it is not a form.
  final String? title;

  /// What may be there already.
  final String warning;

  /// How to find it out.
  final String text;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: title ?? texts.accountLeaveTitle),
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
      children: [WarningBlock(tone: Tone.warn, title: warning, text: text)],
    );
  }
}
