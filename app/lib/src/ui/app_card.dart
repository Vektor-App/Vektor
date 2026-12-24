import 'package:material_ui/material_ui.dart';

import 'theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({required this.child, this.hasRows = false, super.key});

  /// The sides of a row or a button in a card with [hasRows]: room for the
  /// highlight, with the text in line with that of other cards.
  static const rowPadding = AppSpace.cardPadding - AppSpace.inline;

  final Widget child;

  /// The [child] adds [rowPadding] at the sides itself.
  final bool hasRows;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: const BorderRadius.all(AppRadius.card),
    clipBehavior: Clip.antiAlias,
    child: Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: hasRows ? AppSpace.inline : AppSpace.cardPadding,
        vertical: AppSpace.cardPadding,
      ),
      child: child,
    ),
  );
}
