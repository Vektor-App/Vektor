import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Says that the app cannot find a shop in the place of this [name]. Closes with
/// true.
class NameScreen extends StatelessWidget {
  const NameScreen({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.nameTitle),
      actions: [
        MainButton(
          label: texts.nameBack,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Text(name, style: Theme.of(context).textTheme.titleMedium),
              Text(texts.nameNotSaved),
            ],
          ),
        ),
        WarningBlock(
          tone: Tone.warn,
          title: texts.nameNotFound,
          text: texts.nameNotFoundText,
        ),
      ],
    );
  }
}
