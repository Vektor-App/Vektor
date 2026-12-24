// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Vektor';

  @override
  String get startErrorTitle => 'Vektor не запускается';

  @override
  String get startErrorText =>
      'Не удалось открыть данные на этом устройстве. Они не удалены. Попробуйте открыть Vektor ещё раз.';

  @override
  String get startErrorNoStorage =>
      'Этот браузер не даёт Vektor хранить данные. В некоторых браузерах так работает приватное окно. Откройте Vektor в обычном окне или в другом браузере.';
}
