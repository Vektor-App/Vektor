import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// One of the main sections: its title, if any, and content, in a column
/// of phone width by default.
class Section extends StatelessWidget {
  const Section({this.title, this.child, this.maxWidth = width, super.key});

  /// Of a phone.
  static const width = 390.0;

  final String? title;
  final Widget? child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.screenEdge),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: [
            if (title case final title?)
              Padding(
                padding: const EdgeInsets.only(left: 10, top: AppSpace.inline),
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
              ),
            ?child,
          ],
        ),
      ),
    ),
  );
}
