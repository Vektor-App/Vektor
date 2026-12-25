import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/original_notification.dart';
import '../../local/review_item.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';

/// A notification that was not recognized (UC-14.7).
class UnrecognizedCard extends StatefulWidget {
  const UnrecognizedCard({
    required this.data,
    required this.item,
    required this.origin,
    required this.isOwn,
    required this.hasTemplate,
    required this.isBusy,
    required this.isRunning,
    required this.onTemplate,
    required this.onEnter,
    required this.onDismiss,
    this.refusal,
    super.key,
  });

  final UserData data;
  final UnrecognizedItem item;

  /// The app and the moment.
  final String origin;

  /// This device has caught it.
  final bool isOwn;

  /// Of the app, on this device.
  final bool hasTemplate;

  /// An action of any card is on its way.
  final bool isBusy;

  /// It is being dismissed.
  final bool isRunning;

  /// Gets the text. Null: not now.
  final ValueChanged<String>? onTemplate;
  final VoidCallback onEnter;

  /// Null: not now.
  final VoidCallback? onDismiss;

  /// Why it was not dismissed.
  final Widget? refusal;

  @override
  State<UnrecognizedCard> createState() => _UnrecognizedCardState();
}

class _UnrecognizedCardState extends State<UnrecognizedCard> {
  /// Null: it is not here.
  late final Future<OriginalNotification?> _original = widget.data.original(
    widget.item.sourceRef,
  );

  @override
  Widget build(BuildContext context) {
    final UnrecognizedCard(
      :item,
      :origin,
      :isOwn,
      :hasTemplate,
      :isBusy,
      :isRunning,
      :onTemplate,
      :onEnter,
      :onDismiss,
      :refusal,
    ) = widget;
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return FutureBuilder(
      future: _original,
      builder: (context, snapshot) {
        final text = snapshot.data?.text;
        final isRead = snapshot.connectionState == ConnectionState.done;

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              MergeSemantics(
                child: Semantics(
                  header: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      WholeWords(
                        texts.unrecognizedTitle,
                        style: textTheme.titleMedium!,
                      ),
                      Text(origin, style: muted),
                      if (item.isUnbound)
                        Text(texts.unrecognizedUnbound, style: muted),
                    ],
                  ),
                ),
              ),
              if (isRead)
                Text(
                  text ??
                      (isOwn
                          ? texts.unrecognizedGone
                          : texts.unrecognizedElsewhere(item.deviceName)),
                ),
              if (text != null) Text(texts.unrecognizedHere, style: muted),
              ?refusal,
              if (text != null)
                SecondaryButton(
                  label: hasTemplate
                      ? texts.unrecognizedCorrect
                      : texts.unrecognizedCreate,
                  semanticsLabel:
                      '${hasTemplate ? texts.unrecognizedCorrect : texts.unrecognizedCreate}, $origin',
                  onPressed: isBusy || onTemplate == null
                      ? null
                      : () => onTemplate(text),
                ),
              Wrap(
                spacing: AppSpace.inline,
                runSpacing: AppSpace.inline,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: isBusy ? null : onDismiss,
                    child: Text(
                      isRunning ? texts.saving : texts.unrecognizedDismiss,
                      semanticsLabel: '${texts.unrecognizedDismiss}, $origin',
                    ),
                  ),
                  TextButton(
                    onPressed: isBusy ? null : onEnter,
                    child: Text(
                      texts.unrecognizedEnter,
                      semanticsLabel: '${texts.unrecognizedEnter}, $origin',
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The line in the place of an [UnrecognizedCard].
class UnrecognizedDone extends StatelessWidget {
  const UnrecognizedDone({
    required this.origin,
    required this.isEntered,
    required this.isLast,
    super.key,
  });

  final String origin;

  /// Else it was dismissed.
  final bool isEntered;

  /// Decided last: it is scrolled to.
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return SeenWhole(
      hasMessage: isLast,
      child: Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.ok,
          title: isEntered
              ? texts.unrecognizedEntered
              : texts.unrecognizedDismissed,
          text: origin,
        ),
      ),
    );
  }
}
