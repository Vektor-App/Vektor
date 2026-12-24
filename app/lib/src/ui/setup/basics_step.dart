import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../command_form.dart';
import '../in_language.dart';
import '../more/sign_out_screen.dart';
import '../settings/language_field.dart';
import '../settings/main_currency_field.dart';
import '../settings/time_zone_field.dart';
import '../theme.dart';

/// The language, the main currency and the time zone.
class BasicsStep extends StatefulWidget {
  const BasicsStep({
    required this.data,
    required this.settings,
    required this.header,
    required this.nextStep,
    required this.onDone,
    super.key,
  });

  final UserData data;
  final Settings settings;

  /// The header with a title.
  final Widget Function(bool isRunning) Function(String title) header;

  /// The step to go on with if it is not saved yet.
  final SetupStep? nextStep;
  final VoidCallback onDone;

  @override
  State<BasicsStep> createState() => _BasicsStepState();
}

class _BasicsStepState extends State<BasicsStep> {
  /// The app is in the language of the device until one is saved.
  late var _language =
      widget.settings.language ??
      Language.values.byName(Localizations.localeOf(context).languageCode);
  late final _currency = MainCurrencyChoice(widget.settings);
  late var _timeZone =
      widget.settings.timeZone ?? AppScope.of(context).deviceTimeZone;

  @override
  void dispose() {
    _currency.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      InLanguage(language: _language, builder: _buildForm);

  Widget _buildForm(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (language, timeZone) = (_language, _timeZone);
    final missing =
        _currency.missing(texts) ??
        (timeZone == null ? texts.timeZoneMissing : null);

    return CommandForm(
      data: widget.data,
      command: missing != null
          ? null
          : (id) => UpdateSettings(
              id,
              language: language,
              primaryCurrency: _currency.currency,
              timeZone: timeZone,
              thresholds: _currency.thresholds,
              setupStep: widget.nextStep,
            ),
      missing: missing,
      header: widget.header(texts.setupBasics),
      label: texts.continueAction,
      runningLabel: texts.saving,
      onDone: widget.onDone,
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: () => signOut(context),
        child: Text(texts.signOut),
      ),
      fieldErrors: {
        ...MainCurrencyField.errors(texts),
        'timeZone': texts.timeZoneRefused,
      },
      builder: (errorOf, submit) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              LanguageField(
                value: language,
                onChanged: (language) => setState(() => _language = language),
              ),
              MainCurrencyField(
                data: widget.data,
                choice: _currency,
                onChanged: () => setState(() {}),
                errorOf: errorOf,
                onSubmitted: submit,
              ),
              TimeZoneField(
                value: timeZone,
                error: errorOf('timeZone'),
                onChanged: (timeZone) => setState(() => _timeZone = timeZone),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
