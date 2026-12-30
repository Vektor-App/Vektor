import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../module_off_block.dart';

/// In place of what a screen of the debts shows, while their module is off
/// (UC-24).
class DebtsOffBlock extends StatelessWidget {
  const DebtsOffBlock({required this.data, super.key});

  final UserData data;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ModuleOffBlock(
      data: data,
      title: texts.moduleOff(texts.debts),
      text: texts.moduleOffText,
    );
  }
}
