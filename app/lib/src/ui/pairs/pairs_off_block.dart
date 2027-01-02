import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../module_off_block.dart';
import 'pair_text.dart';

/// In place of what a screen of the shared expenses shows, while their [module],
/// or the one of the second currency that the ledger is in, is off (UC-24).
class PairsOffBlock extends StatelessWidget {
  const PairsOffBlock({
    required this.data,
    this.module = Module.sharedExpenses,
    super.key,
  });

  final UserData data;
  final Module module;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ModuleOffBlock(
      data: data,
      title: ledgerOffText(texts, module),
      text: module == Module.secondCurrency
          ? texts.ledgerHidden
          : texts.moduleOffText,
    );
  }
}
