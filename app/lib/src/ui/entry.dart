import 'package:material_ui/material_ui.dart';

import 'app_card.dart';
import 'theme.dart';

/// A line that opens a screen, with what is chosen there now. For a card with
/// rows.
class Entry extends StatelessWidget {
  const Entry({
    required this.title,
    required this.onTap,
    this.text,
    this.value,
    super.key,
  });

  final String title;
  final String? text;
  final String? value;

  /// Null: nothing to change.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(AppRadius.inner),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSize.touchTarget),
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Row(
              spacing: AppSpace.inline,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: textTheme.bodyLarge),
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
                if (value case final value?)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (onTap != null) const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
