import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../local/no_storage.dart';
import 'theme.dart';
import 'tone.dart';
import 'warning_block.dart';

/// The preferences or the database could not be opened. Nothing is deleted.
class StartErrorScreen extends StatelessWidget {
  const StartErrorScreen({required this.error, super.key});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.screenEdge),
            child: WarningBlock(
              tone: Tone.bad,
              title: texts.startErrorTitle,
              text: error is NoStorage
                  ? texts.startErrorNoStorage
                  : texts.startErrorText,
            ),
          ),
        ),
      ),
    );
  }
}
