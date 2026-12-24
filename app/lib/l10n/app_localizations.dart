// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Vektor'**
  String get appTitle;

  /// No description provided for @startErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Vektor cannot start'**
  String get startErrorTitle;

  /// No description provided for @startErrorText.
  ///
  /// In en, this message translates to:
  /// **'The data on this device could not be opened. It has not been deleted. Try to open Vektor again.'**
  String get startErrorText;

  /// No description provided for @startErrorNoStorage.
  ///
  /// In en, this message translates to:
  /// **'This browser does not let Vektor keep data. In some browsers a private window does that. Open Vektor in a normal window or in another browser.'**
  String get startErrorNoStorage;

  /// No description provided for @startErrorSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out and delete the data'**
  String get startErrorSignOut;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @signInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The road from payout to payout'**
  String get signInSubtitle;

  /// No description provided for @signInAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get signInAddress;

  /// No description provided for @signInLogin.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get signInLogin;

  /// No description provided for @signInPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get signInPassword;

  /// No description provided for @signInAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInAction;

  /// No description provided for @signInRunning.
  ///
  /// In en, this message translates to:
  /// **'Signing in'**
  String get signInRunning;

  /// No description provided for @signInNoSignUp.
  ///
  /// In en, this message translates to:
  /// **'There is no sign-up here: the account is created by the administrator of the server.'**
  String get signInNoSignUp;

  /// No description provided for @signInWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong login or password'**
  String get signInWrong;

  /// No description provided for @signInSuspended.
  ///
  /// In en, this message translates to:
  /// **'Sign-in is suspended until {time}'**
  String signInSuspended(DateTime time);

  /// No description provided for @signInSuspendedText.
  ///
  /// In en, this message translates to:
  /// **'There were 5 failed attempts in a row.'**
  String get signInSuspendedText;

  /// No description provided for @signInTemporaryExpired.
  ///
  /// In en, this message translates to:
  /// **'Temporary password expired, ask the administrator'**
  String get signInTemporaryExpired;

  /// No description provided for @addressInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a server address.'**
  String get addressInvalid;

  /// No description provided for @addressNotHttps.
  ///
  /// In en, this message translates to:
  /// **'The address must start with https://'**
  String get addressNotHttps;

  /// No description provided for @addressNotOnlyServer.
  ///
  /// In en, this message translates to:
  /// **'Only the server is needed, without a path or a login.'**
  String get addressNotOnlyServer;

  /// No description provided for @passwordEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the password.'**
  String get passwordEmpty;

  /// No description provided for @serverUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Server unavailable'**
  String get serverUnavailable;

  /// No description provided for @serverUnavailableText.
  ///
  /// In en, this message translates to:
  /// **'Check the address and the connection.'**
  String get serverUnavailableText;

  /// No description provided for @serverUnavailableShort.
  ///
  /// In en, this message translates to:
  /// **'Check the connection.'**
  String get serverUnavailableShort;

  /// No description provided for @serverBusy.
  ///
  /// In en, this message translates to:
  /// **'Server busy, try again later'**
  String get serverBusy;

  /// No description provided for @serverBusyText.
  ///
  /// In en, this message translates to:
  /// **'This attempt was not counted.'**
  String get serverBusyText;

  /// No description provided for @connectionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Server connection needed'**
  String get connectionNeeded;

  /// No description provided for @requestRefused.
  ///
  /// In en, this message translates to:
  /// **'The server has refused the request'**
  String get requestRefused;

  /// No description provided for @newPasswordForcedTitle.
  ///
  /// In en, this message translates to:
  /// **'Set your own password'**
  String get newPasswordForcedTitle;

  /// No description provided for @newPasswordForcedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You signed in with a temporary one'**
  String get newPasswordForcedSubtitle;

  /// No description provided for @newPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change the password'**
  String get newPasswordTitle;

  /// No description provided for @newPasswordTemporary.
  ///
  /// In en, this message translates to:
  /// **'Temporary password'**
  String get newPasswordTemporary;

  /// No description provided for @newPasswordCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get newPasswordCurrent;

  /// No description provided for @newPasswordNew.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPasswordNew;

  /// No description provided for @newPasswordRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat it'**
  String get newPasswordRepeat;

  /// No description provided for @newPasswordForcedHint.
  ///
  /// In en, this message translates to:
  /// **'At least 10 characters, not the login and not the temporary password.'**
  String get newPasswordForcedHint;

  /// No description provided for @newPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 10 characters, not the same as the login.'**
  String get newPasswordHint;

  /// No description provided for @newPasswordFirst.
  ///
  /// In en, this message translates to:
  /// **'Change the password first'**
  String get newPasswordFirst;

  /// No description provided for @newPasswordFirstText.
  ///
  /// In en, this message translates to:
  /// **'Everything else opens after that.'**
  String get newPasswordFirstText;

  /// No description provided for @newPasswordForcedAction.
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get newPasswordForcedAction;

  /// No description provided for @newPasswordRunning.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get newPasswordRunning;

  /// No description provided for @newPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Too short: {count, plural, =1{1 character} other{{count} characters}}, at least 10 are needed.'**
  String newPasswordTooShort(int count);

  /// No description provided for @newPasswordTooLong.
  ///
  /// In en, this message translates to:
  /// **'Too long: at most 1,000 characters.'**
  String get newPasswordTooLong;

  /// No description provided for @newPasswordSameAsLogin.
  ///
  /// In en, this message translates to:
  /// **'The password cannot be the same as the login.'**
  String get newPasswordSameAsLogin;

  /// No description provided for @newPasswordSameAsTemporary.
  ///
  /// In en, this message translates to:
  /// **'This is the temporary password. Choose another one.'**
  String get newPasswordSameAsTemporary;

  /// No description provided for @newPasswordNotRepeated.
  ///
  /// In en, this message translates to:
  /// **'The passwords are not the same.'**
  String get newPasswordNotRepeated;

  /// No description provided for @newPasswordWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong password. The password was not changed.'**
  String get newPasswordWrong;

  /// No description provided for @newPasswordSuspended.
  ///
  /// In en, this message translates to:
  /// **'Not possible until {time}'**
  String newPasswordSuspended(DateTime time);

  /// No description provided for @newPasswordSuspendedText.
  ///
  /// In en, this message translates to:
  /// **'There were 5 wrong passwords in a row.'**
  String get newPasswordSuspendedText;

  /// No description provided for @feed.
  ///
  /// In en, this message translates to:
  /// **'Feed'**
  String get feed;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @plan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get plan;

  /// No description provided for @savings.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get savings;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @devices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get devices;

  /// No description provided for @devicesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 device} other{{count} devices}}'**
  String devicesCount(int count);

  /// No description provided for @devicesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where you are signed in'**
  String get devicesSubtitle;

  /// No description provided for @devicesThis.
  ///
  /// In en, this message translates to:
  /// **'this device'**
  String get devicesThis;

  /// No description provided for @devicesNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get devicesNow;

  /// No description provided for @devicesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading your data'**
  String get devicesLoading;

  /// No description provided for @devicesLastSeen.
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String devicesLastSeen(DateTime date, DateTime time);

  /// No description provided for @devicesLastSeenYear.
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String devicesLastSeenYear(DateTime date, DateTime time);

  /// No description provided for @devicesEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get devicesEnd;

  /// No description provided for @endDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'End the session?'**
  String get endDeviceTitle;

  /// No description provided for @endDeviceText.
  ///
  /// In en, this message translates to:
  /// **'This device will have to sign in again. Its unsent records will be deleted.'**
  String get endDeviceText;

  /// No description provided for @endDeviceAction.
  ///
  /// In en, this message translates to:
  /// **'End the session'**
  String get endDeviceAction;

  /// No description provided for @endDeviceRunning.
  ///
  /// In en, this message translates to:
  /// **'Ending the session'**
  String get endDeviceRunning;

  /// No description provided for @endDeviceKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get endDeviceKeep;

  /// No description provided for @endDevicePartly.
  ///
  /// In en, this message translates to:
  /// **'Not every session of this device has ended'**
  String get endDevicePartly;

  /// No description provided for @endDevicePartlyText.
  ///
  /// In en, this message translates to:
  /// **'{ended} of {count} have ended. The device may still be signed in.'**
  String endDevicePartlyText(int ended, int count);

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signOutText.
  ///
  /// In en, this message translates to:
  /// **'the data will be deleted from this device'**
  String get signOutText;

  /// No description provided for @signOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutTitle;

  /// No description provided for @signOutUnsent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unsent record will be lost} other{{count} unsent records will be lost}}'**
  String signOutUnsent(int count);

  /// No description provided for @signOutUnsentText.
  ///
  /// In en, this message translates to:
  /// **'They were made without a connection. Connect to the server to send them first.'**
  String get signOutUnsentText;

  /// No description provided for @signOutUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unsent records will be lost'**
  String get signOutUnknown;

  /// No description provided for @signOutUnknownText.
  ///
  /// In en, this message translates to:
  /// **'The data on this device could not be opened, so it is not known how many there are.'**
  String get signOutUnknownText;

  /// No description provided for @signOutAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out and lose them'**
  String get signOutAction;

  /// No description provided for @signOutStay.
  ///
  /// In en, this message translates to:
  /// **'Stay signed in'**
  String get signOutStay;

  /// No description provided for @signOutRunning.
  ///
  /// In en, this message translates to:
  /// **'Signing out'**
  String get signOutRunning;

  /// No description provided for @signOutRunningText.
  ///
  /// In en, this message translates to:
  /// **'This can take up to a minute.'**
  String get signOutRunningText;

  /// No description provided for @wipeErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'The data is still on this device'**
  String get wipeErrorTitle;

  /// No description provided for @wipeErrorText.
  ///
  /// In en, this message translates to:
  /// **'It could not be deleted. Try again. If that does not help, start Vektor again.'**
  String get wipeErrorText;

  /// No description provided for @deviceAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android phone'**
  String get deviceAndroid;

  /// No description provided for @deviceIos.
  ///
  /// In en, this message translates to:
  /// **'iPhone or iPad'**
  String get deviceIos;

  /// No description provided for @deviceMac.
  ///
  /// In en, this message translates to:
  /// **'Mac'**
  String get deviceMac;

  /// No description provided for @deviceLinux.
  ///
  /// In en, this message translates to:
  /// **'Linux computer'**
  String get deviceLinux;

  /// No description provided for @deviceWindows.
  ///
  /// In en, this message translates to:
  /// **'Windows computer'**
  String get deviceWindows;

  /// No description provided for @deviceWeb.
  ///
  /// In en, this message translates to:
  /// **'{device}, web'**
  String deviceWeb(String device);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
