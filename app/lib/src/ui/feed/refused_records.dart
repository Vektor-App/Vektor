import 'package:material_ui/material_ui.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../../l10n/app_localizations.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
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

    final isGroup = widget.entries.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        if (isGroup)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.bad,
              title: texts.feedRefusedCount(widget.entries.length),
              actions: [
                MergeSemantics(
                  child: Semantics(
                    expanded: _isOpen,
                    child: TextButton(
                      onPressed: _handleToggle,
                      child: Text(
                        _isOpen ? texts.feedRefusedHide : texts.feedRefusedShow,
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
