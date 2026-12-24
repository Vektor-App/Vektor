// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Vektor';

  @override
  String get startErrorTitle => 'Vektor cannot start';

  @override
  String get startErrorText =>
      'The data on this device could not be opened. It has not been deleted. Try to open Vektor again.';

  @override
  String get startErrorNoStorage =>
      'This browser does not let Vektor keep data. In some browsers a private window does that. Open Vektor in a normal window or in another browser.';
}
