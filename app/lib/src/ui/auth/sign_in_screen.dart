import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/server_url.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../control.dart';
import '../labeled_field.dart';
import '../logo.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    required this.serverUrl,
    required this.login,
    this.webOrigin,
    this.isDeleted = false,
    super.key,
  });

  /// Of the last sign-in.
  final ServerUrl? serverUrl;
  final String? login;

  /// The server that the page has come from. Then no address is asked for.
  final String? webOrigin;

  /// The user was just deleted from this device.
  final bool isDeleted;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> with SingleAction {
  late final _address = TextEditingController(
    text: widget.webOrigin ?? _shownAddress(widget.serverUrl),
  );
  late final _login = TextEditingController(text: widget.login);
  final _password = TextEditingController();
  final _addressFocus = FocusNode();
  final _passwordFocus = FocusNode();

  /// Found before anything was sent.
  ServerUrlError? _addressError;
  var _isPasswordMissing = false;

  @override
  void dispose() {
    _address.dispose();
    _login.dispose();
    _password.dispose();
    _addressFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// What to fill in before the button can be pressed.
  String? _missing(AppLocalizations texts) => _address.text.trim().isEmpty
      ? texts.addressMissing
      : _login.text.trim().isEmpty
      ? texts.loginMissing
      : null;

  void _handleEdit(String _) {
    _addressError = null;
    _isPasswordMissing = false;
    edited();
  }

  void _handleSubmit() {
    final ServerUrl serverUrl;

    try {
      serverUrl = ServerUrl.parse(_address.text);
    } on ServerUrlError catch (error) {
      setState(() => _addressError = error);
      showMessage(_addressFocus);
      return;
    }

    if (_password.text.isEmpty) {
      setState(() => _isPasswordMissing = true);
      showMessage(_passwordFocus);
      return;
    }

    final auth = AppScope.of(context).auth;
    final deviceName = _deviceName(AppLocalizations.of(context));

    start(() async {
      try {
        await auth.signIn(
          serverUrl: serverUrl,
          login: _login.text.trim(),
          password: _password.text,
          deviceName: deviceName,
        );
        // The system offers to save the password.
        TextInput.finishAutofillContext();
      } on DomainError catch (error) {
        if (mounted && !_canRepeat(error.code)) _password.clear();

        rethrow;
      }
    }, refusedField: _refusedField);
  }

  FocusNode? _refusedField(DomainErrorCode code) => switch (code) {
    DomainErrorCode.wrongCredentials ||
    DomainErrorCode.temporaryPasswordExpired => _passwordFocus,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = colorScheme.onSurfaceVariant;
    final addressError = switch (_addressError) {
      null => null,
      ServerUrlError.notAnAddress => texts.addressInvalid,
      ServerUrlError.notHttps => texts.addressNotHttps,
      ServerUrlError.notOnlyServer => texts.addressNotOnlyServer,
    };
    final isWeb = widget.webOrigin != null;
    final webAddressError = isWeb ? addressError : null;
    final missing = _missing(texts);

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      final isLocked = error?.code == DomainErrorCode.loginLocked && !isEdited;
      final onSubmit = isRunning || isLocked || missing != null
          ? null
          : _handleSubmit;

      return ScreenLayout(
        isAlone: true,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(12, 32, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                spacing: 14,
                children: [
                  const Logo(size: 52),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: WholeWords(
                        texts.appTitle,
                        style: textTheme.displayMedium!,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                texts.signInSubtitle,
                style: textTheme.bodyLarge?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        actions: [
          if (missing != null) ButtonNote(missing),
          MainButton(
            label: isRunning
                ? texts.signInRunning
                : error != null && _canRepeat(error.code)
                ? texts.tryAgain
                : texts.signInAction,
            onPressed: onSubmit,
          ),
          ButtonNote(texts.signInNoSignUp),
        ],
        children: [
          // The password that is typed again is seen with the reason, if both fit.
          SeenWhole(
            hasMessage: webAddressError != null || error != null && !isEdited,
            child: Column(
              spacing: AppSpace.betweenCards,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error != null)
                  _Refusal(error)
                else if (widget.isDeleted)
                  Semantics(
                    liveRegion: true,
                    child: WarningBlock(
                      tone: Tone.ok,
                      title: texts.dataDeleted,
                      text: texts.dataDeletedText,
                    ),
                  ),
                if (webAddressError != null)
                  WarningBlock(tone: Tone.bad, title: webAddressError),
                Locked(
                  isLocked: isRunning,
                  child: AppCard(
                    child: AutofillGroup(
                      onDisposeAction: AutofillContextAction.cancel,
                      child: Column(
                        spacing: AppSpace.betweenFields,
                        children: [
                          if (!isWeb)
                            LabeledField(
                              label: texts.signInAddress,
                              controller: _address,
                              focusNode: _addressFocus,
                              error: addressError,
                              isVerbatim: true,
                              keyboardType: TextInputType.url,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.url],
                              onChanged: _handleEdit,
                            ),
                          LabeledField(
                            label: texts.signInLogin,
                            controller: _login,
                            isVerbatim: true,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.username],
                            onChanged: _handleEdit,
                          ),
                          LabeledField(
                            label: texts.signInPassword,
                            controller: _password,
                            focusNode: _passwordFocus,
                            error: _isPasswordMissing
                                ? texts.passwordEmpty
                                : null,
                            obscureText: true,
                            isVerbatim: true,
                            textInputAction: TextInputAction.go,
                            autofillHints: const [AutofillHints.password],
                            onChanged: _handleEdit,
                            onSubmitted: (_) => onSubmit?.call(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _Refusal extends StatelessWidget {
  const _Refusal(this.error);

  final DomainError error;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (title, text) = switch (error.code) {
      DomainErrorCode.wrongCredentials => (texts.signInWrong, null),
      DomainErrorCode.temporaryPasswordExpired => (
        texts.signInTemporaryExpired,
        null,
      ),
      DomainErrorCode.loginLocked => (
        texts.signInSuspended(lockedUntil(error)),
        texts.signInSuspendedText,
      ),
      _ => (null, null),
    };

    return title == null
        ? RefusalBlock(
            code: error.code,
            unavailableText: error.code == DomainErrorCode.serverUnavailable
                ? texts.serverUnavailableText
                : null,
          )
        : Semantics(
            liveRegion: true,
            child: WarningBlock(tone: Tone.bad, title: title, text: text),
          );
  }
}

/// The attempt was not refused, so the same one can be repeated.
bool _canRepeat(DomainErrorCode code) =>
    code == DomainErrorCode.serverUnavailable ||
    code == DomainErrorCode.loginBusy;

String _shownAddress(ServerUrl? serverUrl) =>
    serverUrl == null ? '' : '${serverUrl.uri}'.replaceFirst('https://', '');

/// The model of the phone would need one more package.
String _deviceName(AppLocalizations texts) {
  final device = switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.fuchsia => texts.deviceAndroid,
    TargetPlatform.iOS => texts.deviceIos,
    TargetPlatform.macOS => texts.deviceMac,
    TargetPlatform.linux => texts.deviceLinux,
    TargetPlatform.windows => texts.deviceWindows,
  };

  return kIsWeb ? texts.deviceWeb(device) : device;
}
