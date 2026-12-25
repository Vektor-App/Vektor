import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/own_words.dart';
import '../whole_words.dart';
import 'word_screen.dart';

/// The words that the user has explained, each can be taken back.
class OwnWordRows extends StatelessWidget {
  const OwnWordRows({required this.words, required this.onRemove, super.key});

  final List<OwnWord> words;

  /// Null: the template cannot be changed here now.
  final ValueChanged<String>? onRemove;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Column(
      children: [
        for (final (:text, :meaning) in words)
          Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(
                        builder: (context) => WholeWords(
                          text,
                          style: DefaultTextStyle.of(context).style,
                        ),
                      ),
                      Text(meaningText(texts, meaning), style: muted),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: texts.wordRemove(text),
                icon: const Icon(Icons.close_rounded),
                onPressed: onRemove == null ? null : () => onRemove!(text),
              ),
            ],
          ),
      ],
    );
  }
}
