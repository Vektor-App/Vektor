import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/statement_parser.dart';
import '../app_card.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'statement_text.dart';

/// The lines of the file that the template cannot read, with the reasons.
class StatementUnread extends StatefulWidget {
  const StatementUnread(this.lines, {super.key});

  final List<UnparsedLine> lines;

  @override
  State<StatementUnread> createState() => _StatementUnreadState();
}

class _StatementUnreadState extends State<StatementUnread> {
  var _shown = firstLines;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final lines = widget.lines;
    final rest = lines.length - _shown;
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              texts.statementLeftOut,
              style: textTheme.titleMedium!,
            ),
          ),
          Text(texts.statementLeftOutText),
          for (final (:lineNo, :text, :reason) in lines.take(_shown))
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    texts.statementLine(lineNo, unparsedText(texts, reason)),
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ],
              ),
            ),
          if (rest > 0)
            TextButton(
              onPressed: () => setState(() => _shown += moreLines),
              child: Text(
                texts.statementMore(rest < moreLines ? rest : moreLines),
              ),
            ),
        ],
      ),
    );
  }
}
