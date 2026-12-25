import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';

/// Another amount of one item, only for the period that opens. Closes with it;
/// nothing is sent.
class ItemAmountScreen extends StatefulWidget {
  const ItemAmountScreen({
    required this.name,
    required this.amount,
    required this.planned,
    super.key,
  });

  final String name;
  final Money amount;

  /// Of the plan.
  final Money planned;

  @override
  State<ItemAmountScreen> createState() => _ItemAmountScreenState();
}

class _ItemAmountScreenState extends State<ItemAmountScreen> {
  late final _amount = TextEditingController(
    text: moneyInputText(context, widget.amount),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ItemAmountScreen(:name, :planned) = widget;
    final amount = AmountField.parse(_amount.text, planned.currency);
    void handleUse() => Navigator.of(context).pop(amount);

    final button = MainButton(
      label: texts.payoutItemUse,
      onPressed: amount == null ? null : handleUse,
    );
    final note = amount == null ? ButtonNote(texts.payoutItemMissing) : null;

    return ScreenLayout(
      header: BackHeader(title: name, subtitle: texts.payoutItemOnly),
      actions: [
        ?note,
        button,
        if (amount != planned)
          TextButton(
            onPressed: () => Navigator.of(context).pop(planned),
            child: Text(texts.payoutItemPlanned(moneyText(context, planned))),
          ),
      ],
      keyboardAction: button,
      keyboardNote: note,
      children: [
        SunBlock(
          child: AmountField(
            label: texts.entryAmount,
            controller: _amount,
            currency: planned.currency,
            isLarge: true,
            autofocus: true,
            hint: texts.payoutItemPlannedHint(moneyText(context, planned)),
            onChanged: (_) => setState(() {}),
            onSubmitted: amount == null ? null : handleUse,
          ),
        ),
      ],
    );
  }
}
