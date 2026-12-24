import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// One of the main sections: its title and content, in a column of phone width.
class Section extends StatelessWidget {
  const Section({required this.title, this.child, super.key});

  final String title;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.screenEdge),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: [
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
