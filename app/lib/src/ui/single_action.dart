import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

import 'seen_whole.dart';

/// The main action of a screen, one at a time.
mixin SingleAction<T extends StatefulWidget> on State<T> {
  Future<DomainError?>? _result;
  var _isRunning = false;
  var _isEdited = false;

  /// For the handler of a button. A second press does nothing until [action] has
  /// ended. [refusedField] is the field to correct after a refusal, if there is
  /// one: the user types in it at once. The message of the refusal is seen whole.
  void start(
    Future<void> Function() action, {
    FocusNode? Function(DomainErrorCode code)? refusedField,
  }) {
    if (_isRunning) return;

    _isRunning = true;
    setState(() {
      _isEdited = false;
      _result = _run(action);
    });

    unawaited(_showRefusal(refusedField));
  }

  Future<void> _showRefusal(
    FocusNode? Function(DomainErrorCode code)? refusedField,
  ) async {
    final frames = WidgetsBinding.instance;
    // The one that shows the action as running, and then the one with its result:
    // until then the fields are disabled and cannot get the focus.
    final running = frames.endOfFrame;
    final error = await _result;
    await running;
    if (error == null) return;

    await frames.endOfFrame;
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;

    await showMessage(refusedField?.call(error.code));
  }

  /// Scrolls to the message that the next frame draws, and lets the user type in
  /// the [field] it is about.
  Future<void> showMessage(FocusNode? field) async {
    field?.requestFocus();
    await WidgetsBinding.instance.endOfFrame;

    if (mounted) SeenWhole.showMessage(context.findRenderObject()!);
  }

  /// The user has changed something since the last try.
  void edited() => setState(() => _isEdited = true);

  /// `error` is the refusal of the last try.
  Widget buildAction(
    Widget Function({
      required bool isRunning,
      required bool isEdited,
      required DomainError? error,
    })
    build,
  ) => FutureBuilder(
    future: _result,
    builder: (context, snapshot) {
      final isRunning = snapshot.connectionState == ConnectionState.waiting;

      return build(
        isRunning: isRunning,
        isEdited: _isEdited,
        // While it runs, the snapshot has the result of the try before.
        error: isRunning ? null : snapshot.data,
      );
    },
  );

  Future<DomainError?> _run(Future<void> Function() action) async {
    try {
      await action();

      return null;
    } on DomainError catch (error) {
      return error;
    } finally {
      _isRunning = false;
    }
  }
}
