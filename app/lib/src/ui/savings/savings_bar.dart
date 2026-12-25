import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

/// How much of what is needed is there.
class SavingsBar extends StatelessWidget {
  const SavingsBar({
    required this.accumulated,
    required this.size,
    required this.color,
    required this.rest,
    super.key,
  });

  static const _height = 12.0;

  final Money accumulated;
  final Money size;
  final Color color;

  /// Of what is missing.
  final Color rest;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(_height / 2));

    // The numbers beside it say the same.
    return ExcludeSemantics(
      child: Container(
        height: _height,
        decoration: BoxDecoration(color: rest, borderRadius: radius),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: (accumulated.minor / size.minor).clamp(0, 1),
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: radius),
          ),
        ),
      ),
    );
  }
}
