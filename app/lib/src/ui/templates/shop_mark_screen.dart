import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/template_preview.dart';
import '../app_card.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before any name in one place of the texts is read as a shop. Closes with
/// the template that does it.
class ShopMarkScreen extends StatelessWidget {
  const ShopMarkScreen({required this.mark, super.key});

  final ShopMark mark;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.shopMarkTitle),
      actions: [
        MainButton(
          label: texts.shopMarkUse,
          onPressed: () => Navigator.of(context).pop(mark.template),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(texts.shopMarkCancel),
        ),
      ],
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Text(mark.name, style: Theme.of(context).textTheme.titleMedium),
              Text(texts.shopMarkText),
            ],
          ),
        ),
        WarningBlock(
          tone: Tone.warn,
          title: texts.shopMarkWarning,
          text: texts.shopMarkWarningText,
        ),
      ],
    );
  }
}
