import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

/// The main action of a screen, one at a time.
mixin SingleAction<T extends StatefulWidget> on State<T> {
  Future<DomainError?>? _result;
  var _isRunning = false;
  var _isEdited = false;

  /// For the handler of a button. A second press does nothing until [action] has
  /// ended.
  void start(Future<void> Function() action) {
    if (_isRunning) return;

    _isRunning = true;
    setState(() {
      _isEdited = false;
      _result = _run(action);
    });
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
