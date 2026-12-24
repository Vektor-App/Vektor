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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // With a long value or a large font it goes to the next
                      // line.
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: AppSpace.inline,
                        children: [
                          Text(title, style: textTheme.bodyLarge),
                          if (value case final value?)
                            Text(
                              value,
                              style: textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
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
                // The values of a card end in one column.
                onTap == null
                    ? const SizedBox(width: 24)
                    : const Icon(Icons.chevron_right_rounded, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
