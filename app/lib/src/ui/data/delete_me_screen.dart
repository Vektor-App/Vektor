import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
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
  const DeleteMeScreen({required this.session, super.key});

  final Session session;

  @override
  State<DeleteMeScreen> createState() => _DeleteMeScreenState();
}

class _DeleteMeScreenState extends State<DeleteMeScreen> with SingleAction {
  late final _unsent = widget.session.db.watchUnsentCount();
  final _password = TextEditingController();
  final _focus = FocusNode();

  /// Found before anything was sent.
  var _isMissing = false;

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
          if (error.code == DomainErrorCode.loginLocked && mounted) {
            _password.clear();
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

    return StreamBuilder(
      stream: _unsent,
      builder: (context, snapshot) {
        final unsent = snapshot.data ?? 0;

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

          final screen = ScreenLayout(
            isForm: true,
            header: BackHeader(
              title: texts.dataDeleteTitle,
              subtitle: texts.dataDeleteForGood,
              isLocked: isRunning,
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
                onPressed: isRunning ? null : () => Navigator.of(context).pop(),
                child: Text(texts.endDeviceKeep),
              ),
            ],
            notice: error == null ? null : _refusal(texts, error),
            children: [
              if (unsent > 0)
                WarningBlock(
                  tone: Tone.bad,
                  title: texts.signOutUnsent(unsent),
                  text: texts.signOutUnsentText,
                ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenCards,
                  children: [
                    for (final text in [
                      texts.dataDeleteText,
                      texts.dataDeleteDevices,
                    ])
                      Text(text, style: Theme.of(context).textTheme.bodyLarge),
                    SecondaryButton(
                      label: texts.dataDeleteExport,
                      onPressed: isRunning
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

          // Else nobody would see the answer.
          return PopScope(canPop: !isRunning, child: screen);
        });
      },
    );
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
