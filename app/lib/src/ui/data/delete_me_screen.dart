import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../control.dart';
import '../labeled_field.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks for the password before the user is deleted. Closes with true to export
/// the data first.
class DeleteMeScreen extends StatefulWidget {
  const DeleteMeScreen({super.key});

  @override
  State<DeleteMeScreen> createState() => _DeleteMeScreenState();
}

class _DeleteMeScreenState extends State<DeleteMeScreen> with SingleAction {
  final _password = TextEditingController();
  final _focus = FocusNode();

  /// Found before anything was sent.
  var _isMissing = false;

  /// The answer was lost: the user may be deleted.
  var _isUnconfirmed = false;

  @override
  void dispose() {
    _password.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _handleEdit(String _) {
    _isMissing = false;
    edited();
  }

  void _handleDelete() {
    if (_password.text.isEmpty) {
      setState(() => _isMissing = true);
      showMessage(_focus);
      return;
    }

    final auth = AppScope.of(context).auth;

    // Then the app shows the sign-in.
    start(
      () async {
        try {
          await auth.deleteMe(_password.text);
        } on DomainError catch (error) {
          switch (error.code) {
            case DomainErrorCode.serverUnavailable:
              _isUnconfirmed = true;
            case DomainErrorCode.wrongPassword:
              _isUnconfirmed = false;
            case DomainErrorCode.loginLocked:
              _isUnconfirmed = false;
              if (mounted) _password.clear();
            default:
          }

          rethrow;
        }
      },
      refusedField: (code) =>
          code == DomainErrorCode.wrongPassword ? _focus : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      final code = isEdited ? null : error?.code;
      final canRepeat = switch (error?.code) {
        DomainErrorCode.serverUnavailable ||
        DomainErrorCode.connectionNeeded ||
        DomainErrorCode.loginBusy => true,
        _ => false,
      };

      return ScreenLayout(
        header: BackHeader(
          title: texts.dataDeleteTitle,
          subtitle: texts.dataDeleteForGood,
        ),
        actions: [
          MainButton(
            label: isRunning
                ? texts.deleteRunning
                : canRepeat
                ? texts.tryAgain
                : texts.dataDelete,
            onPressed: isRunning || code == DomainErrorCode.loginLocked
                ? null
                : _handleDelete,
            isDestructive: true,
          ),
          TextButton(
            onPressed: isRunning || _isUnconfirmed
                ? null
                : () => Navigator.of(context).pop(),
            child: Text(texts.endDeviceKeep),
          ),
        ],
        children: [
          if (error != null) ?_refusal(texts, error),
          if (error?.code != DomainErrorCode.loginLocked)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenCards,
                children: [
                  Text(
                    texts.dataDeleteText,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  SecondaryButton(
                    label: texts.dataDeleteExport,
                    onPressed: isRunning || _isUnconfirmed
                        ? null
                        : () => Navigator.of(context).pop(true),
                  ),
                ],
              ),
            ),
          Locked(
            isLocked: isRunning,
            child: AppCard(
              child: LabeledField(
                label: texts.signInPassword,
                controller: _password,
                focusNode: _focus,
                error: _isMissing
                    ? texts.passwordEmpty
                    : code == DomainErrorCode.wrongPassword
                    ? texts.dataDeleteWrong
                    : null,
                obscureText: true,
                isVerbatim: true,
                // Only the button deletes, not the keyboard.
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onChanged: _handleEdit,
              ),
            ),
          ),
        ],
      );
    });
  }

  /// Null when the error is shown under the field.
  Widget? _refusal(AppLocalizations texts, DomainError error) =>
      switch (error.code) {
        DomainErrorCode.wrongPassword => null,
        DomainErrorCode.loginLocked => SeenWhole(
          child: Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.bad,
              title: texts.newPasswordSuspended(lockedUntil(error)),
              text: texts.newPasswordSuspendedText,
            ),
          ),
        ),
        DomainErrorCode.serverUnavailable => RefusalBlock(
          code: error.code,
          unavailableText: texts.dataDeleteUnconfirmed,
        ),
        final code => RefusalBlock(code: code),
      };
}
