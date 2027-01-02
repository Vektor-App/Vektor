import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../local/no_storage.dart';
import 'app_scope.dart';
import 'card_columns.dart';
import 'more/sign_out_screen.dart';
import 'theme.dart';
import 'tone.dart';
import 'warning_block.dart';

/// The preferences or the database could not be opened. Nothing is deleted.
class StartErrorScreen extends StatelessWidget {
  const StartErrorScreen({
    required this.error,
    this.canSignOut = false,
    super.key,
  });

  final Object error;

  /// It is known whose data to delete.
  final bool canSignOut;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ProblemScreen(
      title: texts.startErrorTitle,
      text: error is NoStorage
          ? texts.startErrorNoStorage
          : texts.startErrorText,
      actions: [
        TextButton(
          onPressed: () => AppScope.of(context).auth.open(),
          child: Text(texts.tryAgain),
        ),
        if (canSignOut)
          TextButton(
            onPressed: () => signOut(context),
            child: Text(texts.startErrorSignOut),
          ),
      ],
    );
  }
}

/// Instead of the app: one block in the middle.
class ProblemScreen extends StatelessWidget {
  const ProblemScreen({
    required this.title,
    required this.text,
    required this.actions,
    super.key,
  });

  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.screenEdge),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AtMost.field),
            child: WarningBlock(
              tone: Tone.bad,
              title: title,
              text: text,
              actions: actions,
            ),
          ),
        ),
      ),
    ),
  );
}
