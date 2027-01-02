import 'package:material_ui/material_ui.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
import '../../local/device.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../single_action.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before a device is signed out.
class EndDeviceScreen extends StatefulWidget {
  const EndDeviceScreen({
    required this.session,
    required this.device,
    super.key,
  });

  final Session session;
  final Device device;

  @override
  State<EndDeviceScreen> createState() => _EndDeviceScreenState();
}

class _EndDeviceScreenState extends State<EndDeviceScreen> with SingleAction {
  /// A device that has signed in again has several.
  late final _open = [...widget.device.sessionIds];

  /// The answer about the first one of [_open] was lost: it may have ended.
  var _isUnconfirmed = false;

  void _handleEnd() => start(() async {
    while (_open.isNotEmpty) {
      try {
        await widget.session.endSession(_open.first);
      } on ServerUnavailable {
        _isUnconfirmed = true;
        rethrow;
      }

      _isUnconfirmed = false;
      _open.removeAt(0);
    }

    // Not when it was closed meanwhile: that would close the one below.
    if (mounted && ModalRoute.isCurrentOf(context) == true) {
      Navigator.of(context).pop();
    }
  });

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final device = widget.device;

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      final count = device.sessionIds.length;
      final ended = count - _open.length;

      return ScreenLayout(
        header: BackHeader(title: texts.endDeviceTitle, subtitle: device.name),
        actions: [
          MainButton(
            label: isRunning
                ? texts.endDeviceRunning
                : error != null
                ? texts.tryAgain
                : texts.endDeviceAction,
            onPressed: isRunning ? null : _handleEnd,
            isDestructive: true,
          ),
          TextButton(
            onPressed: isRunning || _isUnconfirmed
                ? null
                : () => Navigator.of(context).pop(),
            child: Text(texts.endDeviceKeep),
          ),
        ],
        notice: error == null
            ? null
            : CardGroup(
                children: [
                  RefusalBlock(code: error.code),
                  if (ended > 0)
                    WarningBlock(
                      tone: Tone.warn,
                      title: texts.endDevicePartly,
                      text: texts.endDevicePartlyText(ended, count),
                    ),
                ],
              ),
        children: [
          AppCard(child: Text(texts.endDeviceText, style: textTheme.bodyLarge)),
        ],
      );
    });
  }
}
