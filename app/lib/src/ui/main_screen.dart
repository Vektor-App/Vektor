import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../local/auth.dart';
import '../local/settings.dart';
import 'app_scope.dart';
import 'control.dart';
import 'feed/feed_section.dart';
import 'logo.dart';
import 'more/more_section.dart';
import 'notifications/capture_warnings.dart';
import 'plan/plan_section.dart';
import 'review/review_builder.dart';
import 'review/review_section.dart';
import 'savings/savings_section.dart';
import 'theme.dart';

/// From this width on, the sections are at the side.
const _wideFrom = 840.0;

/// [count] is of what waits there, [waiting] says it in words.
typedef SectionItem = ({
  IconData icon,
  String label,
  int count,
  String? waiting,
});

/// The main sections.
class MainScreen extends StatefulWidget {
  const MainScreen({required this.session, required this.settings, super.key});

  final Session session;
  final Settings settings;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  var _selected = 0;

  /// The section keeps what it shows when a turned phone gets the other menu.
  final _keys = [for (var i = 0; i < 5; i++) GlobalKey()];

  void _handleSelect(int index) => setState(() => _selected = index);

  @override
  Widget build(BuildContext context) => ReviewBuilder(
    data: widget.session.data,
    builder: (_, review) => StreamBuilder(
      stream: widget.session.data.pairs,
      builder: (context, pairs) => _build(
        context,
        review == null ? 0 : waitingCount(review),
        // Also while the module is off: it is turned on for the answer.
        pairs.data?.where((pair) => pair.isReceived).length ?? 0,
      ),
    ),
  );

  Widget _feed(BuildContext context) {
    final MainScreen(:session, :settings) = widget;
    Widget build(List<Widget> warnings) => FeedSection(
      data: session.data,
      currency: settings.primaryCurrency!,
      timeZone: settings.timeZone!,
      onReview: () => _handleSelect(1),
      captureWarnings: warnings,
    );

    return switch (AppScope.of(context).notifications) {
      null => build(const []),
      final channel => CaptureWarnings(
        session: session,
        currency: settings.primaryCurrency!,
        timeZone: settings.timeZone!,
        channel: channel,
        onReview: () => _handleSelect(1),
        builder: build,
      ),
    };
  }

  Widget _build(BuildContext context, int reviewCount, int invitationCount) {
    final texts = AppLocalizations.of(context);
    final items = <SectionItem>[
      (icon: Icons.notes_rounded, label: texts.feed, count: 0, waiting: null),
      (
        icon: Icons.inbox_outlined,
        label: texts.review,
        count: reviewCount,
        waiting: reviewCount == 0 ? null : texts.feedReview(reviewCount),
      ),
      (
        icon: Icons.article_outlined,
        label: texts.plan,
        count: 0,
        waiting: null,
      ),
      (
        icon: Icons.shield_outlined,
        label: texts.savings,
        count: 0,
        waiting: null,
      ),
      (
        icon: Icons.more_horiz_rounded,
        label: texts.more,
        count: invitationCount,
        waiting: invitationCount == 0
            ? null
            : texts.pairsWaiting(invitationCount),
      ),
    ];
    final isWide = MediaQuery.sizeOf(context).width >= _wideFrom;
    final MainScreen(:session, :settings) = widget;
    final section = KeyedSubtree(
      key: _keys[_selected],
      child: switch (_selected) {
        0 => _feed(context),
        1 => ReviewSection(
          data: session.data,
          currency: settings.primaryCurrency!,
          timeZone: settings.timeZone!,
        ),
        2 => PlanSection(
          data: session.data,
          currency: settings.primaryCurrency!,
          timeZone: settings.timeZone!,
        ),
        3 => SavingsSection(
          data: session.data,
          currency: settings.primaryCurrency!,
          timeZone: settings.timeZone!,
        ),
        _ => MoreSection(
          session: session,
          settings: settings,
          onReview: () => _handleSelect(1),
          onFeed: () => _handleSelect(0),
        ),
      },
    );

    // Tab goes through the whole section, also below the edge, and through the
    // menu apart from it.
    return Scaffold(
      body: SafeArea(
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
            : FocusTraversalGroup(child: section),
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
              for (final (index, (:icon, :label, :count, :waiting))
                  in items.indexed)
                Expanded(
                  child: _Tab(
                    isSelected: index == selected,
                    selectedFill: colorScheme.primaryContainer,
                    onTap: () => onSelect(index),
                    content: (color) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SectionIcon(
                          icon,
                          size: 22,
                          color: color,
                          count: count,
                        ),
                        // Long words and large fonts keep one line.
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              semanticsLabel: _spoken(label, waiting),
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
              child: Row(
                spacing: 10,
                children: [
                  const Logo(size: 32),
                  Expanded(
                    child: Text(
                      AppLocalizations.of(context).appTitle,
                      style: textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
            ),
            for (final (index, (:icon, :label, :count, :waiting))
                in items.indexed)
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
                    _SectionIcon(icon, size: 20, color: color, count: count),
                    Expanded(
                      child: Text(
                        label,
                        semanticsLabel: _spoken(label, waiting),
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

String _spoken(String label, String? waiting) =>
    waiting == null ? label : '$label, $waiting';

class _SectionIcon extends StatelessWidget {
  const _SectionIcon(
    this.icon, {
    required this.size,
    required this.color,
    required this.count,
  });

  final IconData icon;
  final double size;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ExcludeSemantics(
      // With a large font it must not cover the name of the section.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Badge.count(
          count: count,
          maxCount: 99,
          isLabelVisible: count > 0,
          backgroundColor: scheme.primary,
          textColor: scheme.onPrimary,
          child: Icon(icon, size: size, color: color),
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
