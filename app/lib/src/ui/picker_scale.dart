import 'package:material_ui/material_ui.dart';

/// Around the calendar and the clock of Material: in a larger font their title,
/// days and hours do not fit.
class PickerScale extends StatelessWidget {
  const PickerScale({required this.child, super.key});

  static bool isNarrow(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 360;

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: isNarrow(context) ? 1 : 1.3,
    child: child,
  );
}
