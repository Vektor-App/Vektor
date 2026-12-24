import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../command_form.dart';
import '../money_text.dart';
import '../sun_block.dart';

/// From which amount an expense is large: a step of the setup and a page of the
/// settings.
class ThresholdForm extends StatefulWidget {
  const ThresholdForm({
    required this.data,
    required this.currency,
    required this.threshold,
    required this.header,
    required this.label,
    this.nextStep,
    this.onDone,
    this.above,
    this.below,
    super.key,
  });

  final UserData data;
  final Currency currency;
  final Money? threshold;
  final Widget Function(bool isRunning) header;

  /// Of the button.
  final String label;

  /// In the setup, the step to go on with if it is not saved yet.
  final SetupStep? nextStep;

  /// Closes the screen by default.
  final VoidCallback? onDone;
  final Widget? above;
  final Widget? below;

  @override
  State<ThresholdForm> createState() => _ThresholdFormState();
}

class _ThresholdFormState extends State<ThresholdForm> {
  late final _amount = TextEditingController(
    text: switch (widget.threshold) {
      null => '',
      final threshold => moneyInputText(context, threshold),
    },
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final amount = AmountField.parse(_amount.text, widget.currency);
    final isMissing = amount == null || amount.minor == 0;

    return CommandForm(
      data: widget.data,
      command: isMissing
          ? null
          : (id) => UpdateSettings(
              id,
              thresholds: Thresholds(primary: amount),
              setupStep: widget.nextStep,
            ),
      missing: isMissing ? texts.thresholdMissing : null,
      header: widget.header,
      label: widget.label,
      runningLabel: texts.saving,
      fieldErrors: {'thresholds': texts.amountRefused},
      onDone: widget.onDone,
      builder: (errorOf, submit) => [
        ?widget.above,
        SunBlock(
          child: AmountField(
            label: texts.thresholdFrom,
            controller: _amount,
            currency: widget.currency,
            isLarge: true,
            error: errorOf('thresholds'),
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: submit,
          ),
        ),
        ?widget.below,
      ],
    );
  }
}
