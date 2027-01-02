import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../choice_screen.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../plan/plan_item_text.dart';
import '../savings/savings_text.dart';
import 'change_content.dart';
import 'change_form.dart';

/// Another amount of a payment, of an event or of the everyday spending
/// (UC-19).
class ItemChangeScreen extends StatefulWidget {
  const ItemChangeScreen({required this.of, this.change, super.key});

  final ChangeContext of;

  /// Null for a new one.
  final PlanAmountChange? change;

  @override
  State<ItemChangeScreen> createState() => _ItemChangeScreenState();
}

class _ItemChangeScreenState extends State<ItemChangeScreen> {
  late final _amount = TextEditingController(
    text: switch (widget.change) {
      null => '',
      PlanAmountChange(:final amount) => moneyInputText(context, amount),
    },
  );

  /// By the id. Without what is over.
  late final _items = {
    for (final item in widget.of.plan.items)
      if (item.contentFrom(widget.of.plan.today).firstOrNull case final content?
          when content is MandatoryPayment ||
              content is EverydaySpending ||
              content is YearlyEvent &&
                  nextEvent(content, widget.of.plan.today) != null)
        item.id: item,
  };
  late String? _itemId = _items[widget.change?.itemId]?.id;
  late var _from = widget.change?.from ?? widget.of.plan.from;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String _nameOf(String id) =>
      potName(AppLocalizations.of(context), widget.of.plan.items, id);

  Money _amountOf(String id) => amountOf(contentOn(_items[id], _from))!;

  Future<void> _handleItem() async {
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: AppLocalizations.of(context).scenarioWhat,
          values: _items.keys.toList(),
          selected: _itemId,
          labelOf: _nameOf,
          noteOf: (context, id) => moneyText(context, _amountOf(id)),
        ),
      ),
    );

    if (chosen != null && mounted) setState(() => _itemId = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ItemChangeScreen(of: (:plan, :currency, :scenario), :change) = widget;
    final amount = AmountField.parse(_amount.text, currency);
    final itemId = _itemId;
    final was = itemId == null ? null : _amountOf(itemId);
    final missing = _items.isEmpty
        ? texts.scenarioNoItems
        : itemId == null
        ? texts.scenarioWhatMissing
        : amount == null
        ? texts.everydayMissing
        : amount == was
        ? texts.planUnchanged
        : null;

    return ChangeForm(
      title: texts.scenarioItem,
      scenario: scenario,
      isNew: change == null,
      missing: missing,
      change: missing != null
          ? null
          : PlanAmountChange(_from, itemId: itemId!, amount: amount!),
      children: [
        AppCard(
          child: CardFields(
            children: [
              LabeledField.choice(
                label: texts.scenarioWhat,
                value: itemId == null
                    ? texts.choose
                    : '${_nameOf(itemId)}, ${moneyText(context, was!)}',
                onTap: _items.isEmpty ? null : _handleItem,
              ),
              AmountField(
                label: texts.scenarioBecomes,
                controller: _amount,
                currency: currency,
                hint: texts.scenarioZero,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
              ),
              ChangeFromField(
                plan: plan,
                value: _from,
                onChanged: (day) => setState(() => _from = day),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
