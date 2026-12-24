import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'theme.dart';
import 'whole_words.dart';

/// Blocks from the top and the main action at the bottom. When they do not fit,
/// the whole screen scrolls; only [keyboardAction] stays above the keyboard. On
/// a wide window it is a column of phone size.
class ScreenLayout extends StatelessWidget {
  const ScreenLayout({
    required this.children,
    this.header,
    this.actions = const [],
    this.keyboardAction,
    super.key,
  });

  final Widget? header;
  final List<Widget> children;
  final List<Widget> actions;

  /// The one of [actions] that has to be seen while the user types.
  final Widget? keyboardAction;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height - keyboard;
    // On less it would leave no line of the field.
    final hasRoom = height >= MediaQuery.textScalerOf(context).scale(140);
    final held = keyboard > 0 && hasRoom ? keyboardAction : null;
    final rest = [
      for (final action in actions)
        if (!identical(action, held)) action,
    ];

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390, maxHeight: 844),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Not `SliverFillRemaining`: it asks for the height before the
                // layout, which the `LayoutBuilder` of a title cannot tell.
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.screenEdge,
                        vertical: AppSpace.cardPadding,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: max(
                            0,
                            constraints.maxHeight - 2 * AppSpace.cardPadding,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          spacing: 2 * AppSpace.betweenCards,
                          children: [
                            _Blocks([?header, ...children]),
                            if (rest.isNotEmpty) _Blocks(rest),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (held != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.screenEdge,
                      vertical: AppSpace.inline,
                    ),
                    // On the web a touch outside the field closes the keyboard:
                    // the button would move away from under the finger.
                    child: TextFieldTapRegion(child: held),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Blocks extends StatelessWidget {
  const _Blocks(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpace.betweenCards,
    children: children,
  );
}

/// The title of a screen that was opened from another one.
class BackHeader extends StatelessWidget {
  const BackHeader({
    required this.title,
    this.subtitle,
    this.onBack,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// Closes the screen by default.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      BackArrow(onPressed: onBack ?? () => Navigator.of(context).pop()),
      Expanded(
        child: ScreenTitle(title: title, subtitle: subtitle),
      ),
    ],
  );
}

class ScreenTitle extends StatelessWidget {
  const ScreenTitle({required this.title, this.subtitle, super.key});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: WholeWords(title, style: textTheme.titleLarge!),
        ),
        if (subtitle case final subtitle?)
          WholeWords(
            subtitle,
            style: textTheme.bodySmall!.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class BackArrow extends StatelessWidget {
  const BackArrow({required this.onPressed, super.key});

  /// Null: disabled.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: AppLocalizations.of(context).back,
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
    final scheme = Theme.of(context).colorScheme;

    return FilledButton(
      onPressed: onPressed,
      style: isDestructive
          ? controlStyle(scheme, content: scheme.onError, fill: scheme.error)
          : null,
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// An action in the middle of a screen that needs more weight than a text
/// button.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;

  /// Null: disabled.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return TextButton(
      onPressed: onPressed,
      style:
          controlStyle(
            scheme,
            content: scheme.onPrimaryContainer,
            fill: scheme.primaryContainer,
          ).merge(
            TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
          ),
      child: Text(label),
    );
  }
}

/// Why the main button cannot be pressed, or a remark at it.
class ButtonNote extends StatelessWidget {
  const ButtonNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Text(
      text,
      textAlign: TextAlign.center,
      style: textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
    );
  }
}
