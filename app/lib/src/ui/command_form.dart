import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../l10n/app_localizations.dart';
import '../local/user_data.dart';
import 'refusal_block.dart';
import 'screen_layout.dart';
import 'single_action.dart';
import 'theme.dart';

/// A screen whose main button sends one command. The fields and their values are
/// in the widget around it.
class CommandForm extends StatefulWidget {
  const CommandForm({
    required this.data,
    required this.command,
    required this.header,
    required this.label,
    required this.runningLabel,
    required this.builder,
    this.fieldErrors = const {},
    this.finalRefusal,
    this.unconfirmedText,
    this.unconfirmedLeave,
    this.onDone,
    this.isDestructive = false,
    this.secondary,
    super.key,
  });

  final UserData data;

  /// Of what the fields hold now. Null while they are not filled in.
  final Command Function(CommandId id)? command;

  /// Also shows what cannot be used while the command runs.
  final Widget Function(bool isRunning) header;

  /// Of the button.
  final String label;
  final String runningLabel;

  /// The content. `errorOf` gives the text of [fieldErrors] when the server has
  /// refused that field; `submit` is for the Enter key.
  final List<Widget> Function(
    String? Function(String field) errorOf,
    VoidCallback submit,
  )
  builder;

  /// By the field of the payload. Any other refusal is shown above the content.
  final Map<String, String> fieldErrors;

  /// The block of a refusal that another try does not change.
  final Widget? Function(DomainErrorCode code)? finalRefusal;

  /// For a command that must not be applied twice, such as a new account. After
  /// a lost answer the fields are locked, because only the same command may be
  /// sent again, and this text says why.
  final String? unconfirmedText;

  /// The screen that asks before a command that may have been applied is left.
  /// Closes with true to leave.
  final WidgetBuilder? unconfirmedLeave;

  /// Closes the screen by default.
  final VoidCallback? onDone;
  final bool isDestructive;

  /// A button under the main one.
  final Widget? secondary;

  @override
  State<CommandForm> createState() => _CommandFormState();
}

/// They say nothing about whether the command was applied before.
const _isUndecided = {
  DomainErrorCode.connectionNeeded,
  DomainErrorCode.loginBusy,
  DomainErrorCode.loginLocked,
  DomainErrorCode.passwordChangeRequired,
  DomainErrorCode.sessionExpired,
  DomainErrorCode.sessionTerminated,
};

class _CommandFormState extends State<CommandForm> with SingleAction {
  /// The last one that was sent.
  Command? _last;

  /// The answer to [_last] was lost: it may have been applied.
  var _isUnconfirmed = false;
  var _isDone = false;

  /// The fields still hold what was sent last.
  bool get _isSame {
    final last = _last;
    final next = widget.command;

    return last != null &&
        next != null &&
        _payload(next(last.id)) == _payload(last);
  }

  void _handleSubmit() {
    final next = widget.command;
    if (next == null) return;

    // With the same id the server does not apply it again.
    final command = _isSame ? _last! : next(widget.data.newCommandId());

    start(() async {
      _last = command;

      try {
        await widget.data.submit(command);
        _isUnconfirmed = false;
      } on ServerUnavailable {
        _isUnconfirmed = true;
        rethrow;
      } on DomainError catch (error) {
        if (!_isUndecided.contains(error.code)) _isUnconfirmed = false;
        rethrow;
      }

      _isDone = true;

      // Not when it was closed meanwhile: that would close the one below.
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;

      final onDone = widget.onDone ?? Navigator.of(context).pop;
      onDone();
    });
  }

  Future<void> _handleLeave(WidgetBuilder builder) async {
    final navigator = Navigator.of(context);
    final leaves = await navigator.push(
      MaterialPageRoute<bool>(builder: builder),
    );

    if (mounted && (leaves == true || _isDone)) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      final unconfirmedText = _isUnconfirmed ? widget.unconfirmedText : null;
      final isLocked = isRunning || unconfirmedText != null;
      final code = error?.code;
      final field = _isSame ? _refusedField(error) : null;
      final finalRefusal = code == null
          ? null
          : widget.finalRefusal?.call(code);
      final leave = isRunning || _isUnconfirmed
          ? widget.unconfirmedLeave
          : null;
      final canRepeat =
          _isUnconfirmed ||
          code == DomainErrorCode.serverUnavailable ||
          code == DomainErrorCode.connectionNeeded ||
          code == DomainErrorCode.loginBusy;

      final screen = ScreenLayout(
        header: widget.header(isRunning),
        actions: [
          MainButton(
            label: isRunning
                ? widget.runningLabel
                : canRepeat
                ? texts.tryAgain
                : widget.label,
            onPressed:
                isRunning || finalRefusal != null || widget.command == null
                ? null
                : _handleSubmit,
            isDestructive: widget.isDestructive,
          ),
          ?widget.secondary,
        ],
        children: [
          if (finalRefusal != null)
            finalRefusal
          else if (code != null && _refusedField(error) == null)
            RefusalBlock(code: code, unavailableText: unconfirmedText),
          ExcludeFocus(
            excluding: isLocked,
            child: IgnorePointer(
              ignoring: isLocked,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenCards,
                children: widget.builder(
                  (name) => name == field ? widget.fieldErrors[name] : null,
                  _handleSubmit,
                ),
              ),
            ),
          ),
        ],
      );

      if (widget.unconfirmedLeave == null) return screen;

      return PopScope(
        canPop: leave == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && leave != null) _handleLeave(leave);
        },
        child: screen,
      );
    });
  }

  /// The one of [CommandForm.fieldErrors] that the server has refused, also for
  /// a value inside it.
  String? _refusedField(DomainError? error) {
    if (error == null || error.code != DomainErrorCode.invalidPayload) {
      return null;
    }

    final path = '${error.params['field']}.';

    return widget.fieldErrors.keys
        .where((name) => path.startsWith('payload.$name.'))
        .firstOrNull;
  }
}

String _payload(Command command) => jsonEncode(CommandCodec.encode(command));
