import 'package:material_ui/material_ui.dart';

import 'card_columns.dart';
import 'theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({required this.child, this.hasRows = false, super.key});

  /// The sides of a row or a button in a card with [hasRows]: room for the
  /// highlight, with the text in line with that of other cards.
  static const rowPadding = AppSpace.rowPadding;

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
        horizontal: hasRows
            ? AppSpace.cardPadding - rowPadding
            : AppSpace.cardPadding,
        vertical: AppSpace.cardPadding,
      ),
      child: AtMost.of(child),
    ),
  );
}
