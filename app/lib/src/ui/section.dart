import 'package:material_ui/material_ui.dart';

import 'card_columns.dart';
import 'theme.dart';
import 'whole_words.dart';

/// One of the main sections: its title, if any, with a [subtitle], and its cards.
class Section extends StatelessWidget {
  const Section({
    this.title,
    this.subtitle,
    this.children = const [],
    super.key,
  });

  /// Of a phone.
  static const width = 390.0;

  final String? title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(AppSpace.screenEdge),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        if (title case final title?)
          Padding(
            padding: const EdgeInsets.only(left: 10, top: AppSpace.inline),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: WholeWords(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium!,
                  ),
                ),
                if (subtitle case final subtitle?)
                  AtMost(
                    width: AtMost.line,
                    child: Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        CardColumns(children: children),
      ],
    ),
  );
}
