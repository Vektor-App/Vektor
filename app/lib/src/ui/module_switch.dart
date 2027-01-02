import 'package:material_ui/material_ui.dart';

import 'app_card.dart';
import 'control.dart';
import 'theme.dart';

/// An optional part of the app: what it is for, and whether it is on. For a card
/// with rows.
class ModuleSwitch extends StatelessWidget {
  const ModuleSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
    this.text,
    this.semanticsLabel,
    super.key,
  });

  final String title;
  final String? text;
  final bool value;

  /// Null: it cannot be changed.
  final ValueChanged<bool>? onChanged;

  /// Of the [title], where several have the same one.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Semantics(
      toggled: value,
      child: Control(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        padding: const EdgeInsets.symmetric(
          horizontal: AppCard.rowPadding,
          vertical: AppSpace.inline,
        ),
        child: Row(
          spacing: AppSpace.betweenCards,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, semanticsLabel: semanticsLabel),
                  if (text case final text?)
                    Text(
                      text,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            // The whole line is pressed.
            ExcludeFocus(
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: Switch(
                    value: value,
                    onChanged: (_) {},
                    thumbColor: WidgetStatePropertyAll(colorScheme.surface),
                    trackColor: WidgetStatePropertyAll(
                      value
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                    trackOutlineColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                    // Of one size in both states.
                    thumbIcon: const WidgetStatePropertyAll(Icon(null)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
