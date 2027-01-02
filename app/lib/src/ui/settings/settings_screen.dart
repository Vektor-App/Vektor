import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/theme_setting.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../auth/new_password_screen.dart';
import '../entry.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'currency_screen.dart';
import 'language_field.dart';
import 'language_screen.dart';
import 'currency_field.dart';
import 'modules_card.dart';
import 'theme_screen.dart';
import 'threshold_form.dart';
import 'time_zone_field.dart';
import 'time_zone_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({required this.data, super.key});

  final UserData data;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// Is said until the next action.
  var _isPasswordChanged = false;

  Future<void> _handlePassword() async {
    setState(() => _isPasswordChanged = false);
    final isChanged = await Navigator.of(
      context,
    ).push(MaterialPageRoute<bool>(builder: (_) => const NewPasswordScreen()));

    if (mounted) setState(() => _isPasswordChanged = isChanged ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final data = widget.data;
    void open(Widget screen) {
      setState(() => _isPasswordChanged = false);
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));
    }

    return StreamBuilder(
      stream: data.settings,
      builder: (context, snapshot) {
        final settings = snapshot.data;
        final timeZone = settings?.timeZone;
        final currency = settings?.primaryCurrency;
        final threshold = settings?.threshold;
        final AppLook(:mode, :palette) = AppScope.of(context).theme.value;
        final language =
            settings?.language ??
            Language.values.byName(
              Localizations.localeOf(context).languageCode,
            );

        void handleThreshold() => open(
          ThresholdForm(
            data: data,
            currency: currency!,
            threshold: threshold,
            second: settings!.second,
            header: (_) => BackHeader(title: texts.threshold),
            label: texts.save,
          ),
        );

        return ScreenLayout(
          header: BackHeader(title: texts.settings),
          children: [
            if (timeZone != null && currency != null)
              AppCard(
                hasRows: true,
                child: Column(
                  spacing: AppSpace.inline,
                  children: [
                    Entry(
                      title: texts.language,
                      value: languageName(language),
                      onTap: () =>
                          open(LanguageScreen(data: data, language: language)),
                    ),
                    Entry(
                      title: texts.theme,
                      value:
                          '${paletteName(texts, palette)} · '
                          '${themeName(texts, mode)}',
                      wrapsValue: true,
                      onTap: () => open(const ThemeScreen()),
                    ),
                    Entry(
                      title: texts.timeZone,
                      text: texts.timeZoneNote,
                      value: timeZoneName(timeZone),
                      onTap: () =>
                          open(TimeZoneScreen(data: data, timeZone: timeZone)),
                    ),
                    StreamBuilder(
                      stream: data.hasAccounts,
                      builder: (context, snapshot) => Entry(
                        title: texts.mainCurrency,
                        text: snapshot.data == true
                            ? texts.mainCurrencyFixed
                            : null,
                        value: currencyName(currency.code),
                        onTap: snapshot.data == false
                            ? () => open(
                                CurrencyScreen(data: data, settings: settings!),
                              )
                            : null,
                      ),
                    ),
                    Entry(
                      title: texts.threshold,
                      value: threshold == null
                          ? texts.choose
                          : moneyText(context, threshold),
                      onTap: handleThreshold,
                    ),
                    if (settings!.second case (
                      :final currency,
                      threshold: final second,
                    )) ...[
                      StreamBuilder(
                        stream: data.secondCurrencyUse,
                        builder: (context, snapshot) => Entry(
                          title: texts.secondCurrency,
                          text: switch (snapshot.data) {
                            (hasAccount: true, pair: _) =>
                              texts.secondCurrencyFixed,
                            (hasAccount: _, :final pair?) =>
                              texts.secondCurrencyLedger(pair.partner!),
                            _ => null,
                          },
                          value: currencyName(currency.code),
                          onTap:
                              snapshot.data == (hasAccount: false, pair: null)
                              ? () => open(
                                  CurrencyScreen(
                                    data: data,
                                    settings: settings,
                                    isSecond: true,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      Entry(
                        title: currencyLabel(texts.secondThreshold, currency),
                        value: second == null
                            ? texts.choose
                            : moneyText(context, second),
                        onTap: handleThreshold,
                      ),
                    ],
                  ],
                ),
              ),
            if (settings != null) ModulesCard(data: data, settings: settings),
            // Where the user has just tapped.
            if (_isPasswordChanged)
              Semantics(
                liveRegion: true,
                child: WarningBlock(
                  tone: Tone.ok,
                  title: texts.newPasswordDone,
                ),
              ),
            AppCard(
              hasRows: true,
              child: Entry(
                title: texts.newPasswordTitle,
                onTap: _handlePassword,
              ),
            ),
          ],
        );
      },
    );
  }
}
