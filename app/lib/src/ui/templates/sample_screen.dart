import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/bank_text.dart';
import '../app_card.dart';
import '../control.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Takes the text of a notification.
class SampleScreen extends StatefulWidget {
  const SampleScreen({
    required this.title,
    required this.text,
    required this.onUse,
    this.taken = const [],
    super.key,
  });

  final String title;
  final String text;

  /// Leaves the screen.
  final Future<void> Function(BuildContext context, String sample) onUse;

  /// These are there already.
  final List<String> taken;

  @override
  State<SampleScreen> createState() => _SampleScreenState();
}

class _SampleScreenState extends State<SampleScreen> {
  final _text = TextEditingController();
  var _isRunning = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _handleUse() async {
    setState(() => _isRunning = true);
    await widget.onUse(context, _text.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    final text = _text.text.trim();
    final missing = text.isEmpty
        ? texts.sampleMissing
        : text.length > maxBankTextLength
        ? texts.sampleTooLong
        : widget.taken.contains(text)
        ? texts.sampleThere
        : null;

    return ScreenLayout(
      header: BackHeader(title: widget.title),
      actions: [
        if (missing != null) ButtonNote(missing),
        MainButton(
          label: _isRunning ? texts.sampleReading : texts.sampleUse,
          onPressed: missing == null && !_isRunning ? _handleUse : null,
        ),
      ],
      children: [
        Locked(
          isLocked: _isRunning,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                Text(widget.text),
                LabeledField(
                  label: texts.sampleField,
                  controller: _text,
                  maxLines: 6,
                  isVerbatim: true,
                  keyboardType: TextInputType.multiline,
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
        ),
        WarningBlock(
          tone: Tone.info,
          icon: Icons.lock_outline_rounded,
          title: texts.samplePrivate,
          text: texts.samplePrivateText,
        ),
      ],
    );
  }
}
