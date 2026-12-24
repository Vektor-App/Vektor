import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../screen_layout.dart';
import 'main_currency_field.dart';

/// Only while there is no account.
class CurrencyScreen extends StatefulWidget {
  const CurrencyScreen({required this.data, required this.settings, super.key});

  final UserData data;
  final Settings settings;

  @override
  State<CurrencyScreen> createState() => _CurrencyScreenState();
}

class _CurrencyScreenState extends State<CurrencyScreen> {
  late final _choice = MainCurrencyChoice(widget.settings);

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
          ? (id) => UpdateSettings(
              id,
              primaryCurrency: _choice.currency,
              thresholds: _choice.thresholds,
            )
          : null,
      missing: missing,
      header: (_) => BackHeader(title: texts.mainCurrency),
      label: texts.save,
      runningLabel: texts.saving,
      fieldErrors: MainCurrencyField.errors(texts),
      builder: (errorOf, submit) => [
        AppCard(
          child: MainCurrencyField(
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
