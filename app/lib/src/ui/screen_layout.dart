import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'theme.dart';

/// Blocks from the top and the main action at the bottom. When they do not fit,
/// the whole screen scrolls. On a wide window it is a column of phone size.
class ScreenLayout extends StatelessWidget {
  const ScreenLayout({
    required this.children,
    this.header,
    this.actions = const [],
    super.key,
  });

  final Widget? header;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390, maxHeight: 844),
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.screenEdge,
                    vertical: AppSpace.cardPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpace.betweenCards,
                    children: [
                      ?header,
                      ...children,
                      if (actions.isNotEmpty) const Spacer(),
                      ...actions,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The title of a screen that was opened from another one.
class BackHeader extends StatelessWidget {
  const BackHeader({
    required this.title,
    this.subtitle,
    this.tooltip,
    this.onBack,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// "Back" by default.
  final String? tooltip;

  /// Closes the screen by default.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Row(
      spacing: 6,
      children: [
        BackArrow(
          onPressed: onBack ?? () => Navigator.of(context).pop(),
          tooltip: tooltip,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: textTheme.titleLarge),
              ),
              if (subtitle case final subtitle?)
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class BackArrow extends StatelessWidget {
  const BackArrow({required this.onPressed, this.tooltip, super.key});

  /// Null: disabled.
  final VoidCallback? onPressed;

  /// "Back" by default.
  final String? tooltip;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: tooltip ?? AppLocalizations.of(context).back,
    icon: const Icon(Icons.chevron_left_rounded, size: 32),
  );
}

/// The main button of a screen.
class MainButton extends StatelessWidget {
  const MainButton({
    required this.label,
    required this.onPressed,
    this.isDestructive = false,
    super.key,
  });

  final String label;

  /// Null: disabled.
  final VoidCallback? onPressed;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final ColorScheme(:error, :onError) = Theme.of(context).colorScheme;

    return FilledButton(
      onPressed: onPressed,
      style: isDestructive
          ? FilledButton.styleFrom(
              backgroundColor: error,
              foregroundColor: onError,
            )
          : null,
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}
