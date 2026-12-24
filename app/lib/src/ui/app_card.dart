import 'package:material_ui/material_ui.dart';

import 'theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: const BorderRadius.all(AppRadius.card),
    clipBehavior: Clip.antiAlias,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.cardPadding),
      child: child,
    ),
  );
}
