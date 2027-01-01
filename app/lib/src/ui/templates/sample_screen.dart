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
import 'saved_notifications.dart';

/// Takes the text of a notification.
class SampleScreen extends StatefulWidget {
  const SampleScreen({
    required this.title,
    required this.text,
    required this.saved,
    required this.onUse,
    this.labelOf,
    this.taken = const [],
    super.key,
  });

  final String title;
  final String text;

  /// Those that this device has caught.
  final Future<SavedTexts> saved;

  /// Leaves the screen. The package is that of a saved one.
  final Future<void> Function(
    BuildContext context,
    String sample,
    String? package,
  )
  onUse;

  /// See [SavedNotifications.labelOf].
  final String Function(String package)? labelOf;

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

  Future<void> _handleUse(String text, [String? package]) async {
    setState(() => _isRunning = true);
    await widget.onUse(context, text, package);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: widget.saved,
    builder: (context, snapshot) => _build(context, snapshot.data),
  );

  /// The [saved] are null until they are read.
  Widget _build(BuildContext context, SavedTexts? saved) {
    final texts = AppLocalizations.of(context);

    final text = _text.text.trim();
    final missing = text.isEmpty
        ? texts.sampleMissing
        : text.length > maxBankTextLength
        ? texts.sampleTooLong
        : widget.taken.contains(text)
        ? texts.sampleThere
        : null;
    final list = [
      for (final one in saved?.list ?? const <SavedText>[])
        if (!widget.taken.contains(one.text)) one,
    ];

    return ScreenLayout(
      header: BackHeader(
        title: list.isEmpty ? widget.title : texts.sampleChoose,
      ),
      actions: [
        if (missing != null) ButtonNote(missing),
        MainButton(
          label: _isRunning ? texts.sampleReading : texts.sampleUse,
          onPressed: missing == null && !_isRunning
              ? () => _handleUse(text)
              : null,
        ),
      ],
      children: [
        if (list.isNotEmpty)
          Locked(
            isLocked: _isRunning,
            child: SavedNotifications(
              saved: list,
              now: saved!.now,
              labelOf: widget.labelOf,
              onUse: (one) => _handleUse(one.text, one.package),
            ),
          ),
        Locked(
          isLocked: _isRunning,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenFields,
              children: [
                Text(widget.text),
                LabeledField(
                  label: list.isEmpty ? texts.sampleField : texts.samplePaste,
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
