import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../l10n/app_localizations.dart';
import '../local/user_data.dart';
import 'control.dart';
import 'refusal_block.dart';
import 'screen_layout.dart';
import 'seen_whole.dart';
import 'single_action.dart';
import 'theme.dart';
import 'tone.dart';
import 'warning_block.dart';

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
    this.missing,
    this.moduleOff,
    this.note,
    this.side = const [],
    this.confirm,
    this.send,
    this.fieldErrors = const {},
    this.finalRefusal,
    this.refusalNote,
    this.unconfirmedText,
    this.unconfirmedLeave,
    this.leave,
    this.onSubmit,
    this.onDone,
    this.onFailed,
    this.isDestructive = false,
    this.staysAboveKeyboard = false,
    this.isLong = false,
    this.mainAction,
    this.others = const [],
    this.destructiveOther,
    this.onOtherDone,
    this.isApplied,
    this.secondary,
    super.key,
  }) : assert(
         moduleOff == null
             ? (command == null) == (missing != null)
             : missing != null,
         'A button that cannot be pressed says why',
       );

  final UserData data;

  /// Of what the fields hold now. Null while they are not filled in.
  final Command Function(CommandId id)? command;

  /// What to fill in before there is a [command], shown at the button.
  final String? missing;

  /// Takes the place of the content while its module is off, and is never locked.
  /// Then only the last command can be sent again, to get its lost answer
  /// (UC-24).
  final List<Widget>? moduleOff;

  /// At the button while nothing is [missing].
  final String? note;

  /// See [ScreenLayout.side].
  final List<Widget> side;

  /// Asks before the main button sends its command, but not before it sends the
  /// same one again. False: it is not sent.
  final Future<bool> Function()? confirm;

  /// [UserData.submit] by default.
  final Future<void> Function(Command command)? send;

  /// Also shows what cannot be used while the command runs.
  final Widget Function(bool isRunning) header;

  /// Of the button. Null: the content submits by itself, and the button only
  /// repeats.
  final String? label;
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
  final Widget? Function(DomainError error)? finalRefusal;

  /// At the button that [finalRefusal] has disabled.
  final String? Function(DomainError error)? refusalNote;

  /// For a command that must not be applied twice, such as a new account. After
  /// a lost answer the fields are locked, because only the same command may be
  /// sent again, and this text says why.
  final String? unconfirmedText;

  /// The screen that asks before a command that may have been applied is left.
  /// Closes with true to leave.
  final WidgetBuilder? unconfirmedLeave;

  /// The one that asks before the form is left at any other moment.
  final WidgetBuilder? leave;

  /// A try starts.
  final VoidCallback? onSubmit;

  /// Closes the screen by default.
  final VoidCallback? onDone;

  /// The last try was refused, or its answer was lost: then the command may have
  /// been applied.
  final void Function({required bool isUnconfirmed})? onFailed;
  final bool isDestructive;

  /// Of the button, see [ScreenLayout.keyboardAction].
  final bool staysAboveKeyboard;

  /// The content is a long list: the buttons are always seen.
  final bool isLong;

  /// Takes the place of the main button, the one of the command is under it.
  final ({String label, VoidCallback onPressed})? mainAction;

  /// Other commands that need no fields, with a button each under the main one.
  /// While the form is locked, only the main one works: it sends the last command
  /// again, also one of these.
  final List<OtherCommand> others;

  /// The label of the one of [others] that deletes.
  final String? destructiveOther;

  /// After one of the [others]. [onDone] by default.
  final VoidCallback? onOtherDone;

  /// The data shows that the last command has done its work. Then a lost answer
  /// is not an error any more.
  final bool Function(Command command)? isApplied;

  /// A button under the main one. The command may be applied while it runs and
  /// after a lost answer.
  final Widget Function({required bool mayBeApplied})? secondary;

  @override
  State<CommandForm> createState() => _CommandFormState();
}

typedef OtherCommand = ({
  String label,
  Command Function(CommandId id) command,

  /// The most likely one after the main button.
  bool isFilled,
});

/// They say nothing about whether the command was applied before.
const undecidedCodes = {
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

  /// Of the button that sent [_last]: null is the main one.
  String? _lastOther;

  /// What the fields held when [_last] was sent, also by one of the others.
  String? _sentFields;

  /// The answer to [_last] was lost: it may have been applied.
  var _isUnconfirmed = false;
  var _isDone = false;

  /// [_last] was sent more than once.
  var _isRepeated = false;
  var _isConfirming = false;

  @override
  void didUpdateWidget(CommandForm oldWidget) {
    super.didUpdateWidget(oldWidget);

    if ((widget.command == null) != (oldWidget.command == null) ||
        (widget.moduleOff == null) != (oldWidget.moduleOff == null)) {
      edited();
    }
  }

  /// The fields still hold what was sent last.
  bool get _isSame => switch (widget.command) {
    null => false,
    final next => _isLast(next),
  };

  /// Null while they are not filled in.
  String? get _fields => switch ((widget.command, _last)) {
    (final next?, final last?) => _payload(next(last.id)),
    _ => null,
  };

  bool _isLast(Command Function(CommandId id) next) => switch (_last) {
    null => false,
    final last => _payload(next(last.id)) == _payload(last),
  };

  /// The main button sends [_last] again, whichever button it was of: the form
  /// is locked, whatever it says after a sync.
  Command Function(CommandId id)? get _repeat =>
      _isUnconfirmed && widget.unconfirmedText != null ? (_) => _last! : null;

  /// The main button only asks for the lost answer to [_last].
  bool get _isRepeat => _repeat != null || _isUnconfirmed && _isSame;

  Future<void> _handleSubmit() async {
    if (widget.confirm case final confirm? when !_isRepeat) {
      if (_isConfirming) return;

      _isConfirming = true;
      final isConfirmed = await confirm();
      _isConfirming = false;
      if (!mounted || !isConfirmed) return;
    }

    final repeat = _repeat;
    final other = repeat == null ? null : _lastOther;

    if (repeat ?? widget.command case final next?) {
      _send(
        next,
        other == null ? widget.onDone : widget.onOtherDone ?? widget.onDone,
        other: other,
      );
    }
  }

  /// [onDone] is that of the button as it was when it was pressed, [other] is its
  /// label when it is one of the others.
  void _send(
    Command Function(CommandId id) next,
    VoidCallback? onDone, {
    String? other,
  }) {
    // With the same id the server does not apply it again.
    final isRepeated = _isLast(next);
    final command = isRepeated ? _last! : next(widget.data.newCommandId());

    start(() async {
      _last = command;
      _lastOther = other;
      _isRepeated = isRepeated;
      _sentFields = _fields;
      widget.onSubmit?.call();

      try {
        await (widget.send ?? widget.data.submit)(command);
        _isUnconfirmed = false;
      } on ServerUnavailable {
        _isUnconfirmed = true;
        widget.onFailed?.call(isUnconfirmed: _isUnconfirmed);
        rethrow;
      } on DomainError catch (error) {
        if (!undecidedCodes.contains(error.code)) _isUnconfirmed = false;
        widget.onFailed?.call(isUnconfirmed: _isUnconfirmed);
        rethrow;
      }

      _isDone = true;

      // Not when it was closed meanwhile: that would close the one below.
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;

      (onDone ?? _close)();
    });
  }

  /// Not the first screen of the app: something else takes its place, such as
  /// the main one after the setup.
  void _close() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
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
    return StreamBuilder(
      stream: widget.data.engine.status,
      builder: (context, snapshot) =>
          _buildForm(context, isOnline: snapshot.data?.online ?? false),
    );
  }

  Widget _buildForm(BuildContext context, {required bool isOnline}) {
    final texts = AppLocalizations.of(context);
    final CommandForm(:label, :missing, :moduleOff, :mainAction, :others) =
        widget;

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      if (_last case final last? when widget.isApplied?.call(last) ?? false) {
        error = null;
      }

      // The screen knows of it by now, or it is back.
      if (isEdited &&
          (error?.code == DomainErrorCode.accountArchived ||
              error?.code == DomainErrorCode.moduleDisabled)) {
        error = null;
      }

      // It can name what is hidden now.
      if (moduleOff != null && !_isRepeat) error = null;

      final unconfirmedText = _isUnconfirmed
          ? widget.unconfirmedText ??
                // What the button does is not on the screen any more.
                (moduleOff != null && _isRepeat ? texts.splitUnconfirmed : null)
          : null;
      final isLocked = isRunning || unconfirmedText != null;
      final isReconnected =
          isOnline && error?.code == DomainErrorCode.connectionNeeded;
      final code = isReconnected ? null : error?.code;
      final field = _isSame ? _refusedField(error) : null;
      final refusal = code == null ? null : widget.finalRefusal?.call(error!);
      // It was about what the fields held then.
      final isCorrected = refusal != null && _fields != _sentFields;
      final finalRefusal = isCorrected ? null : refusal;
      final refusalNote = finalRefusal == null
          ? null
          : widget.refusalNote?.call(error!);
      final leave = isRunning || _isUnconfirmed
          ? widget.unconfirmedLeave
          : widget.leave;
      // Only together with the block that says why.
      final canRepeat =
          unconfirmedText != null ||
          code == DomainErrorCode.serverUnavailable && _isSame ||
          (code == DomainErrorCode.connectionNeeded ||
                  code == DomainErrorCode.loginBusy) &&
              (others.isEmpty || _isSame);

      // It does not move under the finger while it runs again.
      final isHeld = widget.isLong || canRepeat || isRunning && _isRepeated;

      final submitLabel = isRunning
          ? widget.runningLabel
          // The name of the action says what is tried, "Continue" does not.
          : canRepeat &&
                mainAction == null &&
                (label == null ||
                    label == texts.continueAction ||
                    unconfirmedText != null)
          ? texts.tryAgain
          : label;
      final onSubmit =
          isRunning ||
              finalRefusal != null ||
              !_isRepeat && (widget.command == null || moduleOff != null)
          ? null
          : _handleSubmit;

      final button = submitLabel == null
          ? null
          : mainAction == null
          ? MainButton(
              label: submitLabel,
              onPressed: onSubmit,
              isDestructive: widget.isDestructive,
            )
          : TextButton(onPressed: onSubmit, child: Text(submitLabel));

      final main = mainAction == null
          ? null
          : MainButton(
              label: mainAction.label,
              onPressed: isLocked ? null : mainAction.onPressed,
            );
      final note = switch (_lastOther) {
        // Unless the text above names it.
        final other? when unconfirmedText?.contains(other) == false =>
          ButtonNote(texts.tryAgainOther(other)),
        _ when missing != null && !_isRepeat => ButtonNote(missing),
        _ when finalRefusal != null && refusalNote != null => ButtonNote(
          refusalNote,
        ),
        _ => switch (widget.note) {
          null => null,
          final note => ButtonNote(note),
        },
      };

      final rest = [
        for (final (:label, :command, :isFilled) in others)
          isFilled
              ? SecondaryButton(
                  label: label,
                  isDestructive: label == widget.destructiveOther,
                  onPressed: isLocked
                      ? null
                      : () => _send(
                          command,
                          widget.onOtherDone ?? widget.onDone,
                          other: label,
                        ),
                )
              : TextButton(
                  onPressed: isLocked
                      ? null
                      : () => _send(
                          command,
                          widget.onOtherDone ?? widget.onDone,
                          other: label,
                        ),
                  child: Text(label),
                ),
        ?widget.secondary?.call(mayBeApplied: isRunning || _isUnconfirmed),
      ];

      Widget locked(List<Widget> children) => ExcludeFocus(
        excluding: isLocked,
        child: IgnorePointer(
          ignoring: isLocked,
          child: Locked(
            isLocked: isLocked,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: children,
            ),
          ),
        ),
      );

      final screen = ScreenLayout(
        header: widget.header(isRunning),
        actions: [?note, ?main, ?button, ...rest],
        isHeld: isHeld,
        keyboardAction: isHeld
            ? button
            : widget.staysAboveKeyboard
            ? main ?? button
            : null,
        keyboardNote: isHeld || widget.staysAboveKeyboard ? note : null,
        // Else they would come to the place where the main one was.
        heldActions: isHeld ? rest : const [],
        side: [if (widget.side.isNotEmpty) locked(widget.side)],
        children: [
          if (finalRefusal != null)
            SeenWhole(child: finalRefusal)
          else if (code != null && !isCorrected && _refusedField(error) == null)
            RefusalBlock(
              code: code,
              params: error!.params,
              unavailableText: unconfirmedText,
            )
          // Why the fields are still locked.
          else if (isReconnected && unconfirmedText != null)
            WarningBlock(tone: Tone.warn, title: unconfirmedText),
          ...moduleOff ??
              [
                locked(
                  widget.builder(
                    (name) => name == field ? widget.fieldErrors[name] : null,
                    _handleSubmit,
                  ),
                ),
              ],
        ],
      );

      // Always, or the fields would be built anew when it comes or goes.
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
