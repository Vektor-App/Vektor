import 'package:material_ui/material_ui.dart';

/// Closes the screen of a form with [result] and says at the bottom of the next
/// one, also to a screen reader, what has been done.
void closeWith(BuildContext context, String text, [Object? result]) {
  final messenger = ScaffoldMessenger.of(context);
  Navigator.of(context).pop(result);
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// The message goes when another screen opens: it would cover the main button.
class DoneMessageObserver extends NavigatorObserver {
  @override
  void didPush(Route<void> route, Route<void>? previousRoute) =>
      ScaffoldMessenger.of(navigator!.context).removeCurrentSnackBar();
}
