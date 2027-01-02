import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'card_columns.dart';
import 'read_whole.dart';
import 'theme.dart';
import 'whole_words.dart';

/// Cards from the top in [CardColumns] and the main action at the bottom, on a
/// wide window after the cards, of a form under the last one. When they do not
/// fit, the whole screen scrolls; only [keyboardAction] and [keyboardNote] stay
/// above the keyboard, with [isHeld] also without one, and then the
/// [heldActions] too.
class ScreenLayout extends StatelessWidget {
  const ScreenLayout({
    required this.children,
    this.header,
    this.notice,
    this.actions = const [],
    this.keyboardAction,
    this.keyboardNote,
    this.isHeld = false,
    this.heldActions = const [],
    this.side = const [],
    this.isForm = false,
    this.isAlone = false,
    super.key,
  });

  final Widget? header;

  /// The result of the last action. Above all columns, so the cards stay in
  /// theirs when it comes.
  final Widget? notice;
  final List<Widget> children;
  final List<Widget> actions;

  /// The one of [actions] that has to be seen while the user types.
  final Widget? keyboardAction;

  /// The one of [actions] that says why [keyboardAction] cannot be pressed.
  final Widget? keyboardNote;

  /// [keyboardAction] is always seen: a message at the top asks for it.
  final bool isHeld;

  /// Those of [actions] that are under the [keyboardAction]. While the user types
  /// they are at the end of the screen: the content needs the room. When they
  /// take more than a half of the screen, they scroll by themselves.
  final List<Widget> heldActions;

  /// Stays in sight beside all the rest and is read after it, only for the editor
  /// of a statement template. Only where [columnsFor] gives two columns.
  final List<Widget> side;

  /// On a wide window the [actions] stand under the last card.
  final bool isForm;

  /// Before the first screen of the app: one card in the centre.
  final bool isAlone;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height - keyboard;
    // On less than [min] it would leave no line of the field.
    bool hasRoom(double min) =>
        (isHeld || keyboard > 0) &&
        height >= MediaQuery.textScalerOf(context).scale(min);
    final holdsOthers = heldActions.isNotEmpty && keyboard == 0 && hasRoom(140);
    final held = [
      if (hasRoom(180)) ?keyboardNote,
      if (hasRoom(140)) ?keyboardAction,
      if (holdsOthers) ...heldActions,
    ];
    final rest = [
      for (final action in actions)
        if (!held.contains(action)) action,
    ];
    final textScale = textScaleOf(context);
    final isCentred =
        isAlone && MediaQuery.sizeOf(context).width > AtMost.field;

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Not `SliverFillRemaining`: it asks for the height before the
        // layout, which the `LayoutBuilder` of a title cannot tell.
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = columnsFor(constraints.maxWidth, textScale, 2) > 1;
              final isInColumn = isForm && isWide && rest.isNotEmpty;

              return SingleChildScrollView(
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
                    mainAxisAlignment: isCentred
                        ? MainAxisAlignment.center
                        : isWide
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 2 * AppSpace.betweenCards,
                    children: [
                      CardGroup(
                        children: [
                          ?header,
                          ?notice,
                          CardColumns(
                            end: isInColumn ? CardGroup(children: rest) : null,
                            children: children,
                          ),
                        ],
                      ),
                      if (rest.isNotEmpty && !isInColumn)
                        AtMost(
                          width: AtMost.field,
                          child: CardGroup(children: rest),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (held.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.screenEdge,
              vertical: AppSpace.inline,
            ),
            // On the web a touch outside the field closes the keyboard:
            // the button would move away from under the finger.
            child: TextFieldTapRegion(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: holdsOthers
                      ? height / 2 - 2 * AppSpace.inline
                      : double.infinity,
                ),
                child: SingleChildScrollView(
                  primary: false,
                  child: AtMost(
                    width: AtMost.field,
                    child: CardGroup(children: held),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: side.isEmpty
              ? ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isAlone ? AtMost.field : double.infinity,
                  ),
                  child: column,
                )
              : Row(
                  children: [
                    Expanded(child: ReadWhole(child: column)),
                    Expanded(
                      child: ReadWhole(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: SingleChildScrollView(
                            primary: false,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.screenEdge,
                              vertical: AppSpace.cardPadding,
                            ),
                            child: CardGroup(children: side),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A screen with a long list: its title and the blocks of the list under one
/// another, see [blocksOf]. Only what is near the window is built.
class LongScreen extends StatelessWidget {
  const LongScreen({required this.children, this.end, super.key});

  final List<Widget> children;

  /// Under the list. It is always built: a button in it keeps the focus, and a
  /// card its state, however long the list becomes.
  final Widget? end;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: CustomScrollView(
        primary: true,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.screenEdge,
              vertical: AppSpace.cardPadding,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverList.separated(
                  itemCount: children.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpace.betweenCards),
                  itemBuilder: (_, index) => children[index],
                ),
                if (end case final end?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpace.betweenCards,
                      ),
                      child: end,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The title of a screen that was opened from another one.
class BackHeader extends StatelessWidget {
  const BackHeader({
    required this.title,
    this.subtitle,
    this.onBack,
    this.isLocked = false,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// Closes the screen by default.
  final VoidCallback? onBack;

  /// The arrow is disabled.
  final bool isLocked;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      BackArrow(
        onPressed: isLocked
            ? null
            : onBack ?? () => Navigator.of(context).pop(),
      ),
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
          AtMost(
            width: AtMost.line,
            child: WholeWords(
              subtitle,
              style: textTheme.bodySmall!.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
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
  Widget build(BuildContext context) =>
      AtMost(width: AtMost.field, child: _build(context));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return FilledButton(
      onPressed: onPressed,
      style: isDestructive
          ? controlStyle(scheme, content: scheme.onError, fill: scheme.error)
          : null,
      // Two lines of a large font are higher than the button.
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.inline),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// An action in the middle of a screen that needs more weight than a text
/// button.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.label,
    required this.onPressed,
    this.semanticsLabel,
    this.isDestructive = false,
    super.key,
  });

  final String label;

  /// For a screen reader, when several buttons have the same [label].
  final String? semanticsLabel;

  /// Null: disabled.
  final VoidCallback? onPressed;
  final bool isDestructive;

  static const _sides = 18.0;

  /// With the [label] on one line.
  double widthIn(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: Theme.of(context).textTheme.labelLarge,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();

    // The renderer rounds, so a pixel is left.
    return width + 2 * _sides + 1;
  }

  @override
  Widget build(BuildContext context) =>
      AtMost(width: AtMost.field, child: _build(context));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return TextButton(
      onPressed: onPressed,
      style:
          controlStyle(
            scheme,
            content: isDestructive ? scheme.error : scheme.onPrimaryContainer,
            fill: scheme.primaryContainer,
          ).merge(
            TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: _sides,
                vertical: 12,
              ),
            ),
          ),
      child: Builder(
        builder: (context) => WholeWords(
          label,
          style: DefaultTextStyle.of(context).style,
          semanticsLabel: semanticsLabel,
        ),
      ),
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
