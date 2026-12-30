import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../single_action.dart';
import '../theme.dart';

/// Takes something out of the archive at once (UC-25).
class RestoreButton extends StatefulWidget {
  const RestoreButton({
    required this.data,
    required this.kind,
    required this.id,
    required this.name,
    required this.label,
    required this.done,
    required this.isOffline,
    this.doneElsewhere,
    super.key,
  });

  final UserData data;
  final ArchivedKind kind;
  final String id;

  /// For a screen reader: several can be on one screen.
  final String name;
  final String label;

  /// What is said when it is back.
  final String done;

  /// Its change needs a connection.
  final bool isOffline;

  /// What is said when another device was faster. Null: the same.
  final String? doneElsewhere;

  @override
  State<RestoreButton> createState() => _RestoreButtonState();
}

class _RestoreButtonState extends State<RestoreButton> with SingleAction {
  /// Stays: a try after a lost answer sends the same one.
  late final _command = RestoreArchived(
    widget.data.newCommandId(),
    kind: widget.kind,
    archivedId: widget.id,
  );

  void _handleTap() {
    // This button goes as soon as the thing is back.
    final messenger = ScaffoldMessenger.of(context);
    final RestoreButton(:done, :doneElsewhere) = widget;

    start(() async {
      var text = done;

      try {
        await widget.data.submit(_command);
      } on DomainError catch (error) {
        if (error.code != DomainErrorCode.notFound || doneElsewhere == null) {
          rethrow;
        }

        text = doneElsewhere;
      }

      messenger
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    });
  }

  @override
  Widget build(BuildContext context) =>
      buildAction(({required isRunning, required isEdited, required error}) {
        final RestoreButton(:label, :name, :isOffline) = widget;
        // The screen says it itself, until there is a connection again.
        final code = error?.code == DomainErrorCode.connectionNeeded
            ? null
            : error?.code;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.inline,
          children: [
            if (code != null) RefusalBlock(code: code, params: error!.params),
            SecondaryButton(
              label: isRunning ? AppLocalizations.of(context).saving : label,
              semanticsLabel: '$label, $name',
              onPressed: isRunning || isOffline ? null : _handleTap,
            ),
          ],
        );
      });
}
