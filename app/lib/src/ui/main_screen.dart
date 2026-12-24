import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../local/auth.dart';
import '../local/settings.dart';
import 'control.dart';
import 'empty_state.dart';
import 'feed/feed_section.dart';
import 'more/more_section.dart';
import 'plan/plan_section.dart';
import 'section.dart';
import 'theme.dart';

/// From this width on, the sections are at the side.
const _wideFrom = 840.0;

typedef SectionItem = ({IconData icon, String label});

/// The main sections. "Review" and "Savings" only say what will be there.
class MainScreen extends StatefulWidget {
  const MainScreen({required this.session, required this.settings, super.key});

  final Session session;
  final Settings settings;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  var _selected = 0;

  void _handleSelect(int index) => setState(() => _selected = index);

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final items = <SectionItem>[
      (icon: Icons.notes_rounded, label: texts.feed),
      (icon: Icons.inbox_outlined, label: texts.review),
      (icon: Icons.article_outlined, label: texts.plan),
      (icon: Icons.shield_outlined, label: texts.savings),
      (icon: Icons.more_horiz_rounded, label: texts.more),
    ];
    final isWide = MediaQuery.sizeOf(context).width >= _wideFrom;
    final MainScreen(:session, :settings) = widget;
    final section = switch (_selected) {
      0 => FeedSection(
        data: session.data,
        currency: settings.primaryCurrency!,
        timeZone: settings.timeZone!,
        onReview: () => _handleSelect(1),
      ),
      1 => StreamBuilder(
        stream: session.data.feed,
        builder: (_, feed) {
          final count = feed.data?.view?.current.reviewCount ?? 0;

          return _soon(
            texts.review,
            texts.reviewSoon,
            count > 0 ? texts.reviewSoonWaiting(count) : texts.reviewSoonText,
          );
        },
      ),
      2 => PlanSection(
        data: session.data,
        currency: settings.primaryCurrency!,
        timeZone: settings.timeZone!,
      ),
      3 => _soon(texts.savings, texts.savingsSoon, texts.savingsSoonText),
      _ => MoreSection(session: session, settings: settings),
    };

    return Scaffold(
      body: SafeArea(
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tab goes through the menu, then through the section.
                  FocusTraversalGroup(
                    child: SideBar(
                      items: items,
                      selected: _selected,
                      onSelect: _handleSelect,
                    ),
                  ),
                  Expanded(child: FocusTraversalGroup(child: section)),
                ],
              )
            : section,
      ),
      bottomNavigationBar: isWide
          ? null
          : BottomBar(
              items: items,
              selected: _selected,
              onSelect: _handleSelect,
            ),
    );
  }
}

/// What will be in a section that is not made yet.
Widget _soon(String section, String title, String text) => Section(
  title: section,
  child: EmptyState(title: title, text: text),
);

/// The sections on a phone.
class BottomBar extends StatelessWidget {
  const BottomBar({
    required this.items,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<SectionItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Material(
      color: colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.inline),
          child: Row(
            children: [
              for (final (index, (:icon, :label)) in items.indexed)
                Expanded(
                  child: _Tab(
                    isSelected: index == selected,
                    selectedFill: colorScheme.primaryContainer,
                    onTap: () => onSelect(index),
                    content: (color) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 22, color: color),
                        // Long words and large fonts keep one line.
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: textTheme.labelSmall?.copyWith(
                                color: color,
                              ),
                            ),
                          ),
                        ),
                      ],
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

/// The sections on a wide window.
class SideBar extends StatelessWidget {
  const SideBar({
    required this.items,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<SectionItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return SizedBox(
      width: 236,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.screenEdge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Text(
                AppLocalizations.of(context).appTitle,
                style: textTheme.titleLarge,
              ),
            ),
            for (final (index, (:icon, :label)) in items.indexed)
              _Tab(
                isSelected: index == selected,
                selectedFill: colorScheme.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                onTap: () => onSelect(index),
                content: (color) => Row(
                  spacing: 14,
                  children: [
                    Icon(icon, size: 20, color: color),
                    Expanded(
                      child: Text(
                        label,
                        style: textTheme.bodyLarge?.copyWith(color: color),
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
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.isSelected,
    required this.selectedFill,
    required this.onTap,
    required this.content,
    this.padding = EdgeInsets.zero,
  });

  final bool isSelected;
  final Color selectedFill;
  final EdgeInsets padding;
  final VoidCallback onTap;
  final Widget Function(Color color) content;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Control(
      onTap: onTap,
      isSelected: isSelected,
      radius: AppRadius.chip,
      padding: padding,
      style: controlStyle(
        scheme,
        content: scheme.primary,
        fill: isSelected ? selectedFill : Colors.transparent,
        isRingInside: true,
      ),
      child: content(isSelected ? scheme.primary : scheme.onSurfaceVariant),
    );
  }
}
