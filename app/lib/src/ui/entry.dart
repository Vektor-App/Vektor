import 'package:material_ui/material_ui.dart';

import 'app_card.dart';
import 'card_columns.dart';
import 'control.dart';
import 'theme.dart';
import 'whole_words.dart';

/// A line that opens a screen, with what is chosen there now. For a card with
/// rows.
class Entry extends StatelessWidget {
  const Entry({
    required this.title,
    required this.onTap,
    this.text,
    this.value,
    this.wrapsValue = false,
    super.key,
  });

  final String title;
  final String? text;
  final String? value;

  /// A long [value] goes on in the next line instead of getting smaller.
  final bool wrapsValue;

  /// Null: nothing to change.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    final valueStyle = textTheme.bodyLarge!.copyWith(
      fontWeight: FontWeight.w700,
    );

    const padding = EdgeInsets.symmetric(
      horizontal: AppCard.rowPadding,
      vertical: 4,
    );
    final line = Row(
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
                  WholeWords(title, style: textTheme.bodyLarge!),
                  if (value case final value?)
                    wrapsValue
                        ? WholeWords(value, style: valueStyle)
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(value, style: valueStyle),
                          ),
                ],
              ),
              if (text case final text?)
                AtMost(
                  width: AtMost.line,
                  child: Text(
                    text,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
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
    );

    return onTap == null
        ? MergeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: AppSize.touchTarget),
              padding: padding,
              child: line,
            ),
          )
        : Control(onTap: onTap, padding: padding, child: line);
  }
}
