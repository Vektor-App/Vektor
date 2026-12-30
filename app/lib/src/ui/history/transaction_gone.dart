import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Instead of a screen of a transaction that another device has deleted.
class TransactionGone extends StatelessWidget {
  const TransactionGone({
    required this.title,
    this.isByThis = false,
    super.key,
  });

  /// Of the screen.
  final String title;

  /// It was deleted here, and the answer of the server was lost.
  final bool isByThis;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(
        title: title,
        onBack: isByThis ? () => Navigator.of(context).pop(true) : null,
      ),
      children: [
        Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.info,
            title: isByThis ? texts.transactionDeleted : texts.transactionGone,
            text: isByThis ? null : texts.transactionGoneText,
          ),
        ),
      ],
    );
  }
}
