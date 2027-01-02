import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../control.dart';
import '../labeled_field.dart';
import '../more/sign_out_screen.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Is opened from the settings and closes with true after the change, or shown
/// instead of the app when the password is a temporary one.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key})
    : isForced = false,
      temporaryPassword = null;

  const NewPasswordScreen.forced({this.temporaryPassword, super.key})
    : isForced = true;

  final bool isForced;

  /// The one just typed at the sign-in. Null: it is asked for.
  final String? temporaryPassword;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen>
    with SingleAction {
  late final _current = TextEditingController(text: widget.temporaryPassword);
  final _next = TextEditingController();
  final _repeated = TextEditingController();
  final _currentFocus = FocusNode();
  final _nextFocus = FocusNode();
  final _repeatedFocus = FocusNode();
  late var _asksCurrent = widget.temporaryPassword == null;

  /// Found before anything was sent.
  var _isCurrentMissing = false;
  var _isNotRepeated = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeated.dispose();
    _currentFocus.dispose();
    _nextFocus.dispose();
    _repeatedFocus.dispose();
    super.dispose();
  }

  void _handleEdit(String _) {
    _isCurrentMissing = false;
    _isNotRepeated = false;
    edited();
  }

  void _handleSubmit() {
    final isCurrentMissing = _current.text.isEmpty;
    final isNotRepeated = _next.text != _repeated.text;

    if (isCurrentMissing || isNotRepeated) {
      setState(() {
        _isCurrentMissing = isCurrentMissing;
        _isNotRepeated = isNotRepeated;
      });
      showMessage(isCurrentMissing ? _currentFocus : _repeatedFocus);
      return;
    }

    final auth = AppScope.of(context).auth;

    start(() async {
      try {
        await auth.changePassword(_current.text, _next.text);
      } on DomainError catch (error) {
        if (mounted) _handleRefusal(error.code);

        rethrow;
      }

      TextInput.finishAutofillContext();

      // Not when it was closed meanwhile: that would close the one below.
      if (mounted &&
          !widget.isForced &&
          ModalRoute.isCurrentOf(context) == true) {
        Navigator.of(context).pop(true);
      }
    }, refusedField: _refusedField);
  }

  FocusNode? _refusedField(DomainErrorCode code) => switch (code) {
    DomainErrorCode.wrongPassword => _currentFocus,
    DomainErrorCode.weakPassword => _nextFocus,
    _ => null,
  };

  void _handleRefusal(DomainErrorCode code) {
    // The one from the sign-in is not right any more.
    if (code == DomainErrorCode.wrongPassword) {
      setState(() => _asksCurrent = true);
    }

    if (code == DomainErrorCode.loginLocked && _asksCurrent) _current.clear();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isForced = widget.isForced;

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      final code = isEdited ? null : error?.code;
      final isWeak = code == DomainErrorCode.weakPassword;
      final isLocked = code == DomainErrorCode.loginLocked;
      final canRepeat =
          error?.code == DomainErrorCode.serverUnavailable ||
          error?.code == DomainErrorCode.loginBusy;
      final onSubmit = isRunning || isWeak || isLocked ? null : _handleSubmit;
      final hint = isForced
          ? texts.newPasswordForcedHint
          : texts.newPasswordHint;

      return ScreenLayout(
        isAlone: isForced,
        header: isForced
            ? Padding(
                padding: const EdgeInsets.only(left: 12),
                child: ScreenTitle(
                  title: texts.newPasswordForcedTitle,
                  subtitle: texts.newPasswordForcedSubtitle,
                ),
              )
            : BackHeader(title: texts.newPasswordTitle),
        actions: [
          MainButton(
            label: isRunning
                ? texts.newPasswordRunning
                : canRepeat
                ? texts.tryAgain
                : isForced
                ? texts.newPasswordForcedAction
                : texts.newPasswordTitle,
            onPressed: onSubmit,
          ),
          if (isForced)
            TextButton(
              onPressed: () => signOut(context),
              child: Text(texts.signOut),
            ),
        ],
        children: [
          if (error != null) ?_refusal(texts, error),
          Locked(
            isLocked: isRunning,
            child: AppCard(
              child: AutofillGroup(
                onDisposeAction: AutofillContextAction.cancel,
                child: Column(
                  spacing: AppSpace.betweenFields,
                  children: [
                    if (_asksCurrent)
                      LabeledField(
                        label: isForced
                            ? texts.newPasswordTemporary
                            : texts.newPasswordCurrent,
                        controller: _current,
                        focusNode: _currentFocus,
                        error: _isCurrentMissing
                            ? texts.passwordEmpty
                            : code == DomainErrorCode.wrongPassword
                            ? texts.newPasswordWrong
                            : null,
                        obscureText: true,
                        isVerbatim: true,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.password],
                        onChanged: _handleEdit,
                      ),
                    LabeledField(
                      label: texts.newPasswordNew,
                      controller: _next,
                      focusNode: _nextFocus,
                      hint: hint,
                      error: isWeak ? _weakness(texts, error!) : null,
                      obscureText: true,
                      isVerbatim: true,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      onChanged: _handleEdit,
                    ),
                    LabeledField(
                      label: texts.newPasswordRepeat,
                      controller: _repeated,
                      focusNode: _repeatedFocus,
                      error: _isNotRepeated
                          ? texts.newPasswordNotRepeated
                          : null,
                      obscureText: true,
                      isVerbatim: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      onChanged: _handleEdit,
                      onSubmitted: (_) => onSubmit?.call(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isForced && error == null)
            WarningBlock(
              tone: Tone.info,
              icon: Icons.shield_outlined,
              title: texts.newPasswordFirst,
              text: texts.newPasswordFirstText,
            ),
        ],
      );
    });
  }

  /// Null when the error is shown under its field.
  Widget? _refusal(AppLocalizations texts, DomainError error) =>
      switch (error.code) {
        DomainErrorCode.wrongPassword || DomainErrorCode.weakPassword => null,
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
        final code => RefusalBlock(code: code),
      };

  String _weakness(AppLocalizations texts, DomainError error) =>
      switch (error.params['reason']) {
        'tooShort' => texts.newPasswordTooShort(_next.text.runes.length),
        'tooLong' => texts.newPasswordTooLong,
        'sameAsLogin' => texts.newPasswordSameAsLogin,
        'sameAsTemporary' => texts.newPasswordSameAsTemporary,
        _ => texts.requestRefused,
      };
}
