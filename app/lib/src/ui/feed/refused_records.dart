import 'package:material_ui/material_ui.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../../l10n/app_localizations.dart';
import '../control.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'refused_record.dart';

/// What the server has refused and has to be entered again. Two and more are one block that opens, so that
/// the main number under it stays in sight.
class RefusedRecords extends StatefulWidget {
  const RefusedRecords({
    required this.entries,
    required this.buildRecord,
    super.key,
  });

  final List<OutboxEntry> entries;
  final RefusedRecord Function(OutboxEntry entry) buildRecord;

  @override
  State<RefusedRecords> createState() => _RefusedRecordsState();
}

class _RefusedRecordsState extends State<RefusedRecords> {
  var _isOpen = false;

  void _handleToggle() => setState(() => _isOpen = !_isOpen);

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    final title = texts.feedRefusedCount(widget.entries.length);
    final isGroup = widget.entries.length > 1;
    final isLargeFont = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        if (isGroup)
          Semantics(
            liveRegion: true,
            child: isLargeFont
                ? _Line(title: title, isOpen: _isOpen, onTap: _handleToggle)
                : WarningBlock(
                    tone: Tone.bad,
                    title: title,
                    actions: [
                      MergeSemantics(
                        child: Semantics(
                          expanded: _isOpen,
                          child: TextButton(
                            onPressed: _handleToggle,
                            child: Text(
                              _isOpen
                                  ? texts.feedRefusedHide
                                  : texts.feedRefusedShow,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        if (!isGroup || _isOpen)
          for (final entry in widget.entries)
            // The block above has told of them already.
            Semantics(liveRegion: !isGroup, child: widget.buildRecord(entry)),
      ],
    );
  }
}

/// In a large font the block with its button would push the main number out.
class _Line extends StatelessWidget {
  const _Line({required this.title, required this.isOpen, required this.onTap});

  final String title;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final (:background, :foreground) = Tone.bad.colors(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: const BorderRadius.all(AppRadius.inner),
      ),
      child: MergeSemantics(
        child: Semantics(
          expanded: isOpen,
          child: Control(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            style: controlStyle(colorScheme, content: foreground),
            child: Row(
              spacing: AppSpace.inline,
              children: [
                Expanded(
                  child: WholeWords(
                    title,
                    style: textTheme.bodyMedium!.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  isOpen
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
