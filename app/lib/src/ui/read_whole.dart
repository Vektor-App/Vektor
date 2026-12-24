import 'package:flutter/widgets.dart';

/// A column that the keyboard and a screen reader go through before the one
/// beside it.
class ReadWhole extends StatelessWidget {
  const ReadWhole({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    child: Semantics(container: true, explicitChildNodes: true, child: child),
  );
}
