import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'theme.dart';
import 'whole_words.dart';

/// The title of one of several steps, and how many of them are done.
class StepBar extends StatelessWidget {
  const StepBar({
    required this.step,
    required this.count,
    required this.title,
    this.subtitle,
    this.leading,
    super.key,
  });

  /// From 1.
  final int step;
  final int count;
  final String title;
  final String? subtitle;

  /// Before the title: the way back.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final rail = AppColors.of(context).rail;
    final muted = colorScheme.onSurfaceVariant;
    // Else the title takes most of a small screen.
    final isLarge = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 12, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 6,
            children: [
              leading ?? const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context).stepOf(step, count),
                      style: textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    Semantics(
                      header: true,
                      child: WholeWords(
                        title,
                        style: isLarge
                            ? textTheme.titleLarge!
                            : textTheme.headlineMedium!,
                      ),
                    ),
                    if (subtitle case final subtitle?)
                      Text(
                        subtitle,
                        style:
                            (isLarge
                                    ? textTheme.bodySmall
                                    : textTheme.bodyMedium)
                                ?.copyWith(color: muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              spacing: 6,
              children: [
                for (var i = 1; i <= count; i++)
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: ShapeDecoration(
                        color: i <= step ? colorScheme.primary : rail,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
