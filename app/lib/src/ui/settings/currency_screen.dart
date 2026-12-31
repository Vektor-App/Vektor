import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../screen_layout.dart';
import 'currency_field.dart';

/// Only while there is no account in this currency, or no account at all when it
/// is the main one.
class CurrencyScreen extends StatefulWidget {
  const CurrencyScreen({
    required this.data,
    required this.settings,
    this.isSecond = false,
    super.key,
  });

  final UserData data;
  final Settings settings;

  /// Else the main one. Its module is turned on with it (UC-24).
  final bool isSecond;

  @override
  State<CurrencyScreen> createState() => _CurrencyScreenState();
}

class _CurrencyScreenState extends State<CurrencyScreen> {
  late final _choice = CurrencyChoice(
    widget.settings,
    isSecond: widget.isSecond,
    asksForAll: widget.isSecond,
  );

  @override
  void dispose() {
    _choice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final missing = _choice.missing(texts);

    return CommandForm(
      data: widget.data,
      command: missing == null
          ? (id) => widget.isSecond
                ? UpdateSettings(
                    id,
                    module: (module: Module.secondCurrency, isOn: true),
                    secondCurrency: _choice.currency,
                    thresholds: _choice.thresholds,
                  )
                : UpdateSettings(
                    id,
                    primaryCurrency: _choice.currency,
                    thresholds: _choice.thresholds,
                  )
          : null,
      missing: missing,
      header: (_) => BackHeader(
        title: widget.isSecond ? texts.secondCurrency : texts.mainCurrency,
      ),
      label: texts.save,
      runningLabel: texts.saving,
      fieldErrors: CurrencyField.errors(texts),
      builder: (errorOf, submit) => [
        AppCard(
          child: CurrencyField(
            data: widget.data,
            choice: _choice,
            onChanged: () => setState(() {}),
            errorOf: errorOf,
            onSubmitted: submit,
          ),
        ),
      ],
    );
  }
}
