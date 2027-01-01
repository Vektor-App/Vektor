import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'date_field.dart';
import 'plan_note.dart';
import 'reason_field.dart';

/// Under a form: opens [builder], which asks before the item is deleted, and
/// closes the form when it is.
class DeleteItemButton extends StatelessWidget {
  const DeleteItemButton({
    required this.isEnabled,
    required this.builder,
    super.key,
  });

  final bool isEnabled;
  final WidgetBuilder builder;

  Future<void> _handleTap(BuildContext context) async {
    final navigator = Navigator.of(context);
    final isDeleted = await navigator.push(
      MaterialPageRoute<bool>(builder: builder),
    );

    if (isDeleted == true && context.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return TextButton(
      onPressed: isEnabled ? () => _handleTap(context) : null,
      style: controlStyle(scheme, content: scheme.error),
      child: Text(AppLocalizations.of(context).planDelete),
    );
  }
}

/// Deletes an item of the plan from some day on (UC-10). Closes with true when
/// it is deleted.
class DeleteItemScreen extends StatefulWidget {
  const DeleteItemScreen({
    required this.data,
    required this.item,
    required this.text,
    required this.today,
    required this.firstDay,
    required this.from,
    super.key,
  });

  final UserData data;
  final PlanItem item;

  /// What is deleted: the name and what the plan has.
  final String text;

  /// Of the user.
  final LocalDate today;

  /// Of the current period: closed ones are not rewritten. Null without one.
  final LocalDate? firstDay;

  /// The day that is shown first.
  final LocalDate from;

  @override
  State<DeleteItemScreen> createState() => _DeleteItemScreenState();
}

class _DeleteItemScreenState extends State<DeleteItemScreen> {
  final _reason = TextEditingController();
  late var _from = widget.from;

  /// The answer to the last try was lost.
  var _isUnconfirmed = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final DeleteItemScreen(:data, :item, :text, :today, :firstDay) = widget;
    final reason = _reason.text.trim();

    return StreamBuilder(
      stream: data.planItems,
      builder: (context, items) {
        final now = items.data
            ?.where((other) => other.id == item.id)
            .firstOrNull;

        if (_isUnconfirmed && now?.deletedFrom != null) {
          return DoneScreen(
            title: texts.planDeleteTitle,
            text: texts.planDeleted,
          );
        }

        return CommandForm(
          data: data,
          command: reason.isEmpty
              ? null
              : (id) => DeletePlanItem(
                  id,
                  itemId: item.id,
                  effectiveFrom: _from,
                  reason: reason,
                ),
          missing: reason.isEmpty ? texts.planReasonMissing : null,
          header: (_) => BackHeader(
            onBack: () => Navigator.of(context).maybePop(),
            title: texts.planDeleteTitle,
            subtitle: text,
          ),
          label: texts.deleteAction,
          runningLabel: texts.deleteRunning,
          isDestructive: true,
          staysAboveKeyboard: true,
          fieldErrors: {'reason': texts.planReasonRefused},
          unconfirmedText: planUnconfirmed(texts, isNew: false),
          unconfirmedLeave: planLeave(texts, isNew: false),
          // Its answer closes the screen.
          onSubmit: () => setState(() => _isUnconfirmed = false),
          onFailed: ({required isUnconfirmed}) =>
              setState(() => _isUnconfirmed = isUnconfirmed),
          onDone: () => closeWith(context, texts.planDeleted, true),
          secondary: ({required mayBeApplied}) => TextButton(
            onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
            child: Text(texts.endDeviceKeep),
          ),
          builder: (errorOf, _) => [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenFields,
                children: [
                  DateField(
                    label: texts.planFrom,
                    value: _from,
                    today: today,
                    first: firstDay,
                    hint: texts.planDeleteHint,
                    onChanged: (day) => setState(() => _from = day),
                  ),
                  ReasonField(
                    controller: _reason,
                    error: errorOf('reason'),
                    onChanged: () => setState(() {}),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
