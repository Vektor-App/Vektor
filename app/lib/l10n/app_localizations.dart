// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_uk.dart';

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
    Locale('uk'),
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

  /// No description provided for @tryAgainOther.
  ///
  /// In en, this message translates to:
  /// **'It sends “{action}” again.'**
  String tryAgainOther(String action);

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

  /// No description provided for @addressMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter the server address.'**
  String get addressMissing;

  /// No description provided for @loginMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter the login.'**
  String get loginMissing;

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

  /// No description provided for @newPasswordDone.
  ///
  /// In en, this message translates to:
  /// **'The password is changed'**
  String get newPasswordDone;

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
  /// **'They are not on the server yet. Open the feed: it shows what happens with them.'**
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

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get saving;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get searchNothing;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {count}'**
  String stepOf(int step, int count);

  /// No description provided for @setupBasics.
  ///
  /// In en, this message translates to:
  /// **'Start with the basics'**
  String get setupBasics;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeNote.
  ///
  /// In en, this message translates to:
  /// **'only on this device'**
  String get themeNote;

  /// No description provided for @themeMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get themeMode;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Same as the system'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @palette.
  ///
  /// In en, this message translates to:
  /// **'Palette'**
  String get palette;

  /// No description provided for @paletteWarmRoad.
  ///
  /// In en, this message translates to:
  /// **'Warm road'**
  String get paletteWarmRoad;

  /// No description provided for @paletteSea.
  ///
  /// In en, this message translates to:
  /// **'Sea'**
  String get paletteSea;

  /// No description provided for @paletteForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get paletteForest;

  /// No description provided for @paletteGraphite.
  ///
  /// In en, this message translates to:
  /// **'Graphite'**
  String get paletteGraphite;

  /// No description provided for @iconFollowsTheme.
  ///
  /// In en, this message translates to:
  /// **'Icon follows the theme'**
  String get iconFollowsTheme;

  /// No description provided for @iconFollowsThemeAndroid.
  ///
  /// In en, this message translates to:
  /// **'The icon changes when you leave the app or lock the screen. The app closes then: what you have not saved is lost. Its shortcut on the home screen may disappear or move.'**
  String get iconFollowsThemeAndroid;

  /// No description provided for @iconFollowsThemeWeb.
  ///
  /// In en, this message translates to:
  /// **'The icon of the tab changes.'**
  String get iconFollowsThemeWeb;

  /// No description provided for @mainCurrency.
  ///
  /// In en, this message translates to:
  /// **'Main currency'**
  String get mainCurrency;

  /// No description provided for @mainCurrencyHint.
  ///
  /// In en, this message translates to:
  /// **'The plan and the forecast are counted in it. It can be changed only while there is nothing in the app yet.'**
  String get mainCurrencyHint;

  /// No description provided for @mainCurrencyFixed.
  ///
  /// In en, this message translates to:
  /// **'there is already an account'**
  String get mainCurrencyFixed;

  /// No description provided for @mainCurrencyRefused.
  ///
  /// In en, this message translates to:
  /// **'The main currency can be changed only while there is nothing in the app yet, so it stays as it was.'**
  String get mainCurrencyRefused;

  /// No description provided for @mainCurrencyLocked.
  ///
  /// In en, this message translates to:
  /// **'It cannot be changed: there is already an account.'**
  String get mainCurrencyLocked;

  /// No description provided for @mainCurrencyMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the main currency.'**
  String get mainCurrencyMissing;

  /// No description provided for @timeZone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get timeZone;

  /// No description provided for @timeZoneOfDevice.
  ///
  /// In en, this message translates to:
  /// **'Same as on this device'**
  String get timeZoneOfDevice;

  /// No description provided for @timeZoneNote.
  ///
  /// In en, this message translates to:
  /// **'dates of closed periods do not change'**
  String get timeZoneNote;

  /// No description provided for @timeZoneRefused.
  ///
  /// In en, this message translates to:
  /// **'The server does not know this time zone. Choose another one.'**
  String get timeZoneRefused;

  /// No description provided for @timeZoneMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the time zone.'**
  String get timeZoneMissing;

  /// No description provided for @timeZoneSearchHint.
  ///
  /// In en, this message translates to:
  /// **'In English, for example Europe/Warsaw.'**
  String get timeZoneSearchHint;

  /// No description provided for @setupResumed.
  ///
  /// In en, this message translates to:
  /// **'You stopped here last time'**
  String get setupResumed;

  /// No description provided for @setupResumedText.
  ///
  /// In en, this message translates to:
  /// **'What you entered is saved.'**
  String get setupResumedText;

  /// No description provided for @setupAccounts.
  ///
  /// In en, this message translates to:
  /// **'Your accounts'**
  String get setupAccounts;

  /// No description provided for @setupAccountsText.
  ///
  /// In en, this message translates to:
  /// **'With what is on them right now.'**
  String get setupAccountsText;

  /// No description provided for @setupThreshold.
  ///
  /// In en, this message translates to:
  /// **'What is a large expense for you?'**
  String get setupThreshold;

  /// No description provided for @setupThresholdNote.
  ///
  /// In en, this message translates to:
  /// **'Only large ones will ask for your attention'**
  String get setupThresholdNote;

  /// No description provided for @setupThresholdNoteText.
  ///
  /// In en, this message translates to:
  /// **'Everything smaller is counted as everyday spending.'**
  String get setupThresholdNoteText;

  /// No description provided for @setupIncome.
  ///
  /// In en, this message translates to:
  /// **'When and how much?'**
  String get setupIncome;

  /// No description provided for @setupIncomeLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get setupIncomeLater;

  /// No description provided for @threshold.
  ///
  /// In en, this message translates to:
  /// **'Large expense from'**
  String get threshold;

  /// No description provided for @thresholdFrom.
  ///
  /// In en, this message translates to:
  /// **'From this amount'**
  String get thresholdFrom;

  /// No description provided for @thresholdMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount above zero.'**
  String get thresholdMissing;

  /// No description provided for @amountRefused.
  ///
  /// In en, this message translates to:
  /// **'The server has not accepted this amount.'**
  String get amountRefused;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @accountsNone.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get accountsNone;

  /// No description provided for @accountsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 account} other{{count} accounts}}'**
  String accountsCount(int count);

  /// No description provided for @addAccount.
  ///
  /// In en, this message translates to:
  /// **'Add an account'**
  String get addAccount;

  /// No description provided for @addAccountLater.
  ///
  /// In en, this message translates to:
  /// **'Add later'**
  String get addAccountLater;

  /// No description provided for @accountNew.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get accountNew;

  /// No description provided for @accountBalance.
  ///
  /// In en, this message translates to:
  /// **'On it right now'**
  String get accountBalance;

  /// No description provided for @accountBalanceMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter what is on it, 0 is fine.'**
  String get accountBalanceMissing;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get accountName;

  /// No description provided for @accountNameRefused.
  ///
  /// In en, this message translates to:
  /// **'A name has at most 200 characters.'**
  String get accountNameRefused;

  /// No description provided for @accountNameMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get accountNameMissing;

  /// No description provided for @accountType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get accountType;

  /// No description provided for @accountEveryday.
  ///
  /// In en, this message translates to:
  /// **'Everyday'**
  String get accountEveryday;

  /// No description provided for @accountSavings.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get accountSavings;

  /// No description provided for @accountsEveryday.
  ///
  /// In en, this message translates to:
  /// **'Everyday'**
  String get accountsEveryday;

  /// No description provided for @accountsSavings.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get accountsSavings;

  /// No description provided for @accountEverydayNote.
  ///
  /// In en, this message translates to:
  /// **'everyday'**
  String get accountEverydayNote;

  /// No description provided for @accountSavingsNote.
  ///
  /// In en, this message translates to:
  /// **'savings'**
  String get accountSavingsNote;

  /// No description provided for @accountAdd.
  ///
  /// In en, this message translates to:
  /// **'Add the account'**
  String get accountAdd;

  /// No description provided for @accountAdding.
  ///
  /// In en, this message translates to:
  /// **'Adding'**
  String get accountAdding;

  /// No description provided for @accountUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'The account may have been added already. Try again to find out: it will not be added twice.'**
  String get accountUnconfirmed;

  /// No description provided for @accountLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave the form?'**
  String get accountLeaveTitle;

  /// No description provided for @accountLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The account may have been added already'**
  String get accountLeaveWarning;

  /// No description provided for @accountLeaveWarningText.
  ///
  /// In en, this message translates to:
  /// **'Check the list when there is a connection.'**
  String get accountLeaveWarningText;

  /// No description provided for @accountLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get accountLeave;

  /// No description provided for @accountLeaveStay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get accountLeaveStay;

  /// No description provided for @deleteAccountNamed.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String deleteAccountNamed(String name);

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the account?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountText.
  ///
  /// In en, this message translates to:
  /// **'Only an account without transactions can be deleted. Nothing is left after it.'**
  String get deleteAccountText;

  /// No description provided for @deleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteAction;

  /// No description provided for @deleteRunning.
  ///
  /// In en, this message translates to:
  /// **'Deleting'**
  String get deleteRunning;

  /// No description provided for @accountHasTransactions.
  ///
  /// In en, this message translates to:
  /// **'This account has transactions'**
  String get accountHasTransactions;

  /// No description provided for @accountHasTransactionsText.
  ///
  /// In en, this message translates to:
  /// **'It cannot be deleted: its history would be lost. In the archive it is out of all calculations, and the history stays.'**
  String get accountHasTransactionsText;

  /// No description provided for @feedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your feed'**
  String get feedEmpty;

  /// No description provided for @feedNoAccounts.
  ///
  /// In en, this message translates to:
  /// **'Add an account and the current balance'**
  String get feedNoAccounts;

  /// No description provided for @feedNoAccountsText.
  ///
  /// In en, this message translates to:
  /// **'The feed starts from what you have now.'**
  String get feedNoAccountsText;

  /// No description provided for @todayAt.
  ///
  /// In en, this message translates to:
  /// **'today {time}'**
  String todayAt(DateTime time);

  /// No description provided for @balanceNotification.
  ///
  /// In en, this message translates to:
  /// **'notification'**
  String get balanceNotification;

  /// No description provided for @balanceStatement.
  ///
  /// In en, this message translates to:
  /// **'statement'**
  String get balanceStatement;

  /// No description provided for @balanceManual.
  ///
  /// In en, this message translates to:
  /// **'by hand'**
  String get balanceManual;

  /// No description provided for @balanceHold.
  ///
  /// In en, this message translates to:
  /// **'hold {amount}'**
  String balanceHold(String amount);

  /// No description provided for @balancePosted.
  ///
  /// In en, this message translates to:
  /// **'posted {amount}'**
  String balancePosted(String amount);

  /// No description provided for @balanceOld.
  ///
  /// In en, this message translates to:
  /// **'updated {count, plural, =1{1 day} other{{count} days}} ago'**
  String balanceOld(int count);

  /// No description provided for @feedOffline.
  ///
  /// In en, this message translates to:
  /// **'offline'**
  String get feedOffline;

  /// No description provided for @feedDataAsOf.
  ///
  /// In en, this message translates to:
  /// **'Data as of {moment}'**
  String feedDataAsOf(String moment);

  /// No description provided for @feedCanSpend.
  ///
  /// In en, this message translates to:
  /// **'You can spend'**
  String get feedCanSpend;

  /// No description provided for @feedPeriod.
  ///
  /// In en, this message translates to:
  /// **'{from} – {to}'**
  String feedPeriod(String from, String to);

  /// No description provided for @feedInitialPeriod.
  ///
  /// In en, this message translates to:
  /// **'From {from} to the first payout'**
  String feedInitialPeriod(String from);

  /// No description provided for @feedBalanceAsOf.
  ///
  /// In en, this message translates to:
  /// **'By the balance as of {date}'**
  String feedBalanceAsOf(String date);

  /// No description provided for @feedPerDay.
  ///
  /// In en, this message translates to:
  /// **'per day,\n{count, plural, =1{1 day left} other{{count} days left}}'**
  String feedPerDay(int count);

  /// No description provided for @feedUntilPayout.
  ///
  /// In en, this message translates to:
  /// **'until payout'**
  String get feedUntilPayout;

  /// No description provided for @feedAmountUntilPayout.
  ///
  /// In en, this message translates to:
  /// **'{amount} until payout'**
  String feedAmountUntilPayout(String amount);

  /// No description provided for @feedUntilPayoutPerDay.
  ///
  /// In en, this message translates to:
  /// **'until payout, {amount} per day'**
  String feedUntilPayoutPerDay(String amount);

  /// No description provided for @feedInAccounts.
  ///
  /// In en, this message translates to:
  /// **'In everyday accounts'**
  String get feedInAccounts;

  /// No description provided for @feedAfterPayments.
  ///
  /// In en, this message translates to:
  /// **'In everyday accounts, less the payments of the month ahead'**
  String get feedAfterPayments;

  /// No description provided for @feedMadeOf.
  ///
  /// In en, this message translates to:
  /// **'What it is made of'**
  String get feedMadeOf;

  /// No description provided for @feedDelayed.
  ///
  /// In en, this message translates to:
  /// **'Payout delayed'**
  String get feedDelayed;

  /// No description provided for @feedDelayedText.
  ///
  /// In en, this message translates to:
  /// **'Expected on {date}, today is {today}'**
  String feedDelayedText(String date, String today);

  /// No description provided for @feedPayoutToday.
  ///
  /// In en, this message translates to:
  /// **'The payout is expected today'**
  String get feedPayoutToday;

  /// No description provided for @feedInitialNote.
  ///
  /// In en, this message translates to:
  /// **'The first payout starts the plan'**
  String get feedInitialNote;

  /// No description provided for @feedInitialNoteText.
  ///
  /// In en, this message translates to:
  /// **'Until then there is nothing to set aside.'**
  String get feedInitialNoteText;

  /// No description provided for @feedReview.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing to review} other{{count} things to review}}'**
  String feedReview(int count);

  /// No description provided for @feedNoIncome.
  ///
  /// In en, this message translates to:
  /// **'Set up payouts to see the forecast'**
  String get feedNoIncome;

  /// No description provided for @feedNoIncomeText.
  ///
  /// In en, this message translates to:
  /// **'A payout day and the income you expect: usual and cautious.'**
  String get feedNoIncomeText;

  /// No description provided for @feedNotCounted.
  ///
  /// In en, this message translates to:
  /// **'The numbers cannot be calculated'**
  String get feedNotCounted;

  /// No description provided for @feedNotCountedText.
  ///
  /// In en, this message translates to:
  /// **'The total is too large: one of the accounts probably has extra digits. Enter the right balance of that account.'**
  String get feedNotCountedText;

  /// No description provided for @feedOpenAccounts.
  ///
  /// In en, this message translates to:
  /// **'Open the accounts'**
  String get feedOpenAccounts;

  /// No description provided for @feedUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Update the app'**
  String get feedUnreadable;

  /// No description provided for @feedUnreadableText.
  ///
  /// In en, this message translates to:
  /// **'The feed comes from a newer version, this one cannot read it.'**
  String get feedUnreadableText;

  /// No description provided for @feedAdd.
  ///
  /// In en, this message translates to:
  /// **'Add an expense or income'**
  String get feedAdd;

  /// No description provided for @feedProvisional.
  ///
  /// In en, this message translates to:
  /// **'Provisional: not everything is sent yet'**
  String get feedProvisional;

  /// No description provided for @feedUnsent.
  ///
  /// In en, this message translates to:
  /// **'What you entered is saved on this device, sent later'**
  String get feedUnsent;

  /// No description provided for @feedUnsentText.
  ///
  /// In en, this message translates to:
  /// **'Then the numbers are calculated again.'**
  String get feedUnsentText;

  /// No description provided for @feedSent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record sent} other{{count} records sent}}'**
  String feedSent(int count);

  /// No description provided for @feedRefused.
  ///
  /// In en, this message translates to:
  /// **'Not sent: {reason}'**
  String feedRefused(String reason);

  /// No description provided for @feedRefusedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Not sent: 1 record} other{Not sent: {count} records}}'**
  String feedRefusedCount(int count);

  /// No description provided for @feedRefusedShow.
  ///
  /// In en, this message translates to:
  /// **'Show the records'**
  String get feedRefusedShow;

  /// No description provided for @feedRefusedHide.
  ///
  /// In en, this message translates to:
  /// **'Hide the records'**
  String get feedRefusedHide;

  /// No description provided for @feedRefusedAccount.
  ///
  /// In en, this message translates to:
  /// **'the account was deleted or archived'**
  String get feedRefusedAccount;

  /// No description provided for @feedRefusedAccountText.
  ///
  /// In en, this message translates to:
  /// **'Enter the record again with another account.'**
  String get feedRefusedAccountText;

  /// No description provided for @feedRefusedFuture.
  ///
  /// In en, this message translates to:
  /// **'its time has not come yet'**
  String get feedRefusedFuture;

  /// No description provided for @feedRefusedFutureText.
  ///
  /// In en, this message translates to:
  /// **'Check the clock of this device and enter the record again.'**
  String get feedRefusedFutureText;

  /// No description provided for @feedReviewedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Already reviewed on another device'**
  String get feedReviewedElsewhere;

  /// No description provided for @feedReviewedElsewhereText.
  ///
  /// In en, this message translates to:
  /// **'You do not need to enter it again.'**
  String get feedReviewedElsewhereText;

  /// No description provided for @feedRefusedOther.
  ///
  /// In en, this message translates to:
  /// **'the server has not accepted it'**
  String get feedRefusedOther;

  /// No description provided for @feedRefusedOtherText.
  ///
  /// In en, this message translates to:
  /// **'Enter the record again.'**
  String get feedRefusedOtherText;

  /// No description provided for @feedRefusedBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance {amount}'**
  String feedRefusedBalance(String amount);

  /// No description provided for @feedDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get feedDiscard;

  /// No description provided for @feedDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard the record?'**
  String get feedDiscardTitle;

  /// No description provided for @feedDiscardWarning.
  ///
  /// In en, this message translates to:
  /// **'It is only on this device'**
  String get feedDiscardWarning;

  /// No description provided for @feedDiscardWarningText.
  ///
  /// In en, this message translates to:
  /// **'After this it cannot be brought back. If you need it, enter it again first.'**
  String get feedDiscardWarningText;

  /// No description provided for @feedDiscardKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get feedDiscardKeep;

  /// No description provided for @feedDiscardOf.
  ///
  /// In en, this message translates to:
  /// **'Discard the record {record}'**
  String feedDiscardOf(String record);

  /// No description provided for @feedEnterBalance.
  ///
  /// In en, this message translates to:
  /// **'Enter balance'**
  String get feedEnterBalance;

  /// No description provided for @feedEnterBalanceOf.
  ///
  /// In en, this message translates to:
  /// **'Enter the balance of {name}'**
  String feedEnterBalanceOf(String name);

  /// No description provided for @entryTitle.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get entryTitle;

  /// No description provided for @entryTransaction.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get entryTransaction;

  /// No description provided for @entryExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get entryExpense;

  /// No description provided for @entryIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get entryIncome;

  /// No description provided for @entryAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get entryAmount;

  /// No description provided for @entryAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get entryAccount;

  /// No description provided for @entryWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get entryWhen;

  /// No description provided for @entryToday.
  ///
  /// In en, this message translates to:
  /// **'Today, {time}'**
  String entryToday(DateTime time);

  /// No description provided for @entryFuture.
  ///
  /// In en, this message translates to:
  /// **'This time has not come yet. For the future there is the plan.'**
  String get entryFuture;

  /// No description provided for @entryFutureMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the present time or an earlier one.'**
  String get entryFutureMissing;

  /// No description provided for @entryEarlierMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose an earlier day.'**
  String get entryEarlierMissing;

  /// No description provided for @entryKind.
  ///
  /// In en, this message translates to:
  /// **'What it is'**
  String get entryKind;

  /// No description provided for @entryEveryday.
  ///
  /// In en, this message translates to:
  /// **'Everyday'**
  String get entryEveryday;

  /// No description provided for @entryReview.
  ///
  /// In en, this message translates to:
  /// **'Review later'**
  String get entryReview;

  /// No description provided for @entryClosed.
  ///
  /// In en, this message translates to:
  /// **'Period closed'**
  String get entryClosed;

  /// No description provided for @entryClosedText.
  ///
  /// In en, this message translates to:
  /// **'Only its fact will change, the plan does not change.'**
  String get entryClosedText;

  /// No description provided for @entryClosedReserve.
  ///
  /// In en, this message translates to:
  /// **'The plan of the closed period does not change. The contingency reserve is corrected now.'**
  String get entryClosedReserve;

  /// No description provided for @entrySaveClosed.
  ///
  /// In en, this message translates to:
  /// **'Save to the closed period'**
  String get entrySaveClosed;

  /// No description provided for @entryOffline.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device, sent later'**
  String get entryOffline;

  /// No description provided for @entryBalanceInstead.
  ///
  /// In en, this message translates to:
  /// **'Enter a balance instead'**
  String get entryBalanceInstead;

  /// No description provided for @balanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter a balance'**
  String get balanceTitle;

  /// No description provided for @balanceNow.
  ///
  /// In en, this message translates to:
  /// **'In the account now'**
  String get balanceNow;

  /// No description provided for @balanceCounted.
  ///
  /// In en, this message translates to:
  /// **'The app counts {amount}'**
  String balanceCounted(String amount);

  /// No description provided for @balanceKind.
  ///
  /// In en, this message translates to:
  /// **'Which balance'**
  String get balanceKind;

  /// No description provided for @balanceKindAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get balanceKindAvailable;

  /// No description provided for @balanceKindPosted.
  ///
  /// In en, this message translates to:
  /// **'Posted'**
  String get balanceKindPosted;

  /// No description provided for @balanceSmallOut.
  ///
  /// In en, this message translates to:
  /// **'{amount} goes to everyday spending'**
  String balanceSmallOut(String amount);

  /// No description provided for @balanceSmallIn.
  ///
  /// In en, this message translates to:
  /// **'{amount} makes everyday spending smaller'**
  String balanceSmallIn(String amount);

  /// No description provided for @balanceSmallText.
  ///
  /// In en, this message translates to:
  /// **'Nothing to review.'**
  String get balanceSmallText;

  /// No description provided for @balanceSaveReview.
  ///
  /// In en, this message translates to:
  /// **'Save and review'**
  String get balanceSaveReview;

  /// No description provided for @balanceSaveLater.
  ///
  /// In en, this message translates to:
  /// **'Save, review later'**
  String get balanceSaveLater;

  /// No description provided for @balanceLargeOut.
  ///
  /// In en, this message translates to:
  /// **'{amount} is not accounted for'**
  String balanceLargeOut(String amount);

  /// No description provided for @balanceLargeOutText.
  ///
  /// In en, this message translates to:
  /// **'It is at or above your threshold of {threshold}. After saving it waits in the review queue.'**
  String balanceLargeOutText(String threshold);

  /// No description provided for @balanceLargeIn.
  ///
  /// In en, this message translates to:
  /// **'{amount} came from somewhere'**
  String balanceLargeIn(String amount);

  /// No description provided for @balanceLargeInText.
  ///
  /// In en, this message translates to:
  /// **'It is at or above your threshold of {threshold}. After saving it waits in the review queue as an inflow.'**
  String balanceLargeInText(String threshold);

  /// No description provided for @breakdownUntilPayout.
  ///
  /// In en, this message translates to:
  /// **'Until payout'**
  String get breakdownUntilPayout;

  /// No description provided for @breakdownPerDay.
  ///
  /// In en, this message translates to:
  /// **'{amount} per day, {count, plural, =1{1 day left} other{{count} days left}}'**
  String breakdownPerDay(String amount, int count);

  /// No description provided for @breakdownPerDayInitial.
  ///
  /// In en, this message translates to:
  /// **'{amount} per day, first payout in {count, plural, =1{1 day} other{{count} days}}'**
  String breakdownPerDayInitial(String amount, int count);

  /// No description provided for @breakdownDelayed.
  ///
  /// In en, this message translates to:
  /// **'Payout delayed, expected on {date}'**
  String breakdownDelayed(String date);

  /// No description provided for @breakdownAccounts.
  ///
  /// In en, this message translates to:
  /// **'Everyday accounts'**
  String get breakdownAccounts;

  /// No description provided for @breakdownReserve.
  ///
  /// In en, this message translates to:
  /// **'Contingency reserve'**
  String get breakdownReserve;

  /// No description provided for @breakdownContributions.
  ///
  /// In en, this message translates to:
  /// **'Contributions not set aside'**
  String get breakdownContributions;

  /// No description provided for @breakdownPayments.
  ///
  /// In en, this message translates to:
  /// **'Unpaid payments'**
  String get breakdownPayments;

  /// No description provided for @breakdownPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment on {date}'**
  String breakdownPayment(String date);

  /// No description provided for @breakdownNotCounted.
  ///
  /// In en, this message translates to:
  /// **'Not counted here'**
  String get breakdownNotCounted;

  /// No description provided for @breakdownNotCountedText.
  ///
  /// In en, this message translates to:
  /// **'The next payout and money that others owe you.'**
  String get breakdownNotCountedText;

  /// No description provided for @breakdownNotCountedPayout.
  ///
  /// In en, this message translates to:
  /// **'The next payout.'**
  String get breakdownNotCountedPayout;

  /// No description provided for @breakdownNotCountedNoIncome.
  ///
  /// In en, this message translates to:
  /// **'Money that others owe you.'**
  String get breakdownNotCountedNoIncome;

  /// No description provided for @breakdownNextPeriod.
  ///
  /// In en, this message translates to:
  /// **'Payments from {date} on belong to the next period'**
  String breakdownNextPeriod(String date);

  /// No description provided for @breakdownNextPeriodText.
  ///
  /// In en, this message translates to:
  /// **'They are not subtracted here.'**
  String get breakdownNextPeriodText;

  /// No description provided for @reviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to review'**
  String get reviewEmpty;

  /// No description provided for @reviewEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Large and unclear transactions will appear here.'**
  String get reviewEmptyText;

  /// No description provided for @reviewNote.
  ///
  /// In en, this message translates to:
  /// **'They are in your balances already. Say what they were.'**
  String get reviewNote;

  /// No description provided for @reviewOfflineText.
  ///
  /// In en, this message translates to:
  /// **'You can look. You can choose and undo when the connection is back.'**
  String get reviewOfflineText;

  /// No description provided for @reviewUnsentText.
  ///
  /// In en, this message translates to:
  /// **'If something in it has to be reviewed, it appears here when it is sent.'**
  String get reviewUnsentText;

  /// No description provided for @reviewEveryday.
  ///
  /// In en, this message translates to:
  /// **'Mark as everyday'**
  String get reviewEveryday;

  /// No description provided for @reviewKeepLarge.
  ///
  /// In en, this message translates to:
  /// **'Other large'**
  String get reviewKeepLarge;

  /// No description provided for @reviewKeepIncome.
  ///
  /// In en, this message translates to:
  /// **'Other income'**
  String get reviewKeepIncome;

  /// No description provided for @reviewBalanceLower.
  ///
  /// In en, this message translates to:
  /// **'The balance is lower than the app counted.'**
  String get reviewBalanceLower;

  /// No description provided for @reviewBalanceHigher.
  ///
  /// In en, this message translates to:
  /// **'The balance is higher than the app counted.'**
  String get reviewBalanceHigher;

  /// No description provided for @reviewThreshold.
  ///
  /// In en, this message translates to:
  /// **'At or above your threshold of {threshold}.'**
  String reviewThreshold(String threshold);

  /// No description provided for @reviewBelowThreshold.
  ///
  /// In en, this message translates to:
  /// **'It is below your threshold of {threshold}, but it still waits for you.'**
  String reviewBelowThreshold(String threshold);

  /// No description provided for @reviewWaits.
  ///
  /// In en, this message translates to:
  /// **'Waits for review'**
  String get reviewWaits;

  /// No description provided for @reviewWaitsText.
  ///
  /// In en, this message translates to:
  /// **'Say what it was in \"Review\".'**
  String get reviewWaitsText;

  /// No description provided for @backToReview.
  ///
  /// In en, this message translates to:
  /// **'Back to review'**
  String get backToReview;

  /// No description provided for @reviewExpenseNow.
  ///
  /// In en, this message translates to:
  /// **'It is in your everyday spending now, until you say that it was something else.'**
  String get reviewExpenseNow;

  /// No description provided for @reviewIncomeNow.
  ///
  /// In en, this message translates to:
  /// **'It lowers your everyday spending now, like a refund. \"Other income\" stops that.'**
  String get reviewIncomeNow;

  /// No description provided for @reviewSavingsAccount.
  ///
  /// In en, this message translates to:
  /// **'It is a savings account: your everyday spending does not change.'**
  String get reviewSavingsAccount;

  /// No description provided for @reviewForgotExpense.
  ///
  /// In en, this message translates to:
  /// **'Forgot an expense since the balance before this one? Add it to this account with the time you paid, not \"now\": the difference gets smaller.'**
  String get reviewForgotExpense;

  /// No description provided for @reviewForgotIncome.
  ///
  /// In en, this message translates to:
  /// **'Forgot an income since the balance before this one? Add it to this account with the time it came, not \"now\": the difference gets smaller.'**
  String get reviewForgotIncome;

  /// No description provided for @reviewAgain.
  ///
  /// In en, this message translates to:
  /// **'It waits for review again.'**
  String get reviewAgain;

  /// No description provided for @reviewDoneEveryday.
  ///
  /// In en, this message translates to:
  /// **'{amount}: marked as everyday'**
  String reviewDoneEveryday(String amount);

  /// No description provided for @reviewDoneLarge.
  ///
  /// In en, this message translates to:
  /// **'{amount}: other large'**
  String reviewDoneLarge(String amount);

  /// No description provided for @reviewDoneIncome.
  ///
  /// In en, this message translates to:
  /// **'{amount}: other income'**
  String reviewDoneIncome(String amount);

  /// No description provided for @reviewDoneBefore.
  ///
  /// In en, this message translates to:
  /// **'{amount}: already reviewed'**
  String reviewDoneBefore(String amount);

  /// No description provided for @duplicateTitle.
  ///
  /// In en, this message translates to:
  /// **'Looks like the same transaction'**
  String get duplicateTitle;

  /// No description provided for @duplicateHold.
  ///
  /// In en, this message translates to:
  /// **'Looks like a hold and its posting'**
  String get duplicateHold;

  /// No description provided for @duplicateWhyHold.
  ///
  /// In en, this message translates to:
  /// **'First the bank held the money, then it posted it.'**
  String get duplicateWhyHold;

  /// No description provided for @duplicateWhyUnknown.
  ///
  /// In en, this message translates to:
  /// **'The first one is a difference in the balance that you have already sorted. The second one can be what was missing.'**
  String get duplicateWhyUnknown;

  /// No description provided for @duplicateWhyPhones.
  ///
  /// In en, this message translates to:
  /// **'Two of your phones have caught it.'**
  String get duplicateWhyPhones;

  /// No description provided for @duplicateWhyStatements.
  ///
  /// In en, this message translates to:
  /// **'The bank has written it differently in another statement.'**
  String get duplicateWhyStatements;

  /// No description provided for @duplicateWhySources.
  ///
  /// In en, this message translates to:
  /// **'The account, the amount and the day are the same or close.'**
  String get duplicateWhySources;

  /// No description provided for @duplicateCounted.
  ///
  /// In en, this message translates to:
  /// **'counted'**
  String get duplicateCounted;

  /// No description provided for @duplicateNotCounted.
  ///
  /// In en, this message translates to:
  /// **'not counted yet'**
  String get duplicateNotCounted;

  /// No description provided for @duplicateMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get duplicateMerge;

  /// No description provided for @duplicateDifferent.
  ///
  /// In en, this message translates to:
  /// **'These are different'**
  String get duplicateDifferent;

  /// No description provided for @duplicateMergeSame.
  ///
  /// In en, this message translates to:
  /// **'“Merge”: it is one transaction and counts once, as now.'**
  String get duplicateMergeSame;

  /// No description provided for @duplicateMergeKeeps.
  ///
  /// In en, this message translates to:
  /// **'“Merge”: it is one transaction and counts once. The amounts differ: {amount} stays.'**
  String duplicateMergeKeeps(String amount);

  /// No description provided for @duplicateMergeAmount.
  ///
  /// In en, this message translates to:
  /// **'“Merge”: it is one transaction and counts once. The amounts differ: it becomes {amount}.'**
  String duplicateMergeAmount(String amount);

  /// No description provided for @duplicatePurposeStays.
  ///
  /// In en, this message translates to:
  /// **'What it was for stays: {purpose}.'**
  String duplicatePurposeStays(String purpose);

  /// No description provided for @duplicateDifferentText.
  ///
  /// In en, this message translates to:
  /// **'“These are different”: the second one counts too. This cannot be undone.'**
  String get duplicateDifferentText;

  /// No description provided for @duplicateMerged.
  ///
  /// In en, this message translates to:
  /// **'{amount}: one transaction'**
  String duplicateMerged(String amount);

  /// No description provided for @duplicateMergedText.
  ///
  /// In en, this message translates to:
  /// **'It counts once. If this is a mistake, take it apart here now, or later on the page of the transaction. Then both count, each for what it was before, or the second one waits in the review. You will not be asked again.'**
  String get duplicateMergedText;

  /// No description provided for @duplicateSeparate.
  ///
  /// In en, this message translates to:
  /// **'Take apart'**
  String get duplicateSeparate;

  /// No description provided for @duplicateKept.
  ///
  /// In en, this message translates to:
  /// **'{amount}: two transactions'**
  String duplicateKept(String amount);

  /// No description provided for @duplicateKeptText.
  ///
  /// In en, this message translates to:
  /// **'Both count. The second one: {name} ({date}).'**
  String duplicateKeptText(String name, String date);

  /// No description provided for @duplicateKeptWaits.
  ///
  /// In en, this message translates to:
  /// **'Both count. Say what the second one was.'**
  String get duplicateKeptWaits;

  /// No description provided for @duplicateMoved.
  ///
  /// In en, this message translates to:
  /// **'The first one, {amount}, has already moved money in your savings or between your accounts, with this amount. Open it and choose “Change what it was”, then merge. Or say that these are different.'**
  String duplicateMoved(String amount);

  /// No description provided for @duplicateMovedApart.
  ///
  /// In en, this message translates to:
  /// **'It has already moved money in your savings or between your accounts, with the amount {amount}. Choose “Change what it was” on its page, then take it apart.'**
  String duplicateMovedApart(String amount);

  /// No description provided for @duplicatesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction looks like a repeat} other{{count} transactions look like repeats}}'**
  String duplicatesWaiting(int count);

  /// No description provided for @duplicatesWaitingText.
  ///
  /// In en, this message translates to:
  /// **'Until you decide, only the first of the two is counted and shown.'**
  String get duplicatesWaitingText;

  /// No description provided for @duplicatesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the review'**
  String get duplicatesOpen;

  /// No description provided for @reviewLateExpense.
  ///
  /// In en, this message translates to:
  /// **'After you sorted the difference of {amount}, expenses from before that balance were added. If you entered one of them by hand and it is already a part of the {amount}, delete it. Else say where the money came from.'**
  String reviewLateExpense(String amount);

  /// No description provided for @reviewLateIncome.
  ///
  /// In en, this message translates to:
  /// **'After you sorted the difference of {amount}, incomes from before that balance were added. If you entered one of them by hand and it is already a part of the {amount}, delete it. Else say what the money was spent on.'**
  String reviewLateIncome(String amount);

  /// No description provided for @staleHold.
  ///
  /// In en, this message translates to:
  /// **'not posted for a long time'**
  String get staleHold;

  /// No description provided for @staleHoldSince.
  ///
  /// In en, this message translates to:
  /// **'hold since {date}'**
  String staleHoldSince(String date);

  /// No description provided for @staleHoldText.
  ///
  /// In en, this message translates to:
  /// **'“Cancelled by the bank”: the money is yours again, this cannot be undone. “Keep”: nothing changes and you will not be asked again.'**
  String get staleHoldText;

  /// No description provided for @staleHoldCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by the bank'**
  String get staleHoldCancel;

  /// No description provided for @staleHoldKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get staleHoldKeep;

  /// No description provided for @staleHoldCancelled.
  ///
  /// In en, this message translates to:
  /// **'{amount}: cancelled by the bank'**
  String staleHoldCancelled(String amount);

  /// No description provided for @staleHoldKept.
  ///
  /// In en, this message translates to:
  /// **'{amount}: the hold stays'**
  String staleHoldKept(String amount);

  /// No description provided for @staleHoldUsed.
  ///
  /// In en, this message translates to:
  /// **'Something else is counted from it: a payout or savings. Open it and change that first, or keep the hold.'**
  String get staleHoldUsed;

  /// No description provided for @staleHoldClosed.
  ///
  /// In en, this message translates to:
  /// **'It has paid for something in a closed period. You can only keep it.'**
  String get staleHoldClosed;

  /// No description provided for @duplicateMergeLater.
  ///
  /// In en, this message translates to:
  /// **'You can take it apart later on the page of the transaction.'**
  String get duplicateMergeLater;

  /// No description provided for @duplicateMergeAnswers.
  ///
  /// In en, this message translates to:
  /// **'“Merge” also answers what it was: the first one becomes everyday, as you have entered it.'**
  String get duplicateMergeAnswers;

  /// No description provided for @duplicateOpenFirst.
  ///
  /// In en, this message translates to:
  /// **'Open the first one'**
  String get duplicateOpenFirst;

  /// No description provided for @duplicateOpenSecond.
  ///
  /// In en, this message translates to:
  /// **'Open the second one'**
  String get duplicateOpenSecond;

  /// No description provided for @duplicateSecondWaits.
  ///
  /// In en, this message translates to:
  /// **'The second one waits for your answer in the review: {name} ({date}).'**
  String duplicateSecondWaits(String name, String date);

  /// No description provided for @joinedTitle.
  ///
  /// In en, this message translates to:
  /// **'What it is made of'**
  String get joinedTitle;

  /// No description provided for @joinedText.
  ///
  /// In en, this message translates to:
  /// **'It counts once. If you take it apart, both count, each for what it was before. If that is not possible any more, the second one waits in the review. They cannot be merged again.'**
  String get joinedText;

  /// No description provided for @joinedClosed.
  ///
  /// In en, this message translates to:
  /// **'A closed period is counted with it, so it cannot be taken apart.'**
  String get joinedClosed;

  /// No description provided for @joinedSources.
  ///
  /// In en, this message translates to:
  /// **'{first} and {last}'**
  String joinedSources(String first, String last);

  /// No description provided for @reviewLateExpenseOne.
  ///
  /// In en, this message translates to:
  /// **'After you sorted the difference of {sorted}, an expense of {amount} on {date} was added.'**
  String reviewLateExpenseOne(String sorted, String amount, String date);

  /// No description provided for @reviewLateIncomeOne.
  ///
  /// In en, this message translates to:
  /// **'After you sorted the difference of {sorted}, an income of {amount} on {date} was added.'**
  String reviewLateIncomeOne(String sorted, String amount, String date);

  /// No description provided for @reviewLateExpenseDelete.
  ///
  /// In en, this message translates to:
  /// **'If it is already a part of the {amount}, delete it. Else say where the money came from.'**
  String reviewLateExpenseDelete(String amount);

  /// No description provided for @reviewLateIncomeDelete.
  ///
  /// In en, this message translates to:
  /// **'If it is already a part of the {amount}, delete it. Else say what the money was spent on.'**
  String reviewLateIncomeDelete(String amount);

  /// No description provided for @reviewLateExpenseBank.
  ///
  /// In en, this message translates to:
  /// **'Together they are more than was missing. Say where the rest of the money came from.'**
  String get reviewLateExpenseBank;

  /// No description provided for @reviewLateIncomeBank.
  ///
  /// In en, this message translates to:
  /// **'Together they are more than was found. Say what the rest of the money was spent on.'**
  String get reviewLateIncomeBank;

  /// No description provided for @reviewLateExpenseOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the expense'**
  String get reviewLateExpenseOpen;

  /// No description provided for @reviewLateIncomeOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the income'**
  String get reviewLateIncomeOpen;

  /// No description provided for @reviewLateHistoryOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the history of the account'**
  String get reviewLateHistoryOpen;

  /// No description provided for @staleHoldTitle.
  ///
  /// In en, this message translates to:
  /// **'What became of this hold?'**
  String get staleHoldTitle;

  /// No description provided for @staleHoldPaid.
  ///
  /// In en, this message translates to:
  /// **'If the bank has cancelled it, the payment that it paid becomes unpaid again.'**
  String get staleHoldPaid;

  /// No description provided for @staleHoldDebt.
  ///
  /// In en, this message translates to:
  /// **'If the bank has cancelled it, the record “{kind}” ({name}) is deleted too.'**
  String staleHoldDebt(String kind, String name);

  /// No description provided for @staleHoldDebtOff.
  ///
  /// In en, this message translates to:
  /// **'If the bank has cancelled it, its debt in the module “Debts” is deleted too.'**
  String get staleHoldDebtOff;

  /// No description provided for @staleHoldTransfer.
  ///
  /// In en, this message translates to:
  /// **'It is one side of a transfer. If the bank has cancelled it, only this side goes, the other one stays in your transactions.'**
  String get staleHoldTransfer;

  /// No description provided for @paymentAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a payment'**
  String get paymentAdd;

  /// No description provided for @paymentNew.
  ///
  /// In en, this message translates to:
  /// **'New payment'**
  String get paymentNew;

  /// No description provided for @paymentKind.
  ///
  /// In en, this message translates to:
  /// **'Mandatory payment'**
  String get paymentKind;

  /// No description provided for @paymentAddIt.
  ///
  /// In en, this message translates to:
  /// **'Add the payment'**
  String get paymentAddIt;

  /// No description provided for @paymentNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Add an account first: payments are taken from it.'**
  String get paymentNoAccount;

  /// No description provided for @paymentHowOften.
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get paymentHowOften;

  /// No description provided for @paymentEveryPeriod.
  ///
  /// In en, this message translates to:
  /// **'Every period'**
  String get paymentEveryPeriod;

  /// No description provided for @paymentEveryPeriods.
  ///
  /// In en, this message translates to:
  /// **'Once every few periods'**
  String get paymentEveryPeriods;

  /// No description provided for @paymentOnceAYear.
  ///
  /// In en, this message translates to:
  /// **'Once a year'**
  String get paymentOnceAYear;

  /// No description provided for @paymentOnDates.
  ///
  /// In en, this message translates to:
  /// **'On certain dates'**
  String get paymentOnDates;

  /// No description provided for @paymentPeriodIs.
  ///
  /// In en, this message translates to:
  /// **'A period goes from payout to payout.'**
  String get paymentPeriodIs;

  /// No description provided for @paymentEvery.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get paymentEvery;

  /// No description provided for @paymentPeriods.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 period} other{{count} periods}}'**
  String paymentPeriods(int count);

  /// No description provided for @paymentMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get paymentMonth;

  /// No description provided for @paymentMonthMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the month of the payment.'**
  String get paymentMonthMissing;

  /// No description provided for @paymentDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get paymentDay;

  /// No description provided for @paymentDayMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the day of the payment.'**
  String get paymentDayMissing;

  /// No description provided for @paymentStart.
  ///
  /// In en, this message translates to:
  /// **'Starting on'**
  String get paymentStart;

  /// No description provided for @paymentFirst.
  ///
  /// In en, this message translates to:
  /// **'The first payment is on {date}.'**
  String paymentFirst(String date);

  /// No description provided for @paymentMissed.
  ///
  /// In en, this message translates to:
  /// **'{date} has already passed'**
  String paymentMissed(String date);

  /// No description provided for @paymentMissedText.
  ///
  /// In en, this message translates to:
  /// **'That payment is not subtracted from “can spend”.'**
  String get paymentMissedText;

  /// No description provided for @paymentMissedCount.
  ///
  /// In en, this message translates to:
  /// **'Count it too'**
  String get paymentMissedCount;

  /// No description provided for @paymentUntil.
  ///
  /// In en, this message translates to:
  /// **'Until'**
  String get paymentUntil;

  /// No description provided for @paymentNoEnd.
  ///
  /// In en, this message translates to:
  /// **'No end date'**
  String get paymentNoEnd;

  /// No description provided for @paymentNoEndSet.
  ///
  /// In en, this message translates to:
  /// **'Remove the end date'**
  String get paymentNoEndSet;

  /// No description provided for @paymentEndEarly.
  ///
  /// In en, this message translates to:
  /// **'Choose {date} or a later day.'**
  String paymentEndEarly(String date);

  /// No description provided for @paymentDateAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a date'**
  String get paymentDateAdd;

  /// No description provided for @paymentDateDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete {date}'**
  String paymentDateDelete(String date);

  /// No description provided for @paymentDatesMissing.
  ///
  /// In en, this message translates to:
  /// **'Add a date.'**
  String get paymentDatesMissing;

  /// No description provided for @paymentDateEarly.
  ///
  /// In en, this message translates to:
  /// **'{date} is before the change. Choose an earlier day in “From”.'**
  String paymentDateEarly(String date);

  /// No description provided for @paymentFromHint.
  ///
  /// In en, this message translates to:
  /// **'Payments before this day stay as they are.'**
  String get paymentFromHint;

  /// No description provided for @paymentEveryPeriodOn.
  ///
  /// In en, this message translates to:
  /// **'every period, on {day}'**
  String paymentEveryPeriodOn(String day);

  /// No description provided for @paymentEveryPeriodsOn.
  ///
  /// In en, this message translates to:
  /// **'once every {count} periods, on {day}'**
  String paymentEveryPeriodsOn(int count, String day);

  /// No description provided for @paymentOnceAYearOn.
  ///
  /// In en, this message translates to:
  /// **'once a year, on {date}'**
  String paymentOnceAYearOn(String date);

  /// No description provided for @paymentDatesOn.
  ///
  /// In en, this message translates to:
  /// **'on {dates}'**
  String paymentDatesOn(String dates);

  /// No description provided for @paymentUntilOn.
  ///
  /// In en, this message translates to:
  /// **'until {date}'**
  String paymentUntilOn(String date);

  /// No description provided for @paymentsNow.
  ///
  /// In en, this message translates to:
  /// **'Payments of this period'**
  String get paymentsNow;

  /// No description provided for @paymentsMonth.
  ///
  /// In en, this message translates to:
  /// **'Payments of the month ahead'**
  String get paymentsMonth;

  /// No description provided for @paymentUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid yet'**
  String get paymentUnpaid;

  /// No description provided for @paymentUnpaidAhead.
  ///
  /// In en, this message translates to:
  /// **'Next period, not paid yet'**
  String get paymentUnpaidAhead;

  /// No description provided for @paymentPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paymentPaid;

  /// No description provided for @paymentPaidAhead.
  ///
  /// In en, this message translates to:
  /// **'Paid in advance'**
  String get paymentPaidAhead;

  /// No description provided for @paymentSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped in this period'**
  String get paymentSkipped;

  /// No description provided for @paymentOutside.
  ///
  /// In en, this message translates to:
  /// **'Paid with other money'**
  String get paymentOutside;

  /// No description provided for @paymentLine.
  ///
  /// In en, this message translates to:
  /// **'{date} · {state}'**
  String paymentLine(String date, String state);

  /// No description provided for @paymentOn.
  ///
  /// In en, this message translates to:
  /// **'Mandatory payment, {date}'**
  String paymentOn(String date);

  /// No description provided for @paymentWhich.
  ///
  /// In en, this message translates to:
  /// **'Which transaction paid it?'**
  String get paymentWhich;

  /// No description provided for @paymentExpenseOn.
  ///
  /// In en, this message translates to:
  /// **'Expense on {account}'**
  String paymentExpenseOn(String account);

  /// No description provided for @paymentLooksRight.
  ///
  /// In en, this message translates to:
  /// **'looks right'**
  String get paymentLooksRight;

  /// No description provided for @paymentChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a transaction'**
  String get paymentChoose;

  /// No description provided for @paymentChooseOther.
  ///
  /// In en, this message translates to:
  /// **'Choose another transaction'**
  String get paymentChooseOther;

  /// No description provided for @paymentPaidWith.
  ///
  /// In en, this message translates to:
  /// **'Paid with this transaction'**
  String get paymentPaidWith;

  /// No description provided for @paymentPaidWithout.
  ///
  /// In en, this message translates to:
  /// **'Paid, without a transaction'**
  String get paymentPaidWithout;

  /// No description provided for @paymentMarkPaid.
  ///
  /// In en, this message translates to:
  /// **'Mark as paid'**
  String get paymentMarkPaid;

  /// No description provided for @paymentMarkPaidAhead.
  ///
  /// In en, this message translates to:
  /// **'Mark as paid in advance'**
  String get paymentMarkPaidAhead;

  /// No description provided for @paymentMarkUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Mark as not paid'**
  String get paymentMarkUnpaid;

  /// No description provided for @paymentSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip it in this period'**
  String get paymentSkip;

  /// No description provided for @paymentBringBack.
  ///
  /// In en, this message translates to:
  /// **'Bring it back'**
  String get paymentBringBack;

  /// No description provided for @paymentNotCounted.
  ///
  /// In en, this message translates to:
  /// **'Not counted in this period'**
  String get paymentNotCounted;

  /// No description provided for @paymentNext.
  ///
  /// In en, this message translates to:
  /// **'The next one is on {date}, the plan does not change.'**
  String paymentNext(String date);

  /// No description provided for @paymentPlanSame.
  ///
  /// In en, this message translates to:
  /// **'The plan does not change.'**
  String get paymentPlanSame;

  /// No description provided for @paymentNextPeriod.
  ///
  /// In en, this message translates to:
  /// **'It belongs to the next period'**
  String get paymentNextPeriod;

  /// No description provided for @paymentNextPeriodText.
  ///
  /// In en, this message translates to:
  /// **'The payout is delayed. If you mark it now, it is already paid when the period opens.'**
  String get paymentNextPeriodText;

  /// No description provided for @paymentSettled.
  ///
  /// In en, this message translates to:
  /// **'It is not subtracted from “can spend”'**
  String get paymentSettled;

  /// No description provided for @paymentLinked.
  ///
  /// In en, this message translates to:
  /// **'A transaction is linked to it.'**
  String get paymentLinked;

  /// No description provided for @paymentGone.
  ///
  /// In en, this message translates to:
  /// **'This payment is not in the current period any more'**
  String get paymentGone;

  /// No description provided for @paymentChanged.
  ///
  /// In en, this message translates to:
  /// **'This payment has changed'**
  String get paymentChanged;

  /// No description provided for @paymentChangedText.
  ///
  /// In en, this message translates to:
  /// **'Go back and open it again.'**
  String get paymentChangedText;

  /// No description provided for @paymentIsThis.
  ///
  /// In en, this message translates to:
  /// **'Is this the {name} payment?'**
  String paymentIsThis(String name);

  /// No description provided for @paymentPlanHas.
  ///
  /// In en, this message translates to:
  /// **'The plan has {amount} on {date}.'**
  String paymentPlanHas(String amount, String date);

  /// No description provided for @paymentYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, paid'**
  String get paymentYes;

  /// No description provided for @paymentOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the payment'**
  String get paymentOpen;

  /// No description provided for @paymentConfirmed.
  ///
  /// In en, this message translates to:
  /// **'The {name} payment is marked as paid'**
  String paymentConfirmed(String name);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @alreadyReviewed.
  ///
  /// In en, this message translates to:
  /// **'This transaction is already sorted'**
  String get alreadyReviewed;

  /// No description provided for @alreadyReviewedText.
  ///
  /// In en, this message translates to:
  /// **'It has another purpose. If the payment is paid, mark it without a transaction.'**
  String get alreadyReviewedText;

  /// No description provided for @planWas.
  ///
  /// In en, this message translates to:
  /// **'was {amount}'**
  String planWas(String amount);

  /// No description provided for @planFromHint.
  ///
  /// In en, this message translates to:
  /// **'Closed periods keep the old plan.'**
  String get planFromHint;

  /// No description provided for @everydayNotSet.
  ///
  /// In en, this message translates to:
  /// **'not set'**
  String get everydayNotSet;

  /// No description provided for @everydayWhat.
  ///
  /// In en, this message translates to:
  /// **'food, transport and other small things'**
  String get everydayWhat;

  /// No description provided for @everydayEach.
  ///
  /// In en, this message translates to:
  /// **'For each period'**
  String get everydayEach;

  /// No description provided for @everydayEachText.
  ///
  /// In en, this message translates to:
  /// **'for each period: food, transport and other small things'**
  String get everydayEachText;

  /// No description provided for @everydayMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount, 0 is fine.'**
  String get everydayMissing;

  /// No description provided for @everydaySpentSince.
  ///
  /// In en, this message translates to:
  /// **'Spent since {date}'**
  String everydaySpentSince(String date);

  /// No description provided for @everydayOver.
  ///
  /// In en, this message translates to:
  /// **'It is {amount} more than planned.'**
  String everydayOver(String amount);

  /// No description provided for @everydayBack.
  ///
  /// In en, this message translates to:
  /// **'More came back than was spent.'**
  String get everydayBack;

  /// No description provided for @everydayUsually.
  ///
  /// In en, this message translates to:
  /// **'Usually you spend {amount}'**
  String everydayUsually(String amount);

  /// No description provided for @everydayAverage.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The average of 1 closed period.} other{The average of {count} closed periods.}}'**
  String everydayAverage(int count);

  /// No description provided for @everydayUse.
  ///
  /// In en, this message translates to:
  /// **'Use it as the new amount'**
  String get everydayUse;

  /// No description provided for @everydayNoData.
  ///
  /// In en, this message translates to:
  /// **'Not enough data'**
  String get everydayNoData;

  /// No description provided for @everydayNoDataText.
  ///
  /// In en, this message translates to:
  /// **'At least 1 closed period needed.'**
  String get everydayNoDataText;

  /// No description provided for @incomeExpected.
  ///
  /// In en, this message translates to:
  /// **'Expected income'**
  String get incomeExpected;

  /// No description provided for @incomeRate.
  ///
  /// In en, this message translates to:
  /// **'Rate × hours'**
  String get incomeRate;

  /// No description provided for @incomeUsual.
  ///
  /// In en, this message translates to:
  /// **'Usual income'**
  String get incomeUsual;

  /// No description provided for @incomeCautious.
  ///
  /// In en, this message translates to:
  /// **'Cautious income'**
  String get incomeCautious;

  /// No description provided for @incomeCautiousHint.
  ///
  /// In en, this message translates to:
  /// **'What comes even in a bad month.'**
  String get incomeCautiousHint;

  /// No description provided for @incomeUsualTitle.
  ///
  /// In en, this message translates to:
  /// **'Usual'**
  String get incomeUsualTitle;

  /// No description provided for @incomeCautiousTitle.
  ///
  /// In en, this message translates to:
  /// **'Cautious'**
  String get incomeCautiousTitle;

  /// No description provided for @incomeRateOne.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get incomeRateOne;

  /// No description provided for @incomeHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get incomeHours;

  /// No description provided for @incomeEach.
  ///
  /// In en, this message translates to:
  /// **'Each payout'**
  String get incomeEach;

  /// No description provided for @incomeMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter the usual and the cautious income.'**
  String get incomeMissing;

  /// No description provided for @incomeRateMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter the rates and the hours.'**
  String get incomeRateMissing;

  /// No description provided for @incomeCautiousAbove.
  ///
  /// In en, this message translates to:
  /// **'Cautious income cannot be greater than usual.'**
  String get incomeCautiousAbove;

  /// No description provided for @incomeCautiousAboveMissing.
  ///
  /// In en, this message translates to:
  /// **'Lower the cautious income.'**
  String get incomeCautiousAboveMissing;

  /// No description provided for @incomeTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This amount is too large.'**
  String get incomeTooLarge;

  /// No description provided for @incomeTooLargeMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter a smaller income.'**
  String get incomeTooLargeMissing;

  /// No description provided for @payoutsSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up payouts'**
  String get payoutsSetUp;

  /// No description provided for @payoutsAreSetUp.
  ///
  /// In en, this message translates to:
  /// **'The payouts are set up already. Change them in the plan.'**
  String get payoutsAreSetUp;

  /// No description provided for @payoutsNeedAccount.
  ///
  /// In en, this message translates to:
  /// **'Add an account first'**
  String get payoutsNeedAccount;

  /// No description provided for @payoutsNeedAccountText.
  ///
  /// In en, this message translates to:
  /// **'Payouts come to one of your accounts.'**
  String get payoutsNeedAccountText;

  /// No description provided for @payoutDay.
  ///
  /// In en, this message translates to:
  /// **'Payout day'**
  String get payoutDay;

  /// No description provided for @payoutDayOf.
  ///
  /// In en, this message translates to:
  /// **'{day, select, 1{the 1st} 2{the 2nd} 3{the 3rd} 21{the 21st} 22{the 22nd} 23{the 23rd} 31{the 31st} other{the {day}th}}'**
  String payoutDayOf(String day);

  /// What a screen reader says for a number of the grid
  ///
  /// In en, this message translates to:
  /// **'{day, select, 1{1st} 2{2nd} 3{3rd} 21{21st} 22{22nd} 23{23rd} 31{31st} other{{day}th}}'**
  String dayOfMonth(String day);

  /// No description provided for @payoutDayMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the payout day.'**
  String get payoutDayMissing;

  /// No description provided for @payoutDayShort.
  ///
  /// In en, this message translates to:
  /// **'In a shorter month, its last day.'**
  String get payoutDayShort;

  /// No description provided for @payoutAccount.
  ///
  /// In en, this message translates to:
  /// **'Comes to the account'**
  String get payoutAccount;

  /// No description provided for @payoutDayStays.
  ///
  /// In en, this message translates to:
  /// **'{date} stays'**
  String payoutDayStays(String date);

  /// No description provided for @payoutDayStaysThen.
  ///
  /// In en, this message translates to:
  /// **'{date} stays, then {next}'**
  String payoutDayStaysThen(String date, String next);

  /// No description provided for @payoutDayStaysText.
  ///
  /// In en, this message translates to:
  /// **'The new day works from the payout after the next one.'**
  String get payoutDayStaysText;

  /// No description provided for @planChange.
  ///
  /// In en, this message translates to:
  /// **'Change of the plan'**
  String get planChange;

  /// No description provided for @planChangeSave.
  ///
  /// In en, this message translates to:
  /// **'Save the change'**
  String get planChangeSave;

  /// No description provided for @planFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get planFrom;

  /// No description provided for @planReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get planReason;

  /// No description provided for @planReasonMissing.
  ///
  /// In en, this message translates to:
  /// **'Write the reason.'**
  String get planReasonMissing;

  /// No description provided for @planReasonRefused.
  ///
  /// In en, this message translates to:
  /// **'A reason has at most 1,000 characters.'**
  String get planReasonRefused;

  /// No description provided for @planUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Nothing has changed yet.'**
  String get planUnchanged;

  /// No description provided for @planClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed periods are not rewritten'**
  String get planClosed;

  /// No description provided for @planClosedText.
  ///
  /// In en, this message translates to:
  /// **'Choose a day of the current period or a later one.'**
  String get planClosedText;

  /// No description provided for @planIncomeOf.
  ///
  /// In en, this message translates to:
  /// **'usual {usual}, cautious {cautious}'**
  String planIncomeOf(String usual, String cautious);

  /// No description provided for @planLater.
  ///
  /// In en, this message translates to:
  /// **'from {date}: {content}'**
  String planLater(String date, String content);

  /// No description provided for @planStart.
  ///
  /// In en, this message translates to:
  /// **'Start with your income'**
  String get planStart;

  /// No description provided for @planSchedule.
  ///
  /// In en, this message translates to:
  /// **'payout schedule'**
  String get planSchedule;

  /// No description provided for @planReserve.
  ///
  /// In en, this message translates to:
  /// **'contingency reserve'**
  String get planReserve;

  /// No description provided for @planCushion.
  ///
  /// In en, this message translates to:
  /// **'emergency cushion'**
  String get planCushion;

  /// No description provided for @roadTitle.
  ///
  /// In en, this message translates to:
  /// **'The road ahead'**
  String get roadTitle;

  /// No description provided for @roadText.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Free money after the next payout} other{Free money after each of {count} payouts}}'**
  String roadText(int count);

  /// No description provided for @roadUsual.
  ///
  /// In en, this message translates to:
  /// **'usual'**
  String get roadUsual;

  /// No description provided for @roadCautious.
  ///
  /// In en, this message translates to:
  /// **'cautious'**
  String get roadCautious;

  /// No description provided for @roadUsualOf.
  ///
  /// In en, this message translates to:
  /// **'usual {amount}'**
  String roadUsualOf(String amount);

  /// No description provided for @roadCautiousOf.
  ///
  /// In en, this message translates to:
  /// **'cautious {amount}'**
  String roadCautiousOf(String amount);

  /// No description provided for @roadChart.
  ///
  /// In en, this message translates to:
  /// **'Chart. With usual income from {usualFrom} on {from} to {usualTo} on {to}. With cautious income from {cautiousFrom} to {cautiousTo}.'**
  String roadChart(
    String usualFrom,
    String from,
    String usualTo,
    String to,
    String cautiousFrom,
    String cautiousTo,
  );

  /// No description provided for @roadShort.
  ///
  /// In en, this message translates to:
  /// **'Short by {amount} on {date} if income is cautious'**
  String roadShort(String amount, String date);

  /// No description provided for @roadShortUsual.
  ///
  /// In en, this message translates to:
  /// **'Short by {amount} on {date} even with usual income'**
  String roadShortUsual(String amount, String date);

  /// No description provided for @roadRunsOut.
  ///
  /// In en, this message translates to:
  /// **'The money runs out on {date}'**
  String roadRunsOut(String date);

  /// No description provided for @roadIncomeZeroFrom.
  ///
  /// In en, this message translates to:
  /// **'Income is 0 from {date}.'**
  String roadIncomeZeroFrom(String date);

  /// No description provided for @roadFirstShort.
  ///
  /// In en, this message translates to:
  /// **'If income is cautious, the first shortfall is on {date}.'**
  String roadFirstShort(String date);

  /// No description provided for @roadOverstated.
  ///
  /// In en, this message translates to:
  /// **'Forecast without a contingency reserve, most likely overstated'**
  String get roadOverstated;

  /// No description provided for @roadUnsent.
  ///
  /// In en, this message translates to:
  /// **'The forecast does not have the records that are not sent yet.'**
  String get roadUnsent;

  /// No description provided for @payouts.
  ///
  /// In en, this message translates to:
  /// **'Payouts'**
  String get payouts;

  /// No description provided for @payoutsFree.
  ///
  /// In en, this message translates to:
  /// **'Free after the payout'**
  String get payoutsFree;

  /// No description provided for @payoutsShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String payoutsShowAll(int count);

  /// No description provided for @payoutsShowFewer.
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get payoutsShowFewer;

  /// No description provided for @payoutFreeOf.
  ///
  /// In en, this message translates to:
  /// **'{day}, free after the payout'**
  String payoutFreeOf(String day);

  /// No description provided for @payoutDelayed.
  ///
  /// In en, this message translates to:
  /// **'delayed'**
  String get payoutDelayed;

  /// No description provided for @payoutShort.
  ///
  /// In en, this message translates to:
  /// **'Short by {amount}'**
  String payoutShort(String amount);

  /// No description provided for @payoutIncomeZero.
  ///
  /// In en, this message translates to:
  /// **'Income 0'**
  String get payoutIncomeZero;

  /// No description provided for @payoutCorridor.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String payoutCorridor(String from, String to);

  /// No description provided for @payoutPayments.
  ///
  /// In en, this message translates to:
  /// **'Mandatory payments'**
  String get payoutPayments;

  /// No description provided for @payoutEveryday.
  ///
  /// In en, this message translates to:
  /// **'Everyday spending'**
  String get payoutEveryday;

  /// No description provided for @payoutEvents.
  ///
  /// In en, this message translates to:
  /// **'Yearly events'**
  String get payoutEvents;

  /// No description provided for @payoutLine.
  ///
  /// In en, this message translates to:
  /// **'For people and the unexpected'**
  String get payoutLine;

  /// No description provided for @payoutContributions.
  ///
  /// In en, this message translates to:
  /// **'Contributions to savings pots and the cushion'**
  String get payoutContributions;

  /// No description provided for @payoutOn.
  ///
  /// In en, this message translates to:
  /// **'Payout on {date}'**
  String payoutOn(String date);

  /// No description provided for @payoutUntil.
  ///
  /// In en, this message translates to:
  /// **'Until {date}'**
  String payoutUntil(String date);

  /// No description provided for @payoutShortCautious.
  ///
  /// In en, this message translates to:
  /// **'Short by {amount} if income is cautious'**
  String payoutShortCautious(String amount);

  /// No description provided for @payoutShortUsual.
  ///
  /// In en, this message translates to:
  /// **'Short by {amount} even with usual income'**
  String payoutShortUsual(String amount);

  /// No description provided for @payoutDelayedTitle.
  ///
  /// In en, this message translates to:
  /// **'Delayed'**
  String get payoutDelayedTitle;

  /// No description provided for @payoutDelayedText.
  ///
  /// In en, this message translates to:
  /// **'Expected on {date}, not confirmed yet.'**
  String payoutDelayedText(String date);

  /// No description provided for @payoutFreeBefore.
  ///
  /// In en, this message translates to:
  /// **'Free before'**
  String get payoutFreeBefore;

  /// No description provided for @payoutFreeAfter.
  ///
  /// In en, this message translates to:
  /// **'Free after'**
  String get payoutFreeAfter;

  /// No description provided for @payoutCanSpend.
  ///
  /// In en, this message translates to:
  /// **'You can spend before it'**
  String get payoutCanSpend;

  /// No description provided for @payoutEverydayLeft.
  ///
  /// In en, this message translates to:
  /// **'Everyday spending before it'**
  String get payoutEverydayLeft;

  /// No description provided for @payoutGoesOut.
  ///
  /// In en, this message translates to:
  /// **'Goes out'**
  String get payoutGoesOut;

  /// No description provided for @payoutNothingOut.
  ///
  /// In en, this message translates to:
  /// **'No payments or everyday spending are planned yet.'**
  String get payoutNothingOut;

  /// No description provided for @payoutGone.
  ///
  /// In en, this message translates to:
  /// **'This payout is not in the forecast any more'**
  String get payoutGone;

  /// No description provided for @accountInUse.
  ///
  /// In en, this message translates to:
  /// **'This account is used in the plan'**
  String get accountInUse;

  /// No description provided for @accountInUseText.
  ///
  /// In en, this message translates to:
  /// **'First choose another account in \"Plan\" for: {items}.'**
  String accountInUseText(String items);

  /// No description provided for @planStartText.
  ///
  /// In en, this message translates to:
  /// **'A payout day, the usual and the cautious amount.'**
  String get planStartText;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get historyEmpty;

  /// No description provided for @historyEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Add the first one by hand.'**
  String get historyEmptyText;

  /// No description provided for @historyAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a transaction'**
  String get historyAdd;

  /// No description provided for @historyUnsent.
  ///
  /// In en, this message translates to:
  /// **'Not everything is sent yet'**
  String get historyUnsent;

  /// No description provided for @historyUnsentText.
  ///
  /// In en, this message translates to:
  /// **'What you entered without a connection appears here when it is sent.'**
  String get historyUnsentText;

  /// No description provided for @historyAccountGone.
  ///
  /// In en, this message translates to:
  /// **'This account is not here any more'**
  String get historyAccountGone;

  /// No description provided for @historyAccountGoneText.
  ///
  /// In en, this message translates to:
  /// **'It was deleted.'**
  String get historyAccountGoneText;

  /// No description provided for @transactionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not accounted for'**
  String get transactionUnknown;

  /// No description provided for @transactionEveryday.
  ///
  /// In en, this message translates to:
  /// **'everyday'**
  String get transactionEveryday;

  /// No description provided for @transactionOther.
  ///
  /// In en, this message translates to:
  /// **'other large'**
  String get transactionOther;

  /// No description provided for @transactionOtherIncome.
  ///
  /// In en, this message translates to:
  /// **'other income'**
  String get transactionOtherIncome;

  /// No description provided for @transactionTransfer.
  ///
  /// In en, this message translates to:
  /// **'transfer between your accounts'**
  String get transactionTransfer;

  /// No description provided for @reviewKeepTransfer.
  ///
  /// In en, this message translates to:
  /// **'Keep as a transfer'**
  String get reviewKeepTransfer;

  /// No description provided for @reviewTransfer.
  ///
  /// In en, this message translates to:
  /// **'It is a transfer between your own accounts: it is neither spending nor income.'**
  String get reviewTransfer;

  /// No description provided for @reviewDoneTransfer.
  ///
  /// In en, this message translates to:
  /// **'{amount}: a transfer between your accounts'**
  String reviewDoneTransfer(String amount);

  /// No description provided for @transactionPurposeChanged.
  ///
  /// In en, this message translates to:
  /// **'Purpose changed'**
  String get transactionPurposeChanged;

  /// No description provided for @transactionToReview.
  ///
  /// In en, this message translates to:
  /// **'to review'**
  String get transactionToReview;

  /// No description provided for @transactionHold.
  ///
  /// In en, this message translates to:
  /// **'hold'**
  String get transactionHold;

  /// No description provided for @transactionSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get transactionSource;

  /// No description provided for @transactionHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get transactionHistory;

  /// No description provided for @transactionRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get transactionRecorded;

  /// No description provided for @transactionAmountChanged.
  ///
  /// In en, this message translates to:
  /// **'Amount corrected'**
  String get transactionAmountChanged;

  /// No description provided for @transactionAccountChanged.
  ///
  /// In en, this message translates to:
  /// **'Account changed'**
  String get transactionAccountChanged;

  /// No description provided for @transactionMomentChanged.
  ///
  /// In en, this message translates to:
  /// **'Time changed'**
  String get transactionMomentChanged;

  /// No description provided for @transactionNoAccount.
  ///
  /// In en, this message translates to:
  /// **'an account that is gone'**
  String get transactionNoAccount;

  /// No description provided for @transactionBecameSpoken.
  ///
  /// In en, this message translates to:
  /// **'was {was}, now {became}'**
  String transactionBecameSpoken(String was, String became);

  /// No description provided for @transactionLocked.
  ///
  /// In en, this message translates to:
  /// **'It cannot be edited or deleted'**
  String get transactionLocked;

  /// No description provided for @entryAccountGone.
  ///
  /// In en, this message translates to:
  /// **'This account was deleted or archived.'**
  String get entryAccountGone;

  /// No description provided for @entryAccountMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose another account.'**
  String get entryAccountMissing;

  /// No description provided for @historyNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'The transactions are not loaded yet'**
  String get historyNotLoaded;

  /// No description provided for @historyNotLoadedText.
  ///
  /// In en, this message translates to:
  /// **'They appear as soon as there is a connection.'**
  String get historyNotLoadedText;

  /// No description provided for @transactionLockedPayout.
  ///
  /// In en, this message translates to:
  /// **'It is a payout: the plan is counted from it.'**
  String get transactionLockedPayout;

  /// No description provided for @transactionLockedPayoutClosed.
  ///
  /// In en, this message translates to:
  /// **'It is the payout of a closed period: it cannot be corrected any more.'**
  String get transactionLockedPayoutClosed;

  /// No description provided for @correctLockedHold.
  ///
  /// In en, this message translates to:
  /// **'The bank has not posted it yet, so its amount and day can still change. If the bank has cancelled it, delete it.'**
  String get correctLockedHold;

  /// No description provided for @correctLockedHoldSide.
  ///
  /// In en, this message translates to:
  /// **'The bank has not posted it or its other side yet, so its amount and day can still change. If the bank has cancelled it, delete it.'**
  String get correctLockedHoldSide;

  /// No description provided for @correctLockedUnknown.
  ///
  /// In en, this message translates to:
  /// **'It is the difference between a balance and what the app has counted: its amount and day are those of the balance.'**
  String get correctLockedUnknown;

  /// No description provided for @payoutLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'It cannot be deleted: it is a payout'**
  String get payoutLockedTitle;

  /// No description provided for @payoutLockedText.
  ///
  /// In en, this message translates to:
  /// **'The amount can be corrected, the transaction can be replaced.'**
  String get payoutLockedText;

  /// No description provided for @transactionCovered.
  ///
  /// In en, this message translates to:
  /// **'Covered'**
  String get transactionCovered;

  /// No description provided for @transactionSavedIn.
  ///
  /// In en, this message translates to:
  /// **'Set aside in “{name}”'**
  String transactionSavedIn(String name);

  /// No description provided for @correctBothSides.
  ///
  /// In en, this message translates to:
  /// **'The amount and the day change on both sides of the transfer, the account only on this one: {account}.'**
  String correctBothSides(String account);

  /// No description provided for @correctDayBothSides.
  ///
  /// In en, this message translates to:
  /// **'The day changes on both sides of the transfer, the account only on this one: {account}.'**
  String correctDayBothSides(String account);

  /// No description provided for @correctAccountFixed.
  ///
  /// In en, this message translates to:
  /// **'The account stays: the savings of this transaction are on it.'**
  String get correctAccountFixed;

  /// No description provided for @correctSplitFixed.
  ///
  /// In en, this message translates to:
  /// **'The amount is shared out between several savings pots. To correct it, cancel the assignment first, then share it out again.'**
  String get correctSplitFixed;

  /// No description provided for @correctCancelled.
  ///
  /// In en, this message translates to:
  /// **'The assignment is cancelled. Correct the amount, then share it out again.'**
  String get correctCancelled;

  /// No description provided for @correctUnknownFixed.
  ///
  /// In en, this message translates to:
  /// **'The day and the account stay: they are those of the balance.'**
  String get correctUnknownFixed;

  /// No description provided for @correctPayoutNote.
  ///
  /// In en, this message translates to:
  /// **'The payout gets the same amount, and the plan is counted from it. The day and the account stay.'**
  String get correctPayoutNote;

  /// No description provided for @correctPayoutClosed.
  ///
  /// In en, this message translates to:
  /// **'The period of this payout is closed. The amount stays as it is.'**
  String get correctPayoutClosed;

  /// No description provided for @correctPayoutClosedNote.
  ///
  /// In en, this message translates to:
  /// **'The period of this payout is closed.'**
  String get correctPayoutClosedNote;

  /// No description provided for @correctAllRecords.
  ///
  /// In en, this message translates to:
  /// **'It is made of several records, all of them change. To correct only one, take them apart first.'**
  String get correctAllRecords;

  /// No description provided for @correctCheck.
  ///
  /// In en, this message translates to:
  /// **'Check what will change and press the button again.'**
  String get correctCheck;

  /// No description provided for @effectSpent.
  ///
  /// In en, this message translates to:
  /// **'{name}: spent'**
  String effectSpent(String name);

  /// No description provided for @effectPayout.
  ///
  /// In en, this message translates to:
  /// **'Payout'**
  String get effectPayout;

  /// No description provided for @effectLineLeft.
  ///
  /// In en, this message translates to:
  /// **'People, unexpected: left'**
  String get effectLineLeft;

  /// No description provided for @effectUnpaid.
  ///
  /// In en, this message translates to:
  /// **'{name}: the payment will be unpaid again.'**
  String effectUnpaid(String name);

  /// No description provided for @effectStaysPaid.
  ///
  /// In en, this message translates to:
  /// **'{name}: the payment stays paid, its period is closed.'**
  String effectStaysPaid(String name);

  /// No description provided for @effectEveryday.
  ///
  /// In en, this message translates to:
  /// **'{amount} will count as everyday spending.'**
  String effectEveryday(String amount);

  /// No description provided for @deleteHold.
  ///
  /// In en, this message translates to:
  /// **'It will count as cancelled by the bank.'**
  String get deleteHold;

  /// No description provided for @deleteHoldSide.
  ///
  /// In en, this message translates to:
  /// **'Only this side is deleted, as cancelled by the bank. The other one stays and waits in \"Review\".'**
  String get deleteHoldSide;

  /// No description provided for @deletePostedSide.
  ///
  /// In en, this message translates to:
  /// **'Only this side is deleted. The other one, which the bank has not posted yet, stays. If the amount is large, it waits in \"Review\".'**
  String get deletePostedSide;

  /// No description provided for @cancelFirst.
  ///
  /// In en, this message translates to:
  /// **'First cancel the assignment.'**
  String get cancelFirst;

  /// No description provided for @giveBackFirst.
  ///
  /// In en, this message translates to:
  /// **'First put the money back into the savings.'**
  String get giveBackFirst;

  /// No description provided for @deleteSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'This transfer has changed your savings'**
  String get deleteSavedTitle;

  /// No description provided for @deleteThenOneSide.
  ///
  /// In en, this message translates to:
  /// **'Then only this side is deleted, the other one stays.'**
  String get deleteThenOneSide;

  /// No description provided for @deleteUnknown.
  ///
  /// In en, this message translates to:
  /// **'It counts as everyday then, and you are not asked about it again.'**
  String get deleteUnknown;

  /// No description provided for @deleteJoined.
  ///
  /// In en, this message translates to:
  /// **'It is merged from {count} records'**
  String deleteJoined(int count);

  /// No description provided for @deleteJoinedText.
  ///
  /// In en, this message translates to:
  /// **'If the merge was a mistake, take it apart: every transaction stays, and the same ones are not merged again. “Delete” deletes all the records.'**
  String get deleteJoinedText;

  /// No description provided for @deleteIf.
  ///
  /// In en, this message translates to:
  /// **'If you delete it'**
  String get deleteIf;

  /// No description provided for @deleteAllText.
  ///
  /// In en, this message translates to:
  /// **'The records cannot be brought back.'**
  String get deleteAllText;

  /// No description provided for @duplicateSeparateOf.
  ///
  /// In en, this message translates to:
  /// **'Take apart: {record}'**
  String duplicateSeparateOf(String record);

  /// No description provided for @assignCancelled.
  ///
  /// In en, this message translates to:
  /// **'The assignment is cancelled'**
  String get assignCancelled;

  /// No description provided for @assignCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel the assignment?'**
  String get assignCancelTitle;

  /// No description provided for @assignCancelStays.
  ///
  /// In en, this message translates to:
  /// **'The transaction stays. It counts as everyday, or waits in “Review” if it is large or was decided there.'**
  String get assignCancelStays;

  /// No description provided for @assignCancelTransfer.
  ///
  /// In en, this message translates to:
  /// **'The transfer between your accounts stays. If you decided about it in “Review”, it waits there again.'**
  String get assignCancelTransfer;

  /// No description provided for @assignCancelChanged.
  ///
  /// In en, this message translates to:
  /// **'It is something else now'**
  String get assignCancelChanged;

  /// No description provided for @assignCancelChangedText.
  ///
  /// In en, this message translates to:
  /// **'What it was for has been changed. Look at the page of the transaction.'**
  String get assignCancelChangedText;

  /// No description provided for @cancelledSaved.
  ///
  /// In en, this message translates to:
  /// **'{amount} is taken out of “{name}”.'**
  String cancelledSaved(String amount, String name);

  /// No description provided for @cancelledPayment.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is unpaid again.'**
  String cancelledPayment(String name);

  /// No description provided for @cancelledEvent.
  ///
  /// In en, this message translates to:
  /// **'It does not count as spent for “{name}” any more.'**
  String cancelledEvent(String name);

  /// No description provided for @cancelledPeople.
  ///
  /// In en, this message translates to:
  /// **'It does not use the line for people and the reserve any more.'**
  String get cancelledPeople;

  /// No description provided for @historyTied.
  ///
  /// In en, this message translates to:
  /// **'{amount} is tied to this account.'**
  String historyTied(String amount);

  /// No description provided for @historyArchived.
  ///
  /// In en, this message translates to:
  /// **'Not part of any calculation'**
  String get historyArchived;

  /// No description provided for @historyArchivedText.
  ///
  /// In en, this message translates to:
  /// **'The account is in the archive. The history stays.'**
  String get historyArchivedText;

  /// No description provided for @transactionWrongExpense.
  ///
  /// In en, this message translates to:
  /// **'An expense instead of an income? Delete the record and enter it again.'**
  String get transactionWrongExpense;

  /// No description provided for @transactionWrongIncome.
  ///
  /// In en, this message translates to:
  /// **'An income instead of an expense? Delete the record and enter it again.'**
  String get transactionWrongIncome;

  /// No description provided for @transactionGone.
  ///
  /// In en, this message translates to:
  /// **'This transaction is not here any more'**
  String get transactionGone;

  /// No description provided for @transactionGoneText.
  ///
  /// In en, this message translates to:
  /// **'It was deleted on another device.'**
  String get transactionGoneText;

  /// No description provided for @transactionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get transactionEdit;

  /// No description provided for @transactionWas.
  ///
  /// In en, this message translates to:
  /// **'was {amount}'**
  String transactionWas(String amount);

  /// No description provided for @transactionUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'The change may have been saved already. Try again to find out.'**
  String get transactionUnconfirmed;

  /// No description provided for @transactionNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get transactionNotSaved;

  /// No description provided for @transactionNotSavedText.
  ///
  /// In en, this message translates to:
  /// **'The transaction or the account was deleted on another device.'**
  String get transactionNotSavedText;

  /// No description provided for @transferLocked.
  ///
  /// In en, this message translates to:
  /// **'It cannot be edited'**
  String get transferLocked;

  /// No description provided for @transferName.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transferName;

  /// No description provided for @transferTo.
  ///
  /// In en, this message translates to:
  /// **'Transfer to {account}'**
  String transferTo(String account);

  /// No description provided for @transferFrom.
  ///
  /// In en, this message translates to:
  /// **'Transfer from {account}'**
  String transferFrom(String account);

  /// No description provided for @transferRoute.
  ///
  /// In en, this message translates to:
  /// **'from {from} to {to}'**
  String transferRoute(String from, String to);

  /// No description provided for @transferOtherSide.
  ///
  /// In en, this message translates to:
  /// **'Other side'**
  String get transferOtherSide;

  /// No description provided for @transferJoined.
  ///
  /// In en, this message translates to:
  /// **'Joined into a transfer: {amount}'**
  String transferJoined(String amount);

  /// No description provided for @transferJoinedText.
  ///
  /// In en, this message translates to:
  /// **'From {from} to {to}. The app has found the other side by itself.'**
  String transferJoinedText(String from, String to);

  /// No description provided for @transferOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get transferOpen;

  /// No description provided for @transferHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get transferHide;

  /// No description provided for @transferChanged.
  ///
  /// In en, this message translates to:
  /// **'The transfer was changed on another device'**
  String get transferChanged;

  /// No description provided for @transferChangedText.
  ///
  /// In en, this message translates to:
  /// **'Check what will be deleted, then press the button again.'**
  String get transferChangedText;

  /// No description provided for @reviewSeparate.
  ///
  /// In en, this message translates to:
  /// **'They are different transactions'**
  String get reviewSeparate;

  /// No description provided for @transactionIncludedBoth.
  ///
  /// In en, this message translates to:
  /// **'The balance of {first} is from {firstMoment}, that of {second} from {secondMoment}. Transactions before that time are in them already and do not change them.'**
  String transactionIncludedBoth(
    String first,
    String firstMoment,
    String second,
    String secondMoment,
  );

  /// No description provided for @savingsUsedSpent.
  ///
  /// In en, this message translates to:
  /// **'{items}: the money has been spent already. First cancel that spending: it is in the history of the savings pot.'**
  String savingsUsedSpent(String items);

  /// No description provided for @savingsUsedGone.
  ///
  /// In en, this message translates to:
  /// **'{items}: not in the plan any more, so its money cannot be changed. This transaction stays as it is.'**
  String savingsUsedGone(String items);

  /// No description provided for @savingsUsedOpen.
  ///
  /// In en, this message translates to:
  /// **'Open “{name}”'**
  String savingsUsedOpen(String name);

  /// No description provided for @savingsUsedFirst.
  ///
  /// In en, this message translates to:
  /// **'First cancel the spending of this money.'**
  String get savingsUsedFirst;

  /// No description provided for @transferDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the transfer?'**
  String get transferDeleteTitle;

  /// No description provided for @transferDeleteBoth.
  ///
  /// In en, this message translates to:
  /// **'Both records will be deleted, they cannot be brought back.'**
  String get transferDeleteBoth;

  /// No description provided for @transferDeleteApart.
  ///
  /// In en, this message translates to:
  /// **'If they were two different transactions, add each of them again with the same amount and date: they will stay separate.'**
  String get transferDeleteApart;

  /// No description provided for @transferDeleteSaved.
  ///
  /// In en, this message translates to:
  /// **'What has been saved in the goal or the cushion it was for will change too.'**
  String get transferDeleteSaved;

  /// No description provided for @savingsUsed.
  ///
  /// In en, this message translates to:
  /// **'These savings cannot be changed any more'**
  String get savingsUsed;

  /// No description provided for @transactionDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the transaction?'**
  String get transactionDeleteTitle;

  /// No description provided for @transactionDeleted.
  ///
  /// In en, this message translates to:
  /// **'The transaction is deleted'**
  String get transactionDeleted;

  /// No description provided for @transactionDeleteText.
  ///
  /// In en, this message translates to:
  /// **'It cannot be brought back.'**
  String get transactionDeleteText;

  /// No description provided for @transactionEffect.
  ///
  /// In en, this message translates to:
  /// **'What will change'**
  String get transactionEffect;

  /// No description provided for @transactionStays.
  ///
  /// In en, this message translates to:
  /// **'{account} stays {amount}'**
  String transactionStays(String account, String amount);

  /// No description provided for @transactionIncluded.
  ///
  /// In en, this message translates to:
  /// **'The balance of {account} is from {moment}. Transactions before that time are in it already and do not change it.'**
  String transactionIncluded(String account, String moment);

  /// No description provided for @planNote.
  ///
  /// In en, this message translates to:
  /// **'Changes here do not rewrite closed periods.'**
  String get planNote;

  /// No description provided for @planSaved.
  ///
  /// In en, this message translates to:
  /// **'The plan is saved'**
  String get planSaved;

  /// No description provided for @planUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'It may have been added already. Try again to find out: it will not be added twice.'**
  String get planUnconfirmed;

  /// No description provided for @planGone.
  ///
  /// In en, this message translates to:
  /// **'It is not in the plan any more'**
  String get planGone;

  /// No description provided for @planGoneText.
  ///
  /// In en, this message translates to:
  /// **'It or its account was deleted on another device.'**
  String get planGoneText;

  /// No description provided for @planDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete from the plan'**
  String get planDelete;

  /// No description provided for @planDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete from the plan?'**
  String get planDeleteTitle;

  /// No description provided for @planDeleteHint.
  ///
  /// In en, this message translates to:
  /// **'Closed periods keep it.'**
  String get planDeleteHint;

  /// No description provided for @planDeleted.
  ///
  /// In en, this message translates to:
  /// **'It is deleted from the plan'**
  String get planDeleted;

  /// No description provided for @planDeletedFrom.
  ///
  /// In en, this message translates to:
  /// **'Deleted from {date}'**
  String planDeletedFrom(String date);

  /// No description provided for @planDeletedFromText.
  ///
  /// In en, this message translates to:
  /// **'Until then it can still be changed.'**
  String get planDeletedFromText;

  /// No description provided for @planDeletedMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose a day before {date} in “From”.'**
  String planDeletedMissing(String date);

  /// No description provided for @planDeletedLater.
  ///
  /// In en, this message translates to:
  /// **'from {date}: deleted from the plan'**
  String planDeletedLater(String date);

  /// No description provided for @planHistory.
  ///
  /// In en, this message translates to:
  /// **'Plan history'**
  String get planHistory;

  /// No description provided for @planLastChange.
  ///
  /// In en, this message translates to:
  /// **'Last change on {date}'**
  String planLastChange(String date);

  /// No description provided for @planChangedFrom.
  ///
  /// In en, this message translates to:
  /// **'{day}, from {date}'**
  String planChangedFrom(String day, String date);

  /// No description provided for @planHistoryAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} added'**
  String planHistoryAdded(String name);

  /// No description provided for @planHistoryDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted'**
  String planHistoryDeleted(String name);

  /// No description provided for @planHistoryUndone.
  ///
  /// In en, this message translates to:
  /// **'{name}, undone'**
  String planHistoryUndone(String name);

  /// No description provided for @planReasonSaid.
  ///
  /// In en, this message translates to:
  /// **'“{reason}”'**
  String planReasonSaid(String reason);

  /// No description provided for @planUndoNote.
  ///
  /// In en, this message translates to:
  /// **'Undo is available until the next period begins.'**
  String get planUndoNote;

  /// No description provided for @planUndoOf.
  ///
  /// In en, this message translates to:
  /// **'Undo: {name}'**
  String planUndoOf(String name);

  /// No description provided for @planUndoTitle.
  ///
  /// In en, this message translates to:
  /// **'Undo the change?'**
  String get planUndoTitle;

  /// No description provided for @planUndoText.
  ///
  /// In en, this message translates to:
  /// **'The change and its undo stay in the history.'**
  String get planUndoText;

  /// No description provided for @planUndoAdded.
  ///
  /// In en, this message translates to:
  /// **'Added from {date} on. Undo takes it out of the plan.'**
  String planUndoAdded(String date);

  /// No description provided for @planUndoLater.
  ///
  /// In en, this message translates to:
  /// **'After the undo it is in the plan from {date} on.'**
  String planUndoLater(String date);

  /// No description provided for @planUndoReserve.
  ///
  /// In en, this message translates to:
  /// **'The reserve stays: it will be on {isPayouts, select, true{the payout account} other{the account}} {account}.'**
  String planUndoReserve(String isPayouts, String account);

  /// No description provided for @planUndoIncome.
  ///
  /// In en, this message translates to:
  /// **'Without it the payouts and the forecast are not counted'**
  String get planUndoIncome;

  /// No description provided for @planUndoIncomeText.
  ///
  /// In en, this message translates to:
  /// **'You can set it again in the Plan section.'**
  String get planUndoIncomeText;

  /// No description provided for @planUndoDeleted.
  ///
  /// In en, this message translates to:
  /// **'It will be in the plan again.'**
  String get planUndoDeleted;

  /// No description provided for @planUndoRunning.
  ///
  /// In en, this message translates to:
  /// **'Undoing'**
  String get planUndoRunning;

  /// No description provided for @planUndone.
  ///
  /// In en, this message translates to:
  /// **'The change is undone'**
  String get planUndone;

  /// No description provided for @planUndoGone.
  ///
  /// In en, this message translates to:
  /// **'This change cannot be undone any more'**
  String get planUndoGone;

  /// No description provided for @planUndoGoneText.
  ///
  /// In en, this message translates to:
  /// **'The plan has changed on another device, or a new period has begun.'**
  String get planUndoGoneText;

  /// No description provided for @planEffectMore.
  ///
  /// In en, this message translates to:
  /// **'{amount} more with each payout'**
  String planEffectMore(String amount);

  /// No description provided for @planEffectLess.
  ///
  /// In en, this message translates to:
  /// **'{amount} less with each payout'**
  String planEffectLess(String amount);

  /// No description provided for @planEffectShort.
  ///
  /// In en, this message translates to:
  /// **'If income is cautious, on {date} you are short by {now} instead of {was}.'**
  String planEffectShort(String date, String now, String was);

  /// No description provided for @planEffectMoves.
  ///
  /// In en, this message translates to:
  /// **'If income is cautious, the first shortfall moves from {from} to {to}.'**
  String planEffectMoves(String from, String to);

  /// No description provided for @planEffectNone.
  ///
  /// In en, this message translates to:
  /// **'There is no shortfall any more, even if income is cautious.'**
  String get planEffectNone;

  /// No description provided for @planEffectNew.
  ///
  /// In en, this message translates to:
  /// **'If income is cautious, you will be short by {amount} on {date}.'**
  String planEffectNew(String amount, String date);

  /// No description provided for @lineWhat.
  ///
  /// In en, this message translates to:
  /// **'medicine, repairs, help to others'**
  String get lineWhat;

  /// No description provided for @lineEachText.
  ///
  /// In en, this message translates to:
  /// **'for each period, the rest goes to the reserve'**
  String get lineEachText;

  /// No description provided for @lineOverstatedText.
  ///
  /// In en, this message translates to:
  /// **'Set an amount for people and the unexpected.'**
  String get lineOverstatedText;

  /// No description provided for @lineSetAmount.
  ///
  /// In en, this message translates to:
  /// **'Set the amount'**
  String get lineSetAmount;

  /// No description provided for @lineAccount.
  ///
  /// In en, this message translates to:
  /// **'Keep the reserve on'**
  String get lineAccount;

  /// No description provided for @lineAccountText.
  ///
  /// In en, this message translates to:
  /// **'What is left of the line at the end of a period stays there as a reserve.'**
  String get lineAccountText;

  /// No description provided for @lineNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Add an everyday account first: the reserve is kept on it.'**
  String get lineNoAccount;

  /// No description provided for @lineNoDataText.
  ///
  /// In en, this message translates to:
  /// **'At least 1 closed period with labelled expenses needed.'**
  String get lineNoDataText;

  /// No description provided for @eventsNone.
  ///
  /// In en, this message translates to:
  /// **'A holiday, insurance, gifts: what comes once a year.'**
  String get eventsNone;

  /// No description provided for @eventAdd.
  ///
  /// In en, this message translates to:
  /// **'Add an event'**
  String get eventAdd;

  /// No description provided for @eventNew.
  ///
  /// In en, this message translates to:
  /// **'New event'**
  String get eventNew;

  /// No description provided for @eventKind.
  ///
  /// In en, this message translates to:
  /// **'Yearly event'**
  String get eventKind;

  /// No description provided for @eventAddIt.
  ///
  /// In en, this message translates to:
  /// **'Add the event'**
  String get eventAddIt;

  /// No description provided for @eventAmount.
  ///
  /// In en, this message translates to:
  /// **'Expected amount'**
  String get eventAmount;

  /// No description provided for @eventOnDate.
  ///
  /// In en, this message translates to:
  /// **'A date'**
  String get eventOnDate;

  /// No description provided for @eventInMonth.
  ///
  /// In en, this message translates to:
  /// **'A month'**
  String get eventInMonth;

  /// No description provided for @eventDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get eventDate;

  /// No description provided for @eventDateMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the date of the event.'**
  String get eventDateMissing;

  /// No description provided for @eventMonthMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the month of the event.'**
  String get eventMonthMissing;

  /// No description provided for @eventMonthHint.
  ///
  /// In en, this message translates to:
  /// **'It is counted in the period that has the 1st of that month.'**
  String get eventMonthHint;

  /// No description provided for @eventThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'It is subtracted in this period, before the next payout.'**
  String get eventThisPeriod;

  /// No description provided for @eventFromPayout.
  ///
  /// In en, this message translates to:
  /// **'It is subtracted from the payout on {date}.'**
  String eventFromPayout(String date);

  /// No description provided for @eventRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get eventRepeat;

  /// No description provided for @eventEveryYear.
  ///
  /// In en, this message translates to:
  /// **'Every year'**
  String get eventEveryYear;

  /// No description provided for @eventOnce.
  ///
  /// In en, this message translates to:
  /// **'Only once'**
  String get eventOnce;

  /// No description provided for @eventEachYear.
  ///
  /// In en, this message translates to:
  /// **'{date}, every year'**
  String eventEachYear(String date);

  /// No description provided for @eventCountsFrom.
  ///
  /// In en, this message translates to:
  /// **'It counts from the event on {date}.'**
  String eventCountsFrom(String date);

  /// No description provided for @feedAfterPlan.
  ///
  /// In en, this message translates to:
  /// **'In everyday accounts, less the plan and the reserve'**
  String get feedAfterPlan;

  /// No description provided for @breakdownOn.
  ///
  /// In en, this message translates to:
  /// **'On {account}'**
  String breakdownOn(String account);

  /// No description provided for @breakdownSpentOf.
  ///
  /// In en, this message translates to:
  /// **'{day}, spent {spent} of {planned}'**
  String breakdownSpentOf(String day, String spent, String planned);

  /// No description provided for @breakdownSetAside.
  ///
  /// In en, this message translates to:
  /// **'set aside {done} of {planned}'**
  String breakdownSetAside(String done, String planned);

  /// No description provided for @breakdownLine.
  ///
  /// In en, this message translates to:
  /// **'{planned} for the period, spent {spent}'**
  String breakdownLine(String planned, String spent);

  /// No description provided for @reserveIn.
  ///
  /// In en, this message translates to:
  /// **'In the reserve'**
  String get reserveIn;

  /// No description provided for @reserveOn.
  ///
  /// In en, this message translates to:
  /// **'On {account}, not part of “can spend”'**
  String reserveOn(String account);

  /// No description provided for @reserveLine.
  ///
  /// In en, this message translates to:
  /// **'Line for each period'**
  String get reserveLine;

  /// No description provided for @reserveLeft.
  ///
  /// In en, this message translates to:
  /// **'Left in this period'**
  String get reserveLeft;

  /// No description provided for @reserveLineLater.
  ///
  /// In en, this message translates to:
  /// **'It counts from the next payout on.'**
  String get reserveLineLater;

  /// No description provided for @reserveExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses of this period'**
  String get reserveExpenses;

  /// No description provided for @reserveByLine.
  ///
  /// In en, this message translates to:
  /// **'from the line {amount}'**
  String reserveByLine(String amount);

  /// No description provided for @reserveByReserve.
  ///
  /// In en, this message translates to:
  /// **'from the reserve {amount}'**
  String reserveByReserve(String amount);

  /// No description provided for @reserveUncovered.
  ///
  /// In en, this message translates to:
  /// **'not covered {amount}'**
  String reserveUncovered(String amount);

  /// No description provided for @reserveEmpty.
  ///
  /// In en, this message translates to:
  /// **'It fills by itself'**
  String get reserveEmpty;

  /// No description provided for @reserveEmptyText.
  ///
  /// In en, this message translates to:
  /// **'When a period closes, the unspent part of “for people and the unexpected” comes here.'**
  String get reserveEmptyText;

  /// No description provided for @reserveChange.
  ///
  /// In en, this message translates to:
  /// **'Change the account'**
  String get reserveChange;

  /// No description provided for @reserveReplenish.
  ///
  /// In en, this message translates to:
  /// **'Rest of {from} – {to}'**
  String reserveReplenish(String from, String to);

  /// No description provided for @reserveReplenishOther.
  ///
  /// In en, this message translates to:
  /// **'Rest of a closed period'**
  String get reserveReplenishOther;

  /// No description provided for @reserveConsume.
  ///
  /// In en, this message translates to:
  /// **'Not covered by the line'**
  String get reserveConsume;

  /// No description provided for @reserveCorrection.
  ///
  /// In en, this message translates to:
  /// **'Correction of a closed period'**
  String get reserveCorrection;

  /// No description provided for @planUndoFrom.
  ///
  /// In en, this message translates to:
  /// **'From {date}'**
  String planUndoFrom(String date);

  /// No description provided for @savingsNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Savings pots and the cushion need a savings account'**
  String get savingsNoAccount;

  /// No description provided for @savingsNoAccountText.
  ///
  /// In en, this message translates to:
  /// **'The money for them is kept there, apart from what you spend every day.'**
  String get savingsNoAccountText;

  /// No description provided for @savingsCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create a savings account'**
  String get savingsCreateAccount;

  /// No description provided for @savingsNoPots.
  ///
  /// In en, this message translates to:
  /// **'No savings pots yet'**
  String get savingsNoPots;

  /// No description provided for @savingsNoPotsText.
  ///
  /// In en, this message translates to:
  /// **'Save for something by a date or as early as possible. The cushion is for what cannot be planned.'**
  String get savingsNoPotsText;

  /// No description provided for @savingsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a savings pot'**
  String get savingsAdd;

  /// No description provided for @savingsCushionSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up the emergency cushion'**
  String get savingsCushionSetUp;

  /// No description provided for @savingsCushion.
  ///
  /// In en, this message translates to:
  /// **'Emergency cushion'**
  String get savingsCushion;

  /// No description provided for @savingsTotal.
  ///
  /// In en, this message translates to:
  /// **'Set aside'**
  String get savingsTotal;

  /// No description provided for @savingsTotalOn.
  ///
  /// In en, this message translates to:
  /// **'{amount} on {account}'**
  String savingsTotalOn(String amount, String account);

  /// No description provided for @savingsOf.
  ///
  /// In en, this message translates to:
  /// **'of {size}'**
  String savingsOf(String size);

  /// No description provided for @savingsBuilding.
  ///
  /// In en, this message translates to:
  /// **'building'**
  String get savingsBuilding;

  /// No description provided for @savingsNotOnTrack.
  ///
  /// In en, this message translates to:
  /// **'not on track'**
  String get savingsNotOnTrack;

  /// No description provided for @savingsReached.
  ///
  /// In en, this message translates to:
  /// **'reached'**
  String get savingsReached;

  /// No description provided for @savingsDeadline.
  ///
  /// In en, this message translates to:
  /// **'deadline passed'**
  String get savingsDeadline;

  /// No description provided for @savingsFull.
  ///
  /// In en, this message translates to:
  /// **'full'**
  String get savingsFull;

  /// No description provided for @savingsRecovering.
  ///
  /// In en, this message translates to:
  /// **'recovering'**
  String get savingsRecovering;

  /// No description provided for @savingsThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'{amount} this period'**
  String savingsThisPeriod(String amount);

  /// No description provided for @savingsNotYet.
  ///
  /// In en, this message translates to:
  /// **'not set aside yet'**
  String get savingsNotYet;

  /// No description provided for @savingsDone.
  ///
  /// In en, this message translates to:
  /// **'set aside'**
  String get savingsDone;

  /// No description provided for @savingsLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} left to set aside'**
  String savingsLeft(String amount);

  /// No description provided for @savingsNeededBy.
  ///
  /// In en, this message translates to:
  /// **'Needed by {date}'**
  String savingsNeededBy(String date);

  /// No description provided for @savingsReachedOn.
  ///
  /// In en, this message translates to:
  /// **'Expected: {dates}'**
  String savingsReachedOn(String dates);

  /// No description provided for @savingsFullOn.
  ///
  /// In en, this message translates to:
  /// **'Expected full: {dates}'**
  String savingsFullOn(String dates);

  /// No description provided for @savingsDateBoth.
  ///
  /// In en, this message translates to:
  /// **'{date}, also if income is cautious'**
  String savingsDateBoth(String date);

  /// No description provided for @savingsDatesApart.
  ///
  /// In en, this message translates to:
  /// **'{usual}, if income is cautious {cautious}'**
  String savingsDatesApart(String usual, String cautious);

  /// No description provided for @savingsFar.
  ///
  /// In en, this message translates to:
  /// **'not earlier than in 12 payouts'**
  String get savingsFar;

  /// No description provided for @savingsOffline.
  ///
  /// In en, this message translates to:
  /// **'Savings can be changed only with a connection.'**
  String get savingsOffline;

  /// No description provided for @potByDate.
  ///
  /// In en, this message translates to:
  /// **'By {date}'**
  String potByDate(String date);

  /// No description provided for @potAsap.
  ///
  /// In en, this message translates to:
  /// **'As early as possible'**
  String get potAsap;

  /// No description provided for @potAccumulated.
  ///
  /// In en, this message translates to:
  /// **'Accumulated'**
  String get potAccumulated;

  /// No description provided for @potOnTrack.
  ///
  /// In en, this message translates to:
  /// **'On track for {date}'**
  String potOnTrack(String date);

  /// No description provided for @potNotOnTrack.
  ///
  /// In en, this message translates to:
  /// **'Not on track for {date}'**
  String potNotOnTrack(String date);

  /// No description provided for @potShortfall.
  ///
  /// In en, this message translates to:
  /// **'If income is cautious, {left} of the {date} payout is left for this pot, and it needs {amount}.'**
  String potShortfall(String left, String date, String amount);

  /// No description provided for @potNoPayout.
  ///
  /// In en, this message translates to:
  /// **'No payout comes before this date.'**
  String get potNoPayout;

  /// No description provided for @potMoveDate.
  ///
  /// In en, this message translates to:
  /// **'Move the date'**
  String get potMoveDate;

  /// No description provided for @potReduce.
  ///
  /// In en, this message translates to:
  /// **'Reduce the amount'**
  String get potReduce;

  /// No description provided for @potReached.
  ///
  /// In en, this message translates to:
  /// **'The savings pot is full'**
  String get potReached;

  /// No description provided for @potReachedText.
  ///
  /// In en, this message translates to:
  /// **'Contributions have stopped. The money waits for the purchase.'**
  String get potReachedText;

  /// No description provided for @potDeadline.
  ///
  /// In en, this message translates to:
  /// **'Deadline passed, {amount} of {size} reached'**
  String potDeadline(String amount, String size);

  /// No description provided for @potDeadlineText.
  ///
  /// In en, this message translates to:
  /// **'Contributions are 0 until you choose what to do next.'**
  String get potDeadlineText;

  /// No description provided for @potNewDate.
  ///
  /// In en, this message translates to:
  /// **'Set a new date'**
  String get potNewDate;

  /// No description provided for @potGoOn.
  ///
  /// In en, this message translates to:
  /// **'Continue as early as possible'**
  String get potGoOn;

  /// No description provided for @cushionFull.
  ///
  /// In en, this message translates to:
  /// **'The cushion is full'**
  String get cushionFull;

  /// No description provided for @cushionFullText.
  ///
  /// In en, this message translates to:
  /// **'Contributions continue, it grows without a limit.'**
  String get cushionFullText;

  /// No description provided for @potPeriod.
  ///
  /// In en, this message translates to:
  /// **'This period'**
  String get potPeriod;

  /// No description provided for @potPeriodState.
  ///
  /// In en, this message translates to:
  /// **'{amount}, {state}'**
  String potPeriodState(String amount, String state);

  /// No description provided for @potStartsLater.
  ///
  /// In en, this message translates to:
  /// **'from the next payout on'**
  String get potStartsLater;

  /// No description provided for @potPayoutsLeft.
  ///
  /// In en, this message translates to:
  /// **'Payouts left'**
  String get potPayoutsLeft;

  /// No description provided for @potReachedOn.
  ///
  /// In en, this message translates to:
  /// **'Expected'**
  String get potReachedOn;

  /// No description provided for @cushionFullOn.
  ///
  /// In en, this message translates to:
  /// **'Expected full'**
  String get cushionFullOn;

  /// No description provided for @potRecord.
  ///
  /// In en, this message translates to:
  /// **'Record the transfer'**
  String get potRecord;

  /// No description provided for @potRecordHint.
  ///
  /// In en, this message translates to:
  /// **'First move the money in your bank, then record it here.'**
  String get potRecordHint;

  /// No description provided for @potEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get potEdit;

  /// No description provided for @potGone.
  ///
  /// In en, this message translates to:
  /// **'This savings pot is not in the plan any more'**
  String get potGone;

  /// No description provided for @potHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing has been set aside yet.'**
  String get potHistoryEmpty;

  /// No description provided for @potTransferFrom.
  ///
  /// In en, this message translates to:
  /// **'Transfer from {account}'**
  String potTransferFrom(String account);

  /// No description provided for @potTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get potTransfer;

  /// No description provided for @potOpeningAmount.
  ///
  /// In en, this message translates to:
  /// **'Opening amount'**
  String get potOpeningAmount;

  /// No description provided for @potChangeSplit.
  ///
  /// In en, this message translates to:
  /// **'Change where it goes'**
  String get potChangeSplit;

  /// No description provided for @potChangeSplitOf.
  ///
  /// In en, this message translates to:
  /// **'Change where it goes, {date}'**
  String potChangeSplitOf(String date);

  /// No description provided for @potNew.
  ///
  /// In en, this message translates to:
  /// **'New savings pot'**
  String get potNew;

  /// No description provided for @potEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit the savings pot'**
  String get potEditTitle;

  /// No description provided for @cushionEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit the cushion'**
  String get cushionEditTitle;

  /// No description provided for @potAmount.
  ///
  /// In en, this message translates to:
  /// **'How much you need'**
  String get potAmount;

  /// No description provided for @potKind.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get potKind;

  /// No description provided for @potKindDate.
  ///
  /// In en, this message translates to:
  /// **'By a date'**
  String get potKindDate;

  /// No description provided for @potDate.
  ///
  /// In en, this message translates to:
  /// **'Needed by'**
  String get potDate;

  /// No description provided for @potDateMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the date.'**
  String get potDateMissing;

  /// No description provided for @potDatePassed.
  ///
  /// In en, this message translates to:
  /// **'This date has passed. Choose a date in the future.'**
  String get potDatePassed;

  /// No description provided for @potEach.
  ///
  /// In en, this message translates to:
  /// **'With each payout'**
  String get potEach;

  /// No description provided for @potEachMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter what to set aside with each payout.'**
  String get potEachMissing;

  /// No description provided for @potOpening.
  ///
  /// In en, this message translates to:
  /// **'Set aside already'**
  String get potOpening;

  /// No description provided for @potOpeningHint.
  ///
  /// In en, this message translates to:
  /// **'What is on this account for it now. It does not change “can spend”. To correct it, delete and add again: that is possible until there is a change, a transfer or a new period.'**
  String get potOpeningHint;

  /// No description provided for @potOpeningRefused.
  ///
  /// In en, this message translates to:
  /// **'There is not that much free money on this account.'**
  String get potOpeningRefused;

  /// No description provided for @potAddIt.
  ///
  /// In en, this message translates to:
  /// **'Add the savings pot'**
  String get potAddIt;

  /// No description provided for @cushionWhat.
  ///
  /// In en, this message translates to:
  /// **'For what cannot be planned'**
  String get cushionWhat;

  /// No description provided for @cushionSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get cushionSize;

  /// No description provided for @cushionSave.
  ///
  /// In en, this message translates to:
  /// **'Save the cushion'**
  String get cushionSave;

  /// No description provided for @cushionHint.
  ///
  /// In en, this message translates to:
  /// **'Three periods of your plan are {amount}'**
  String cushionHint(String amount);

  /// No description provided for @cushionHintText.
  ///
  /// In en, this message translates to:
  /// **'Mandatory payments, everyday spending, people and the unexpected.'**
  String get cushionHintText;

  /// No description provided for @cushionUse.
  ///
  /// In en, this message translates to:
  /// **'Use it as the size'**
  String get cushionUse;

  /// No description provided for @cushionEachHint.
  ///
  /// In en, this message translates to:
  /// **'It continues after the cushion is full.'**
  String get cushionEachHint;

  /// No description provided for @potEffect.
  ///
  /// In en, this message translates to:
  /// **'{amount} with each payout'**
  String potEffect(String amount);

  /// No description provided for @potEffectWas.
  ///
  /// In en, this message translates to:
  /// **'{amount} with each payout instead of {was}'**
  String potEffectWas(String amount, String was);

  /// No description provided for @potEffectNow.
  ///
  /// In en, this message translates to:
  /// **'The first contribution is subtracted from “can spend” now.'**
  String get potEffectNow;

  /// No description provided for @potEffectLater.
  ///
  /// In en, this message translates to:
  /// **'The first contribution comes from the next payout.'**
  String get potEffectLater;

  /// No description provided for @potEffectReached.
  ///
  /// In en, this message translates to:
  /// **'Expected: {date}'**
  String potEffectReached(String date);

  /// No description provided for @cushionEffectFull.
  ///
  /// In en, this message translates to:
  /// **'Expected full: {date}'**
  String cushionEffectFull(String date);

  /// No description provided for @potEffectIf.
  ///
  /// In en, this message translates to:
  /// **'If every payout has enough for it.'**
  String get potEffectIf;

  /// No description provided for @splitTitle.
  ///
  /// In en, this message translates to:
  /// **'Where does it go?'**
  String get splitTitle;

  /// No description provided for @splitTo.
  ///
  /// In en, this message translates to:
  /// **'Transfer to {account}'**
  String splitTo(String account);

  /// No description provided for @splitToAlone.
  ///
  /// In en, this message translates to:
  /// **'To {account}'**
  String splitToAlone(String account);

  /// No description provided for @splitMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved to savings'**
  String get splitMoved;

  /// No description provided for @splitAside.
  ///
  /// In en, this message translates to:
  /// **'Set aside'**
  String get splitAside;

  /// No description provided for @splitFrom.
  ///
  /// In en, this message translates to:
  /// **'From {account}, {date}'**
  String splitFrom(String account, String date);

  /// No description provided for @splitNotYet.
  ///
  /// In en, this message translates to:
  /// **'{amount} not set aside yet'**
  String splitNotYet(String amount);

  /// No description provided for @splitLeft.
  ///
  /// In en, this message translates to:
  /// **'Left to share out'**
  String get splitLeft;

  /// No description provided for @splitMissing.
  ///
  /// In en, this message translates to:
  /// **'Share out {amount} more.'**
  String splitMissing(String amount);

  /// No description provided for @splitOver.
  ///
  /// In en, this message translates to:
  /// **'It is {amount} more than there is.'**
  String splitOver(String amount);

  /// No description provided for @splitPlain.
  ///
  /// In en, this message translates to:
  /// **'Just a transfer, not for savings'**
  String get splitPlain;

  /// No description provided for @splitSaved.
  ///
  /// In en, this message translates to:
  /// **'The transfer is saved'**
  String get splitSaved;

  /// No description provided for @splitSavedAlone.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get splitSavedAlone;

  /// No description provided for @splitUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'It may have been saved already. Try again to find out: it will not be saved twice.'**
  String get splitUnconfirmed;

  /// No description provided for @entryTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get entryTransfer;

  /// No description provided for @entryFrom.
  ///
  /// In en, this message translates to:
  /// **'From account'**
  String get entryFrom;

  /// No description provided for @entryTo.
  ///
  /// In en, this message translates to:
  /// **'To account'**
  String get entryTo;

  /// No description provided for @entryTransferSave.
  ///
  /// In en, this message translates to:
  /// **'Save the transfer'**
  String get entryTransferSave;

  /// No description provided for @entrySameAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose two different accounts.'**
  String get entrySameAccount;

  /// No description provided for @entryOneAccount.
  ///
  /// In en, this message translates to:
  /// **'Add another account first: a transfer needs two.'**
  String get entryOneAccount;

  /// No description provided for @entryTransferNote.
  ///
  /// In en, this message translates to:
  /// **'Vektor does not move money: record what you have moved in your bank.'**
  String get entryTransferNote;

  /// No description provided for @entryTransferOnline.
  ///
  /// In en, this message translates to:
  /// **'A transfer needs a connection.'**
  String get entryTransferOnline;

  /// No description provided for @feedNotYet.
  ///
  /// In en, this message translates to:
  /// **'{name}: not set aside yet'**
  String feedNotYet(String name);

  /// No description provided for @feedNotOnTrack.
  ///
  /// In en, this message translates to:
  /// **'{name}: not on track'**
  String feedNotOnTrack(String name);

  /// No description provided for @feedOpenPot.
  ///
  /// In en, this message translates to:
  /// **'Open the savings pot'**
  String get feedOpenPot;

  /// No description provided for @feedAboveBalance.
  ///
  /// In en, this message translates to:
  /// **'Set aside more than is in the account: {amount}'**
  String feedAboveBalance(String amount);

  /// No description provided for @feedAboveBalanceText.
  ///
  /// In en, this message translates to:
  /// **'{account}: enter its balance, or record a transfer to it. If the money was spent from a savings pot, record the purchase in that pot.'**
  String feedAboveBalanceText(String account);

  /// No description provided for @payoutGoalReached.
  ///
  /// In en, this message translates to:
  /// **'{name}: reached'**
  String payoutGoalReached(String name);

  /// No description provided for @payoutCushionFull.
  ///
  /// In en, this message translates to:
  /// **'Cushion full'**
  String get payoutCushionFull;

  /// No description provided for @payoutAccumulated.
  ///
  /// In en, this message translates to:
  /// **'{amount} after this payout'**
  String payoutAccumulated(String amount);

  /// No description provided for @transactionToSavings.
  ///
  /// In en, this message translates to:
  /// **'set aside'**
  String get transactionToSavings;

  /// No description provided for @planUndoHasMoney.
  ///
  /// In en, this message translates to:
  /// **'The plan has changed on another device, a new period has begun, or there is money in it already.'**
  String get planUndoHasMoney;

  /// No description provided for @savingsUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Savings pot'**
  String get savingsUnnamed;

  /// No description provided for @originAsk.
  ///
  /// In en, this message translates to:
  /// **'Where is the money from?'**
  String get originAsk;

  /// No description provided for @originOwn.
  ///
  /// In en, this message translates to:
  /// **'A transfer from my own account'**
  String get originOwn;

  /// No description provided for @originOwnHint.
  ///
  /// In en, this message translates to:
  /// **'It counts as a contribution of this period.'**
  String get originOwnHint;

  /// No description provided for @originOutside.
  ///
  /// In en, this message translates to:
  /// **'Money from outside'**
  String get originOutside;

  /// No description provided for @originOutsideHint.
  ///
  /// In en, this message translates to:
  /// **'It does not replace the contribution from the payout: that one stays until the goal is reached.'**
  String get originOutsideHint;

  /// No description provided for @originMissing.
  ///
  /// In en, this message translates to:
  /// **'Say where the money is from.'**
  String get originMissing;

  /// No description provided for @originRow.
  ///
  /// In en, this message translates to:
  /// **'Money from'**
  String get originRow;

  /// No description provided for @originUnsaid.
  ///
  /// In en, this message translates to:
  /// **'not said'**
  String get originUnsaid;

  /// No description provided for @originRowOwn.
  ///
  /// In en, this message translates to:
  /// **'my own account'**
  String get originRowOwn;

  /// No description provided for @originRowOutside.
  ///
  /// In en, this message translates to:
  /// **'outside'**
  String get originRowOutside;

  /// No description provided for @originSay.
  ///
  /// In en, this message translates to:
  /// **'Say it'**
  String get originSay;

  /// No description provided for @originChange.
  ///
  /// In en, this message translates to:
  /// **'Change the source'**
  String get originChange;

  /// No description provided for @reviewDoneSetAside.
  ///
  /// In en, this message translates to:
  /// **'{amount}: set aside, {name}'**
  String reviewDoneSetAside(String amount, String name);

  /// No description provided for @transactionOutside.
  ///
  /// In en, this message translates to:
  /// **'money from outside'**
  String get transactionOutside;

  /// No description provided for @transactionToSavingsOwn.
  ///
  /// In en, this message translates to:
  /// **'set aside, from my own account'**
  String get transactionToSavingsOwn;

  /// No description provided for @transactionToSavingsOutside.
  ///
  /// In en, this message translates to:
  /// **'set aside, money from outside'**
  String get transactionToSavingsOutside;

  /// No description provided for @splitOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the transaction'**
  String get splitOpen;

  /// No description provided for @planPotBy.
  ///
  /// In en, this message translates to:
  /// **'by {date}'**
  String planPotBy(String date);

  /// No description provided for @planPotAsap.
  ///
  /// In en, this message translates to:
  /// **'as early as possible, {amount} with each payout'**
  String planPotAsap(String amount);

  /// No description provided for @potReachedNew.
  ///
  /// In en, this message translates to:
  /// **'No contributions are needed.'**
  String get potReachedNew;

  /// No description provided for @potDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the savings pot'**
  String get potDelete;

  /// No description provided for @cushionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the cushion'**
  String get cushionDelete;

  /// No description provided for @potOpeningFix.
  ///
  /// In en, this message translates to:
  /// **'To correct the opening amount, delete this and add it again. That is possible until there is a change, a transfer or a new period.'**
  String get potOpeningFix;

  /// No description provided for @potLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'It may have been added already'**
  String get potLeaveWarning;

  /// No description provided for @transferLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The transfer may have been saved already'**
  String get transferLeaveWarning;

  /// No description provided for @transferLeaveWarningText.
  ///
  /// In en, this message translates to:
  /// **'Check the history of the account when there is a connection.'**
  String get transferLeaveWarningText;

  /// No description provided for @potDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the savings pot?'**
  String get potDeleteTitle;

  /// No description provided for @cushionDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the cushion?'**
  String get cushionDeleteTitle;

  /// No description provided for @potDeleteText.
  ///
  /// In en, this message translates to:
  /// **'It goes from the plan. This stays in the plan history.'**
  String get potDeleteText;

  /// No description provided for @potDeleteMoney.
  ///
  /// In en, this message translates to:
  /// **'{amount} stays on the account and is not set aside any more.'**
  String potDeleteMoney(String amount);

  /// No description provided for @potDeleted.
  ///
  /// In en, this message translates to:
  /// **'The savings pot is deleted'**
  String get potDeleted;

  /// No description provided for @cushionDeleted.
  ///
  /// In en, this message translates to:
  /// **'The cushion is deleted'**
  String get cushionDeleted;

  /// No description provided for @potDeleteChanged.
  ///
  /// In en, this message translates to:
  /// **'To delete this, first undo its changes in the plan history.'**
  String get potDeleteChanged;

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'Transfer rules'**
  String get rules;

  /// No description provided for @rulesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No rules yet} =1{1 rule} other{{count} rules}}'**
  String rulesCount(int count);

  /// No description provided for @rulesNote.
  ///
  /// In en, this message translates to:
  /// **'A new transfer with exactly this amount is set aside without questions.'**
  String get rulesNote;

  /// No description provided for @rulesEmptyText.
  ///
  /// In en, this message translates to:
  /// **'If you always move the same amount to savings, a rule sets it aside without a review.'**
  String get rulesEmptyText;

  /// No description provided for @ruleAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a rule'**
  String get ruleAdd;

  /// No description provided for @ruleSpoken.
  ///
  /// In en, this message translates to:
  /// **'{amount} for {name}'**
  String ruleSpoken(String amount, String name);

  /// No description provided for @ruleRoute.
  ///
  /// In en, this message translates to:
  /// **'From {from} to {to}'**
  String ruleRoute(String from, String to);

  /// No description provided for @ruleRouteAny.
  ///
  /// In en, this message translates to:
  /// **'From any account to {to}'**
  String ruleRouteAny(String to);

  /// No description provided for @ruleNew.
  ///
  /// In en, this message translates to:
  /// **'New rule'**
  String get ruleNew;

  /// No description provided for @ruleTitle.
  ///
  /// In en, this message translates to:
  /// **'Rule'**
  String get ruleTitle;

  /// No description provided for @ruleAmount.
  ///
  /// In en, this message translates to:
  /// **'Exact amount'**
  String get ruleAmount;

  /// No description provided for @ruleAmountMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount.'**
  String get ruleAmountMissing;

  /// No description provided for @ruleFrom.
  ///
  /// In en, this message translates to:
  /// **'From account, if you like'**
  String get ruleFrom;

  /// No description provided for @ruleAnyAccount.
  ///
  /// In en, this message translates to:
  /// **'Any account'**
  String get ruleAnyAccount;

  /// No description provided for @ruleFor.
  ///
  /// In en, this message translates to:
  /// **'Set aside for'**
  String get ruleFor;

  /// No description provided for @ruleTargetMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose what to set it aside for.'**
  String get ruleTargetMissing;

  /// No description provided for @ruleNoPots.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to save for on this account yet.'**
  String get ruleNoPots;

  /// No description provided for @ruleOnlyNew.
  ///
  /// In en, this message translates to:
  /// **'The rule works only for new transactions. What is recorded already does not change.'**
  String get ruleOnlyNew;

  /// No description provided for @ruleTaken.
  ///
  /// In en, this message translates to:
  /// **'There is a rule with this amount and these accounts already, for {name}.'**
  String ruleTaken(String name);

  /// No description provided for @ruleSimilar.
  ///
  /// In en, this message translates to:
  /// **'There is a similar rule'**
  String get ruleSimilar;

  /// No description provided for @ruleSimilarText.
  ///
  /// In en, this message translates to:
  /// **'{route}, for {name}. When both fit, the rule that names the account the money leaves works.'**
  String ruleSimilarText(String route, String name);

  /// No description provided for @ruleSaved.
  ///
  /// In en, this message translates to:
  /// **'The rule is saved'**
  String get ruleSaved;

  /// No description provided for @ruleLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The rule may have been added already'**
  String get ruleLeaveWarning;

  /// No description provided for @ruleIdle.
  ///
  /// In en, this message translates to:
  /// **'This rule does nothing'**
  String get ruleIdle;

  /// No description provided for @ruleIdleTarget.
  ///
  /// In en, this message translates to:
  /// **'What it sets aside for was deleted or is on another account now.'**
  String get ruleIdleTarget;

  /// No description provided for @ruleIdleAccount.
  ///
  /// In en, this message translates to:
  /// **'Its account was deleted or is in the archive.'**
  String get ruleIdleAccount;

  /// No description provided for @ruleChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get ruleChange;

  /// No description provided for @ruleDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the rule'**
  String get ruleDelete;

  /// No description provided for @ruleDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the rule?'**
  String get ruleDeleteTitle;

  /// No description provided for @ruleDeleteText.
  ///
  /// In en, this message translates to:
  /// **'What it has set aside stays. New transfers will not be set aside by it.'**
  String get ruleDeleteText;

  /// No description provided for @ruleDeleted.
  ///
  /// In en, this message translates to:
  /// **'The rule is deleted'**
  String get ruleDeleted;

  /// No description provided for @ruleGone.
  ///
  /// In en, this message translates to:
  /// **'The rule cannot be saved'**
  String get ruleGone;

  /// No description provided for @ruleGoneText.
  ///
  /// In en, this message translates to:
  /// **'The rule, its account or what it sets aside for was deleted on another device.'**
  String get ruleGoneText;

  /// No description provided for @byRule.
  ///
  /// In en, this message translates to:
  /// **'Set aside by rule'**
  String get byRule;

  /// No description provided for @byRuleUndo.
  ///
  /// In en, this message translates to:
  /// **'Cancel assignment'**
  String get byRuleUndo;

  /// No description provided for @byRuleUndoOf.
  ///
  /// In en, this message translates to:
  /// **'Cancel assignment: {rule}'**
  String byRuleUndoOf(String rule);

  /// No description provided for @byRuleUndone.
  ///
  /// In en, this message translates to:
  /// **'{amount} is not set aside any more'**
  String byRuleUndone(String amount);

  /// No description provided for @byRuleNowReview.
  ///
  /// In en, this message translates to:
  /// **'Say in \"Review\" what it was.'**
  String get byRuleNowReview;

  /// No description provided for @byRuleNowTransfer.
  ///
  /// In en, this message translates to:
  /// **'It is just a transfer between your accounts now, nothing is spent.'**
  String get byRuleNowTransfer;

  /// No description provided for @byRuleNowSpent.
  ///
  /// In en, this message translates to:
  /// **'It counts as an everyday expense now.'**
  String get byRuleNowSpent;

  /// No description provided for @byRuleNowCame.
  ///
  /// In en, this message translates to:
  /// **'It counts as everyday income now.'**
  String get byRuleNowCame;

  /// No description provided for @transferDeleteRule.
  ///
  /// In en, this message translates to:
  /// **'A transfer rule fits this amount'**
  String get transferDeleteRule;

  /// No description provided for @transferDeleteRuleText.
  ///
  /// In en, this message translates to:
  /// **'When you add them again, leave the expense as \"Everyday\". Otherwise the rule joins them again.'**
  String get transferDeleteRuleText;

  /// No description provided for @transferDeleteRuleOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the rules'**
  String get transferDeleteRuleOpen;

  /// No description provided for @accountInUseRules.
  ///
  /// In en, this message translates to:
  /// **'First delete these transfer rules in \"Savings\": {rules}.'**
  String accountInUseRules(String rules);

  /// No description provided for @accountInUseRule.
  ///
  /// In en, this message translates to:
  /// **'{amount} for {name}'**
  String accountInUseRule(String amount, String name);

  /// No description provided for @priorities.
  ///
  /// In en, this message translates to:
  /// **'Order of priorities'**
  String get priorities;

  /// No description provided for @prioritiesText.
  ///
  /// In en, this message translates to:
  /// **'What is cut last when a payout is short'**
  String get prioritiesText;

  /// No description provided for @prioritiesNote.
  ///
  /// In en, this message translates to:
  /// **'Drag a line or use the arrows.'**
  String get prioritiesNote;

  /// No description provided for @priorityUp.
  ///
  /// In en, this message translates to:
  /// **'Move {name} up'**
  String priorityUp(String name);

  /// No description provided for @priorityDown.
  ///
  /// In en, this message translates to:
  /// **'Move {name} down'**
  String priorityDown(String name);

  /// No description provided for @priorityPlace.
  ///
  /// In en, this message translates to:
  /// **'{name}: place {place} of {count}'**
  String priorityPlace(String name, int place, int count);

  /// No description provided for @priorityByDate.
  ///
  /// In en, this message translates to:
  /// **'by date'**
  String get priorityByDate;

  /// No description provided for @prioritiesSave.
  ///
  /// In en, this message translates to:
  /// **'Save the order'**
  String get prioritiesSave;

  /// No description provided for @prioritiesSaved.
  ///
  /// In en, this message translates to:
  /// **'The order is saved'**
  String get prioritiesSaved;

  /// No description provided for @prioritiesChanged.
  ///
  /// In en, this message translates to:
  /// **'The order was changed on another device'**
  String get prioritiesChanged;

  /// No description provided for @prioritiesTheirs.
  ///
  /// In en, this message translates to:
  /// **'Take that order'**
  String get prioritiesTheirs;

  /// No description provided for @prioritiesMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get prioritiesMine;

  /// No description provided for @prioritiesChoose.
  ///
  /// In en, this message translates to:
  /// **'First choose which order stays.'**
  String get prioritiesChoose;

  /// No description provided for @prioritiesRace.
  ///
  /// In en, this message translates to:
  /// **'Another device has just saved an order. It will be here in a moment.'**
  String get prioritiesRace;

  /// No description provided for @ruleAmountTaken.
  ///
  /// In en, this message translates to:
  /// **'Another rule has this amount and these accounts already.'**
  String get ruleAmountTaken;

  /// No description provided for @payoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm the payout'**
  String get payoutConfirm;

  /// No description provided for @payoutReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get payoutReceived;

  /// No description provided for @payoutExpected.
  ///
  /// In en, this message translates to:
  /// **'Expected {amount}'**
  String payoutExpected(String amount);

  /// No description provided for @payoutInflow.
  ///
  /// In en, this message translates to:
  /// **'Which transaction it is'**
  String get payoutInflow;

  /// No description provided for @payoutInflowNone.
  ///
  /// In en, this message translates to:
  /// **'No income that fits is recorded yet. You can confirm without it. The balance changes only when the income itself is recorded.'**
  String get payoutInflowNone;

  /// No description provided for @payoutInflowNotChosen.
  ///
  /// In en, this message translates to:
  /// **'Choose the transaction if it is already in the records. You can confirm without it too.'**
  String get payoutInflowNotChosen;

  /// No description provided for @payoutInflowDiffers.
  ///
  /// In en, this message translates to:
  /// **'The amount of this transaction is different. The balance follows the transaction.'**
  String get payoutInflowDiffers;

  /// No description provided for @payoutInflowRemove.
  ///
  /// In en, this message translates to:
  /// **'It is not this one'**
  String get payoutInflowRemove;

  /// No description provided for @payoutArrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived on'**
  String get payoutArrived;

  /// No description provided for @payoutArrivedHint.
  ///
  /// In en, this message translates to:
  /// **'The new period begins on this day.'**
  String get payoutArrivedHint;

  /// No description provided for @payoutArrivedFuture.
  ///
  /// In en, this message translates to:
  /// **'This day has not come yet.'**
  String get payoutArrivedFuture;

  /// No description provided for @payoutArrivedMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose today or an earlier day.'**
  String get payoutArrivedMissing;

  /// No description provided for @payoutNone.
  ///
  /// In en, this message translates to:
  /// **'There will be no payout'**
  String get payoutNone;

  /// No description provided for @payoutNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'The payout is recorded as 0'**
  String get payoutNoneTitle;

  /// No description provided for @payoutNoneText.
  ///
  /// In en, this message translates to:
  /// **'This period closes, and the new one begins on {date}. If the money comes later, the app asks whether it is this payout.'**
  String payoutNoneText(String date);

  /// No description provided for @payoutNoneContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue without a payout'**
  String get payoutNoneContinue;

  /// No description provided for @payoutNoneBack.
  ///
  /// In en, this message translates to:
  /// **'The money has come'**
  String get payoutNoneBack;

  /// No description provided for @payoutDays.
  ///
  /// In en, this message translates to:
  /// **'{from} – {to}'**
  String payoutDays(String from, String to);

  /// No description provided for @payoutClose.
  ///
  /// In en, this message translates to:
  /// **'Close the period'**
  String get payoutClose;

  /// No description provided for @payoutCloseNote.
  ///
  /// In en, this message translates to:
  /// **'What you leave without an answer stays “not marked” and is not carried over.'**
  String get payoutCloseNote;

  /// No description provided for @payoutMarkOutside.
  ///
  /// In en, this message translates to:
  /// **'Paid outside the records'**
  String get payoutMarkOutside;

  /// No description provided for @payoutMarkHappened.
  ///
  /// In en, this message translates to:
  /// **'Happened outside the records'**
  String get payoutMarkHappened;

  /// No description provided for @payoutMarkSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get payoutMarkSkipped;

  /// No description provided for @payoutMarkCarried.
  ///
  /// In en, this message translates to:
  /// **'Carry over to the new period'**
  String get payoutMarkCarried;

  /// No description provided for @payoutTransferDone.
  ///
  /// In en, this message translates to:
  /// **'The transfer happened: enter it'**
  String get payoutTransferDone;

  /// No description provided for @payoutTransferHint.
  ///
  /// In en, this message translates to:
  /// **'The transfer is recorded with a day before {date}.'**
  String payoutTransferHint(String date);

  /// No description provided for @payoutCatchUp.
  ///
  /// In en, this message translates to:
  /// **'The next contributions catch up by themselves.'**
  String get payoutCatchUp;

  /// No description provided for @payoutNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set aside'**
  String get payoutNotSet;

  /// No description provided for @payoutNotSetBy.
  ///
  /// In en, this message translates to:
  /// **'Not set aside, by {date}'**
  String payoutNotSetBy(String date);

  /// No description provided for @payoutToReserve.
  ///
  /// In en, this message translates to:
  /// **'{amount} will go to the reserve'**
  String payoutToReserve(String amount);

  /// No description provided for @payoutToReserveText.
  ///
  /// In en, this message translates to:
  /// **'The unspent part of “for people and the unexpected”.'**
  String get payoutToReserveText;

  /// No description provided for @payoutAllMarked.
  ///
  /// In en, this message translates to:
  /// **'Everything is marked'**
  String get payoutAllMarked;

  /// No description provided for @payoutAllMarkedText.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to decide about this period.'**
  String get payoutAllMarkedText;

  /// No description provided for @payoutListChanged.
  ///
  /// In en, this message translates to:
  /// **'The list has changed'**
  String get payoutListChanged;

  /// No description provided for @payoutListChangedText.
  ///
  /// In en, this message translates to:
  /// **'Something was marked meanwhile, nothing is confirmed yet. Your other answers are kept: check them and continue.'**
  String get payoutListChangedText;

  /// No description provided for @payoutShareOut.
  ///
  /// In en, this message translates to:
  /// **'Share out the payout'**
  String get payoutShareOut;

  /// No description provided for @payoutPeriodFrom.
  ///
  /// In en, this message translates to:
  /// **'Period from {date}'**
  String payoutPeriodFrom(String date);

  /// No description provided for @payoutYouReceived.
  ///
  /// In en, this message translates to:
  /// **'You received'**
  String get payoutYouReceived;

  /// No description provided for @payoutFits.
  ///
  /// In en, this message translates to:
  /// **'Everything fits'**
  String get payoutFits;

  /// No description provided for @payoutFitsText.
  ///
  /// In en, this message translates to:
  /// **'The payout covers the whole plan of the period.'**
  String get payoutFitsText;

  /// No description provided for @payoutPlanNeeds.
  ///
  /// In en, this message translates to:
  /// **'The plan needs {amount}.'**
  String payoutPlanNeeds(String amount);

  /// No description provided for @payoutCutText.
  ///
  /// In en, this message translates to:
  /// **'Some amounts can be less this time, from the end of your priorities. The plan itself does not change.'**
  String get payoutCutText;

  /// No description provided for @payoutNoCutText.
  ///
  /// In en, this message translates to:
  /// **'There is nothing here to cut. The app does not cut payments: you can change their amounts under “Mandatory payments”.'**
  String get payoutNoCutText;

  /// No description provided for @payoutStillShort.
  ///
  /// In en, this message translates to:
  /// **'Even with these, {amount} is missing. The app does not cut payments: you can change their amounts under “Mandatory payments”.'**
  String payoutStillShort(String amount);

  /// No description provided for @payoutOffered.
  ///
  /// In en, this message translates to:
  /// **'can be {amount}'**
  String payoutOffered(String amount);

  /// No description provided for @payoutLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} not allocated'**
  String payoutLeft(String amount);

  /// No description provided for @payoutLeftText.
  ///
  /// In en, this message translates to:
  /// **'It is part of “can spend”. You can also set it aside, for this period only.'**
  String get payoutLeftText;

  /// No description provided for @payoutPart.
  ///
  /// In en, this message translates to:
  /// **'Set aside only a part'**
  String get payoutPart;

  /// No description provided for @payoutWhole.
  ///
  /// In en, this message translates to:
  /// **'Set aside all of it'**
  String get payoutWhole;

  /// No description provided for @payoutPartAmount.
  ///
  /// In en, this message translates to:
  /// **'How much to set aside'**
  String get payoutPartAmount;

  /// No description provided for @payoutPartHint.
  ///
  /// In en, this message translates to:
  /// **'At most {amount}.'**
  String payoutPartHint(String amount);

  /// No description provided for @payoutPartMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter how much to set aside.'**
  String get payoutPartMissing;

  /// No description provided for @payoutAddConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add {amount} to “{name}” and confirm'**
  String payoutAddConfirm(String amount, String name);

  /// No description provided for @payoutLeaveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Leave it to spend and confirm'**
  String get payoutLeaveConfirm;

  /// No description provided for @payoutCutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Accept the cuts and confirm'**
  String get payoutCutConfirm;

  /// No description provided for @payoutNoCuts.
  ///
  /// In en, this message translates to:
  /// **'Confirm without cuts'**
  String get payoutNoCuts;

  /// No description provided for @payoutEditHint.
  ///
  /// In en, this message translates to:
  /// **'Tap an amount to change it for this period only.'**
  String get payoutEditHint;

  /// No description provided for @payoutItemOnly.
  ///
  /// In en, this message translates to:
  /// **'Only for this period, the plan does not change'**
  String get payoutItemOnly;

  /// No description provided for @payoutItemUse.
  ///
  /// In en, this message translates to:
  /// **'Use this amount'**
  String get payoutItemUse;

  /// No description provided for @payoutItemMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount, 0 is fine.'**
  String get payoutItemMissing;

  /// No description provided for @payoutItemPlanned.
  ///
  /// In en, this message translates to:
  /// **'As in the plan: {amount}'**
  String payoutItemPlanned(String amount);

  /// No description provided for @payoutItemPlannedHint.
  ///
  /// In en, this message translates to:
  /// **'{amount} in the plan'**
  String payoutItemPlannedHint(String amount);

  /// No description provided for @payoutNoForecast.
  ///
  /// In en, this message translates to:
  /// **'The new plan is counted after you confirm'**
  String get payoutNoForecast;

  /// No description provided for @payoutNoForecastText.
  ///
  /// In en, this message translates to:
  /// **'Without your expected income the app cannot compare the payout with the plan in advance.'**
  String get payoutNoForecastText;

  /// No description provided for @payoutConfirmed.
  ///
  /// In en, this message translates to:
  /// **'The payout is confirmed'**
  String get payoutConfirmed;

  /// No description provided for @payoutUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'It may have been confirmed already. “Try again” sends the same again, “{action}”, and it will not be confirmed twice.'**
  String payoutUnconfirmed(String action);

  /// No description provided for @payoutLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The payout may have been confirmed already'**
  String get payoutLeaveWarning;

  /// No description provided for @payoutLeaveWarningText.
  ///
  /// In en, this message translates to:
  /// **'Look at the feed when there is a connection.'**
  String get payoutLeaveWarningText;

  /// No description provided for @payoutAnswersLost.
  ///
  /// In en, this message translates to:
  /// **'Your answers will not be saved'**
  String get payoutAnswersLost;

  /// No description provided for @payoutAnswersLostText.
  ///
  /// In en, this message translates to:
  /// **'The payout is not confirmed yet. You can start again from the feed.'**
  String get payoutAnswersLostText;

  /// No description provided for @payoutElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Another device has confirmed this payout first'**
  String get payoutElsewhere;

  /// No description provided for @payoutNoneElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Another device has recorded that there was no payout'**
  String get payoutNoneElsewhere;

  /// No description provided for @payoutElsewhereNone.
  ///
  /// In en, this message translates to:
  /// **'The payout is 0, the period begins on {date}.'**
  String payoutElsewhereNone(String date);

  /// No description provided for @payoutElsewhereAmount.
  ///
  /// In en, this message translates to:
  /// **'It is {amount}, the period begins on {date}.'**
  String payoutElsewhereAmount(String amount, String date);

  /// No description provided for @payoutElsewhereText.
  ///
  /// In en, this message translates to:
  /// **'What you have chosen here is not saved. You can correct the amount on the page of the payout.'**
  String get payoutElsewhereText;

  /// No description provided for @payoutOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the payout'**
  String get payoutOpen;

  /// No description provided for @payoutOffline.
  ///
  /// In en, this message translates to:
  /// **'You can fill everything in now. To confirm it, you need a connection.'**
  String get payoutOffline;

  /// No description provided for @payoutRefused.
  ///
  /// In en, this message translates to:
  /// **'This payout has changed meanwhile'**
  String get payoutRefused;

  /// No description provided for @payoutRefusedText.
  ///
  /// In en, this message translates to:
  /// **'Nothing is confirmed. Go back and check the amount and the day, or open the payout from the feed again.'**
  String get payoutRefusedText;

  /// No description provided for @payoutMoved.
  ///
  /// In en, this message translates to:
  /// **'This payout does not wait any more'**
  String get payoutMoved;

  /// No description provided for @payoutMovedText.
  ///
  /// In en, this message translates to:
  /// **'The payout day was changed. The feed shows the next payout.'**
  String get payoutMovedText;

  /// No description provided for @payoutInflowUsed.
  ///
  /// In en, this message translates to:
  /// **'This transaction cannot be the payout'**
  String get payoutInflowUsed;

  /// No description provided for @payoutInflowUsedText.
  ///
  /// In en, this message translates to:
  /// **'It was changed or used for something else meanwhile. Choose another one or go on without it.'**
  String get payoutInflowUsedText;

  /// No description provided for @payoutSurplusChanged.
  ///
  /// In en, this message translates to:
  /// **'There is less left over now'**
  String get payoutSurplusChanged;

  /// No description provided for @payoutSurplusChangedText.
  ///
  /// In en, this message translates to:
  /// **'Nothing is confirmed. Set aside a smaller part or leave it to spend.'**
  String get payoutSurplusChangedText;

  /// No description provided for @payoutWaits.
  ///
  /// In en, this message translates to:
  /// **'Payout awaiting confirmation'**
  String get payoutWaits;

  /// No description provided for @payoutIsThis.
  ///
  /// In en, this message translates to:
  /// **'Is this the payout?'**
  String get payoutIsThis;

  /// No description provided for @payoutWaitsToday.
  ///
  /// In en, this message translates to:
  /// **'Today is the payday.'**
  String get payoutWaitsToday;

  /// No description provided for @payoutWaitsSince.
  ///
  /// In en, this message translates to:
  /// **'Expected on {date}.'**
  String payoutWaitsSince(String date);

  /// No description provided for @payoutWaitsOn.
  ///
  /// In en, this message translates to:
  /// **'The payout is expected on {date}.'**
  String payoutWaitsOn(String date);

  /// No description provided for @payoutWaitsText.
  ///
  /// In en, this message translates to:
  /// **'Confirm it when the money is there.'**
  String get payoutWaitsText;

  /// No description provided for @payoutThis.
  ///
  /// In en, this message translates to:
  /// **'Payout of this period'**
  String get payoutThis;

  /// No description provided for @payoutThisNone.
  ///
  /// In en, this message translates to:
  /// **'This period has no payout yet'**
  String get payoutThisNone;

  /// No description provided for @payoutThisNoneText.
  ///
  /// In en, this message translates to:
  /// **'It appears here when you confirm it.'**
  String get payoutThisNoneText;

  /// No description provided for @payoutWasNone.
  ///
  /// In en, this message translates to:
  /// **'There was no payout'**
  String get payoutWasNone;

  /// No description provided for @payoutCorrections.
  ///
  /// In en, this message translates to:
  /// **'What was corrected'**
  String get payoutCorrections;

  /// No description provided for @payoutCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct the amount'**
  String get payoutCorrect;

  /// No description provided for @payoutReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace the transaction'**
  String get payoutReplace;

  /// No description provided for @payoutLink.
  ///
  /// In en, this message translates to:
  /// **'Link a transaction'**
  String get payoutLink;

  /// No description provided for @payoutLinkAction.
  ///
  /// In en, this message translates to:
  /// **'Link this transaction'**
  String get payoutLinkAction;

  /// No description provided for @payoutNoInflow.
  ///
  /// In en, this message translates to:
  /// **'No transaction is linked. The balance changes only when the income is recorded.'**
  String get payoutNoInflow;

  /// No description provided for @payoutInflowMissing.
  ///
  /// In en, this message translates to:
  /// **'This device does not have the transaction yet.'**
  String get payoutInflowMissing;

  /// No description provided for @payoutCutAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept the cuts'**
  String get payoutCutAccept;

  /// No description provided for @payoutAdd.
  ///
  /// In en, this message translates to:
  /// **'Add {amount} to “{name}”'**
  String payoutAdd(String amount, String name);

  /// No description provided for @payoutCutSaved.
  ///
  /// In en, this message translates to:
  /// **'The cuts are saved, only for this period'**
  String get payoutCutSaved;

  /// No description provided for @payoutAdded.
  ///
  /// In en, this message translates to:
  /// **'Transfer {amount} to “{name}”'**
  String payoutAdded(String amount, String name);

  /// No description provided for @payoutCutsUndone.
  ///
  /// In en, this message translates to:
  /// **'The cuts are taken back'**
  String get payoutCutsUndone;

  /// No description provided for @payoutChangeLeave.
  ///
  /// In en, this message translates to:
  /// **'The change may have been saved already'**
  String get payoutChangeLeave;

  /// No description provided for @payoutSameMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter another amount.'**
  String get payoutSameMissing;

  /// No description provided for @payoutWas.
  ///
  /// In en, this message translates to:
  /// **'It was {amount}'**
  String payoutWas(String amount);

  /// No description provided for @payoutAfterShort.
  ///
  /// In en, this message translates to:
  /// **'Short by {amount} after this'**
  String payoutAfterShort(String amount);

  /// No description provided for @payoutAfterLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} not allocated after this'**
  String payoutAfterLeft(String amount);

  /// No description provided for @payoutAfterText.
  ///
  /// In en, this message translates to:
  /// **'The shares do not change by themselves: you decide on the page of the payout.'**
  String get payoutAfterText;

  /// No description provided for @payoutCorrectNote.
  ///
  /// In en, this message translates to:
  /// **'Only the amount of the payout changes, the plan is counted from it. The transaction and the balance stay as they are.'**
  String get payoutCorrectNote;

  /// No description provided for @payoutCutsBack.
  ///
  /// In en, this message translates to:
  /// **'If you cut amounts because there was no payout, they are put back. What you changed later stays.'**
  String get payoutCutsBack;

  /// No description provided for @payoutCorrected.
  ///
  /// In en, this message translates to:
  /// **'The payout is corrected'**
  String get payoutCorrected;

  /// No description provided for @payoutReplaced.
  ///
  /// In en, this message translates to:
  /// **'The transaction is linked'**
  String get payoutReplaced;

  /// No description provided for @payoutNoOther.
  ///
  /// In en, this message translates to:
  /// **'There is no other income to choose'**
  String get payoutNoOther;

  /// No description provided for @payoutNoOtherText.
  ///
  /// In en, this message translates to:
  /// **'Record the income first, then choose it here.'**
  String get payoutNoOtherText;

  /// No description provided for @payoutChooseMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose a transaction.'**
  String get payoutChooseMissing;

  /// No description provided for @payoutLinked.
  ///
  /// In en, this message translates to:
  /// **'linked now'**
  String get payoutLinked;

  /// No description provided for @payoutAmountDiffers.
  ///
  /// In en, this message translates to:
  /// **'The amount is different'**
  String get payoutAmountDiffers;

  /// No description provided for @payoutAmountDiffersText.
  ///
  /// In en, this message translates to:
  /// **'The payout becomes {became} instead of {was}. Say why.'**
  String payoutAmountDiffersText(String became, String was);

  /// No description provided for @payoutDelayedAsk.
  ///
  /// In en, this message translates to:
  /// **'Is this the delayed payout?'**
  String get payoutDelayedAsk;

  /// No description provided for @payoutDelayedAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get payoutDelayedAnswer;

  /// No description provided for @payoutDelayedYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, the delayed payout'**
  String get payoutDelayedYes;

  /// No description provided for @payoutDelayedYesText.
  ///
  /// In en, this message translates to:
  /// **'The payout of this period becomes {amount} instead of 0.'**
  String payoutDelayedYesText(String amount);

  /// No description provided for @payoutDelayedNo.
  ///
  /// In en, this message translates to:
  /// **'No, other income'**
  String get payoutDelayedNo;

  /// No description provided for @payoutDelayedNoText.
  ///
  /// In en, this message translates to:
  /// **'The payout stays 0. The money is part of “can spend”.'**
  String get payoutDelayedNoText;

  /// No description provided for @payoutDelayedOther.
  ///
  /// In en, this message translates to:
  /// **'It is other income now'**
  String get payoutDelayedOther;

  /// No description provided for @closedPeriods.
  ///
  /// In en, this message translates to:
  /// **'Closed periods'**
  String get closedPeriods;

  /// No description provided for @closedPeriodsText.
  ///
  /// In en, this message translates to:
  /// **'What was expected and what came'**
  String get closedPeriodsText;

  /// No description provided for @closedNone.
  ///
  /// In en, this message translates to:
  /// **'No closed periods yet'**
  String get closedNone;

  /// No description provided for @closedNoneText.
  ///
  /// In en, this message translates to:
  /// **'A period closes when you confirm the next payout.'**
  String get closedNoneText;

  /// No description provided for @closedInitial.
  ///
  /// In en, this message translates to:
  /// **'Initial period, no forecast'**
  String get closedInitial;

  /// No description provided for @closedNoForecast.
  ///
  /// In en, this message translates to:
  /// **'First payout, no forecast'**
  String get closedNoForecast;

  /// No description provided for @closedForecast.
  ///
  /// In en, this message translates to:
  /// **'Forecast {amount}'**
  String closedForecast(String amount);

  /// No description provided for @closedUntil.
  ///
  /// In en, this message translates to:
  /// **'Closed period, until {date}'**
  String closedUntil(String date);

  /// No description provided for @closedHow.
  ///
  /// In en, this message translates to:
  /// **'How it went'**
  String get closedHow;

  /// No description provided for @closedPaid.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get closedPaid;

  /// No description provided for @closedOutside.
  ///
  /// In en, this message translates to:
  /// **'paid outside the records'**
  String get closedOutside;

  /// No description provided for @closedHappened.
  ///
  /// In en, this message translates to:
  /// **'happened outside the records'**
  String get closedHappened;

  /// No description provided for @closedSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped'**
  String get closedSkipped;

  /// No description provided for @closedCarried.
  ///
  /// In en, this message translates to:
  /// **'carried over to the next period'**
  String get closedCarried;

  /// No description provided for @closedNotMarked.
  ///
  /// In en, this message translates to:
  /// **'not marked'**
  String get closedNotMarked;

  /// No description provided for @closedSpent.
  ///
  /// In en, this message translates to:
  /// **'spent {amount}'**
  String closedSpent(String amount);

  /// No description provided for @closedSet.
  ///
  /// In en, this message translates to:
  /// **'set aside'**
  String get closedSet;

  /// No description provided for @closedSetPart.
  ///
  /// In en, this message translates to:
  /// **'set aside {amount}'**
  String closedSetPart(String amount);

  /// No description provided for @closedNotSet.
  ///
  /// In en, this message translates to:
  /// **'not set aside'**
  String get closedNotSet;

  /// No description provided for @closedOf.
  ///
  /// In en, this message translates to:
  /// **'{spent} of {planned}'**
  String closedOf(String spent, String planned);

  /// No description provided for @closedToReserve.
  ///
  /// In en, this message translates to:
  /// **'Went to the reserve'**
  String get closedToReserve;

  /// No description provided for @closedFromReserve.
  ///
  /// In en, this message translates to:
  /// **'Taken from the reserve'**
  String get closedFromReserve;

  /// No description provided for @closedSpentNote.
  ///
  /// In en, this message translates to:
  /// **'Spending is counted from the recorded transactions.'**
  String get closedSpentNote;

  /// No description provided for @closedFinal.
  ///
  /// In en, this message translates to:
  /// **'A closed period cannot be corrected.'**
  String get closedFinal;

  /// No description provided for @closedNote.
  ///
  /// In en, this message translates to:
  /// **'Later changes of the plan do not change this page.'**
  String get closedNote;

  /// No description provided for @scopeWhat.
  ///
  /// In en, this message translates to:
  /// **'What to change?'**
  String get scopeWhat;

  /// No description provided for @inPlan.
  ///
  /// In en, this message translates to:
  /// **'In the plan'**
  String get inPlan;

  /// No description provided for @scopeOnly.
  ///
  /// In en, this message translates to:
  /// **'Only {date}'**
  String scopeOnly(String date);

  /// No description provided for @scopeShow.
  ///
  /// In en, this message translates to:
  /// **'Show it'**
  String get scopeShow;

  /// No description provided for @eventMovedNow.
  ///
  /// In en, this message translates to:
  /// **'This time it is moved to {date}'**
  String eventMovedNow(String date);

  /// No description provided for @eventSkippedNow.
  ///
  /// In en, this message translates to:
  /// **'This time it is skipped'**
  String get eventSkippedNow;

  /// No description provided for @oneOffBackToPlan.
  ///
  /// In en, this message translates to:
  /// **'Back to the plan: {amount}'**
  String oneOffBackToPlan(String amount);

  /// No description provided for @potSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped'**
  String get potSkipped;

  /// No description provided for @breakdownNotSubtracted.
  ///
  /// In en, this message translates to:
  /// **'Not subtracted in this period'**
  String get breakdownNotSubtracted;

  /// No description provided for @oneOffPeriodOnly.
  ///
  /// In en, this message translates to:
  /// **'Only for this period'**
  String get oneOffPeriodOnly;

  /// No description provided for @oneOffTimeOnly.
  ///
  /// In en, this message translates to:
  /// **'Only this time'**
  String get oneOffTimeOnly;

  /// No description provided for @oneOffFor.
  ///
  /// In en, this message translates to:
  /// **'Only for {from} – {to}'**
  String oneOffFor(String from, String to);

  /// No description provided for @oneOffUntilPayout.
  ///
  /// In en, this message translates to:
  /// **'Only until the next payout comes'**
  String get oneOffUntilPayout;

  /// No description provided for @oneOffPeriod.
  ///
  /// In en, this message translates to:
  /// **'This period'**
  String get oneOffPeriod;

  /// No description provided for @oneOffTime.
  ///
  /// In en, this message translates to:
  /// **'This time'**
  String get oneOffTime;

  /// No description provided for @oneOffMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get oneOffMove;

  /// No description provided for @oneOffSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get oneOffSkip;

  /// No description provided for @oneOffAmount.
  ///
  /// In en, this message translates to:
  /// **'Another amount'**
  String get oneOffAmount;

  /// No description provided for @oneOffNewDay.
  ///
  /// In en, this message translates to:
  /// **'New date'**
  String get oneOffNewDay;

  /// No description provided for @oneOffReason.
  ///
  /// In en, this message translates to:
  /// **'Reason, if you like'**
  String get oneOffReason;

  /// No description provided for @oneOffMoveEvent.
  ///
  /// In en, this message translates to:
  /// **'Move the event'**
  String get oneOffMoveEvent;

  /// No description provided for @oneOffSkipPot.
  ///
  /// In en, this message translates to:
  /// **'Skip this contribution'**
  String get oneOffSkipPot;

  /// No description provided for @oneOffSkipThis.
  ///
  /// In en, this message translates to:
  /// **'Skip it this time'**
  String get oneOffSkipThis;

  /// No description provided for @oneOffMovesTo.
  ///
  /// In en, this message translates to:
  /// **'It moves to the period from {date}'**
  String oneOffMovesTo(String date);

  /// No description provided for @oneOffMovesLater.
  ///
  /// In en, this message translates to:
  /// **'It moves to a later period'**
  String get oneOffMovesLater;

  /// No description provided for @oneOffStays.
  ///
  /// In en, this message translates to:
  /// **'It stays in this period'**
  String get oneOffStays;

  /// No description provided for @oneOffYears.
  ///
  /// In en, this message translates to:
  /// **'The plan for the next years does not change.'**
  String get oneOffYears;

  /// No description provided for @oneOffPlan.
  ///
  /// In en, this message translates to:
  /// **'The plan does not change'**
  String get oneOffPlan;

  /// No description provided for @oneOffNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing is kept for it in this period'**
  String get oneOffNothing;

  /// No description provided for @oneOffAgainFrom.
  ///
  /// In en, this message translates to:
  /// **'From {date} it is as in the plan: {amount}.'**
  String oneOffAgainFrom(String date, String amount);

  /// No description provided for @oneOffAgain.
  ///
  /// In en, this message translates to:
  /// **'After the next payout it is as in the plan: {amount}.'**
  String oneOffAgain(String amount);

  /// No description provided for @oneOffNextPayments.
  ///
  /// In en, this message translates to:
  /// **'The next payments stay as they are in the plan.'**
  String get oneOffNextPayments;

  /// No description provided for @oneOffNextContributions.
  ///
  /// In en, this message translates to:
  /// **'The next contributions stay as they are in the plan.'**
  String get oneOffNextContributions;

  /// No description provided for @oneOffGoalLater.
  ///
  /// In en, this message translates to:
  /// **'The goal may be reached later.'**
  String get oneOffGoalLater;

  /// No description provided for @oneOffCatchUp.
  ///
  /// In en, this message translates to:
  /// **'The next contributions get larger, to be in time.'**
  String get oneOffCatchUp;

  /// No description provided for @oneOffLighter.
  ///
  /// In en, this message translates to:
  /// **'The next contributions get smaller.'**
  String get oneOffLighter;

  /// No description provided for @oneOffDeposited.
  ///
  /// In en, this message translates to:
  /// **'{amount} is set aside already, it stays there.'**
  String oneOffDeposited(String amount);

  /// No description provided for @oneOffTooMuch.
  ///
  /// In en, this message translates to:
  /// **'{amount} more than is left of the payout'**
  String oneOffTooMuch(String amount);

  /// No description provided for @oneOffTooMuchText.
  ///
  /// In en, this message translates to:
  /// **'Then there is less to spend.'**
  String get oneOffTooMuchText;

  /// No description provided for @oneOffNowSkipped.
  ///
  /// In en, this message translates to:
  /// **'It is skipped in this period'**
  String get oneOffNowSkipped;

  /// No description provided for @oneOffNowAmount.
  ///
  /// In en, this message translates to:
  /// **'Now {amount}, in the plan {planned}'**
  String oneOffNowAmount(String amount, String planned);

  /// No description provided for @oneOffMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved from {from} to {to}'**
  String oneOffMoved(String from, String to);

  /// No description provided for @oneOffBackTo.
  ///
  /// In en, this message translates to:
  /// **'Move it back to {date}'**
  String oneOffBackTo(String date);

  /// No description provided for @oneOffSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved, only for this period'**
  String get oneOffSaved;

  /// No description provided for @oneOffGone.
  ///
  /// In en, this message translates to:
  /// **'It cannot be changed in this period now'**
  String get oneOffGone;

  /// No description provided for @oneOffGoneText.
  ///
  /// In en, this message translates to:
  /// **'It is paid or skipped already, or a new period has begun. Go back and look again.'**
  String get oneOffGoneText;

  /// No description provided for @oneOffRowSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped in this period'**
  String get oneOffRowSkipped;

  /// No description provided for @oneOffRowAmount.
  ///
  /// In en, this message translates to:
  /// **'in this period {amount}'**
  String oneOffRowAmount(String amount);

  /// No description provided for @oneOffRowMoved.
  ///
  /// In en, this message translates to:
  /// **'moved to {date}'**
  String oneOffRowMoved(String date);

  /// No description provided for @ruleAnyHint.
  ///
  /// In en, this message translates to:
  /// **'It works when the money is seen on {to}. Choose an account only if {to} sends no notifications.'**
  String ruleAnyHint(String to);

  /// No description provided for @ruleFromAll.
  ///
  /// In en, this message translates to:
  /// **'Every expense of exactly this amount from {from} will be set aside, even a purchase'**
  String ruleFromAll(String from);

  /// No description provided for @ruleFromWhen.
  ///
  /// In en, this message translates to:
  /// **'It works as soon as the money leaves {from}. Choose it only if {to} sends no notifications.'**
  String ruleFromWhen(String from, String to);

  /// No description provided for @rulesIdle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 does nothing} other{{count} do nothing}}'**
  String rulesIdle(int count);

  /// No description provided for @byRuleFrom.
  ///
  /// In en, this message translates to:
  /// **'{moment}, from {account}'**
  String byRuleFrom(String moment, String account);

  /// No description provided for @byRuleTo.
  ///
  /// In en, this message translates to:
  /// **'{moment}, to {account}'**
  String byRuleTo(String moment, String account);

  /// No description provided for @prioritiesCalm.
  ///
  /// In en, this message translates to:
  /// **'While there is enough money, the order changes nothing'**
  String get prioritiesCalm;

  /// No description provided for @prioritiesCut.
  ///
  /// In en, this message translates to:
  /// **'When a payout is short, you will be offered to cut amounts from the end of the list, such as contributions to savings pots. Mandatory payments are not cut.'**
  String get prioritiesCut;

  /// No description provided for @prioritiesThere.
  ///
  /// In en, this message translates to:
  /// **'There: {order}'**
  String prioritiesThere(String order);

  /// No description provided for @spendTitle.
  ///
  /// In en, this message translates to:
  /// **'Where did the money come from?'**
  String get spendTitle;

  /// No description provided for @spendAccumulated.
  ///
  /// In en, this message translates to:
  /// **'{amount} accumulated'**
  String spendAccumulated(String amount);

  /// No description provided for @spendTargetMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose where the money comes from.'**
  String get spendTargetMissing;

  /// No description provided for @spendReasonMissing.
  ///
  /// In en, this message translates to:
  /// **'Write why you take money from the cushion.'**
  String get spendReasonMissing;

  /// No description provided for @spendWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw {amount}'**
  String spendWithdraw(String amount);

  /// No description provided for @spendStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get spendStatus;

  /// No description provided for @spendFullLater.
  ///
  /// In en, this message translates to:
  /// **'After saving you will see when it is full again.'**
  String get spendFullLater;

  /// No description provided for @spendAbove.
  ///
  /// In en, this message translates to:
  /// **'The savings pot will go to 0, {amount} will become a large expense'**
  String spendAbove(String amount);

  /// No description provided for @spendAboveCushion.
  ///
  /// In en, this message translates to:
  /// **'The cushion will go to 0, {amount} will become a large expense'**
  String spendAboveCushion(String amount);

  /// No description provided for @spendLate.
  ///
  /// In en, this message translates to:
  /// **'On {date} only {taken} was there to take, {amount} will become a large expense'**
  String spendLate(String date, String taken, String amount);

  /// No description provided for @spendLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The spending may have been saved already'**
  String get spendLeaveWarning;

  /// No description provided for @spendSaved.
  ///
  /// In en, this message translates to:
  /// **'The spending is saved'**
  String get spendSaved;

  /// No description provided for @withdrawalCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel the withdrawal'**
  String get withdrawalCancel;

  /// No description provided for @withdrawalCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel the withdrawal?'**
  String get withdrawalCancelTitle;

  /// No description provided for @withdrawalCancelText.
  ///
  /// In en, this message translates to:
  /// **'The transaction goes back to review. The cancellation stays in the history.'**
  String get withdrawalCancelText;

  /// No description provided for @withdrawalCancelled.
  ///
  /// In en, this message translates to:
  /// **'The withdrawal is cancelled'**
  String get withdrawalCancelled;

  /// No description provided for @withdrawalLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave as it is'**
  String get withdrawalLeave;

  /// No description provided for @spendUndo.
  ///
  /// In en, this message translates to:
  /// **'Put the money back'**
  String get spendUndo;

  /// No description provided for @spendUndoTitle.
  ///
  /// In en, this message translates to:
  /// **'Put the money back?'**
  String get spendUndoTitle;

  /// No description provided for @spendUndone.
  ///
  /// In en, this message translates to:
  /// **'The money is back in the savings pot'**
  String get spendUndone;

  /// No description provided for @potSpent.
  ///
  /// In en, this message translates to:
  /// **'Spent as intended, {amount}'**
  String potSpent(String amount);

  /// No description provided for @potSpentText.
  ///
  /// In en, this message translates to:
  /// **'Contributions go on for the same goal.'**
  String get potSpentText;

  /// No description provided for @potSpentEvent.
  ///
  /// In en, this message translates to:
  /// **'Spent as intended'**
  String get potSpentEvent;

  /// No description provided for @potWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal'**
  String get potWithdrawal;

  /// No description provided for @potBack.
  ///
  /// In en, this message translates to:
  /// **'The money is back'**
  String get potBack;

  /// No description provided for @potRecovery.
  ///
  /// In en, this message translates to:
  /// **'Full again: {date}, as counted on that day'**
  String potRecovery(String date);

  /// No description provided for @potRest.
  ///
  /// In en, this message translates to:
  /// **'{amount} more was a large expense'**
  String potRest(String amount);

  /// No description provided for @potPurchase.
  ///
  /// In en, this message translates to:
  /// **'Record the purchase'**
  String get potPurchase;

  /// No description provided for @potTakeOut.
  ///
  /// In en, this message translates to:
  /// **'Take money out'**
  String get potTakeOut;

  /// No description provided for @transactionFromPot.
  ///
  /// In en, this message translates to:
  /// **'from a savings pot'**
  String get transactionFromPot;

  /// No description provided for @transactionFromCushion.
  ///
  /// In en, this message translates to:
  /// **'from the cushion'**
  String get transactionFromCushion;

  /// No description provided for @spentFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get spentFrom;

  /// No description provided for @spentTaken.
  ///
  /// In en, this message translates to:
  /// **'Taken from there'**
  String get spentTaken;

  /// No description provided for @spentRest.
  ///
  /// In en, this message translates to:
  /// **'Large expense'**
  String get spentRest;

  /// No description provided for @spentReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get spentReason;

  /// No description provided for @spentFull.
  ///
  /// In en, this message translates to:
  /// **'Full again, as counted then'**
  String get spentFull;

  /// No description provided for @spentChange.
  ///
  /// In en, this message translates to:
  /// **'Change where it came from'**
  String get spentChange;

  /// No description provided for @reviewSavedFor.
  ///
  /// In en, this message translates to:
  /// **'Saved up for it? Choose \"Other large\", then take the money from the savings pot.'**
  String get reviewSavedFor;

  /// No description provided for @reviewTakeSaved.
  ///
  /// In en, this message translates to:
  /// **'Take from savings'**
  String get reviewTakeSaved;

  /// No description provided for @reviewDoneSaved.
  ///
  /// In en, this message translates to:
  /// **'{amount}: from savings, {name}'**
  String reviewDoneSaved(String amount, String name);

  /// No description provided for @entryFromPot.
  ///
  /// In en, this message translates to:
  /// **'From a savings pot or the cushion'**
  String get entryFromPot;

  /// No description provided for @entryNotFromPot.
  ///
  /// In en, this message translates to:
  /// **'Just a transfer, not from a savings pot'**
  String get entryNotFromPot;

  /// No description provided for @entryPaidElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Paid with another account?'**
  String get entryPaidElsewhere;

  /// No description provided for @entryPaidElsewhereText.
  ///
  /// In en, this message translates to:
  /// **'Choose \"Transfer\": the money goes from {account} to the account you paid with.'**
  String entryPaidElsewhereText(String account);

  /// No description provided for @spendTransferNote.
  ///
  /// In en, this message translates to:
  /// **'After this you can record the purchase itself on {account}.'**
  String spendTransferNote(String account);

  /// No description provided for @paidWithTitle.
  ///
  /// In en, this message translates to:
  /// **'Which account did you pay with?'**
  String get paidWithTitle;

  /// No description provided for @paidWithSavings.
  ///
  /// In en, this message translates to:
  /// **'With {account}, where the savings are'**
  String paidWithSavings(String account);

  /// No description provided for @paidWithSavingsNote.
  ///
  /// In en, this message translates to:
  /// **'The money left it directly.'**
  String get paidWithSavingsNote;

  /// No description provided for @paidWithOther.
  ///
  /// In en, this message translates to:
  /// **'With another one, for example {account}'**
  String paidWithOther(String account);

  /// No description provided for @paidWithOtherNote.
  ///
  /// In en, this message translates to:
  /// **'First move the money from {account} in your bank.'**
  String paidWithOtherNote(String account);

  /// No description provided for @spendMoveFirst.
  ///
  /// In en, this message translates to:
  /// **'First move the money in your bank'**
  String get spendMoveFirst;

  /// No description provided for @spendMoveFirstText.
  ///
  /// In en, this message translates to:
  /// **'Vektor does not move it. When the money is on the account you paid with, record the transfer here.'**
  String get spendMoveFirstText;

  /// No description provided for @purchaseNextText.
  ///
  /// In en, this message translates to:
  /// **'Now record the purchase itself on {account}.'**
  String purchaseNextText(String account);

  /// No description provided for @purchaseSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip, it is there already'**
  String get purchaseSkip;

  /// No description provided for @entryLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get entryLarge;

  /// No description provided for @spendSavedFull.
  ///
  /// In en, this message translates to:
  /// **'The spending is saved. The cushion is full again: {date}'**
  String spendSavedFull(String date);

  /// No description provided for @spentClosed.
  ///
  /// In en, this message translates to:
  /// **'This savings pot is not in the plan any more'**
  String get spentClosed;

  /// No description provided for @potClose.
  ///
  /// In en, this message translates to:
  /// **'Archive the savings pot'**
  String get potClose;

  /// No description provided for @potCloseTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive the savings pot?'**
  String get potCloseTitle;

  /// No description provided for @potCloseText.
  ///
  /// In en, this message translates to:
  /// **'Contributions stop and are not subtracted from “can spend” any more.'**
  String get potCloseText;

  /// No description provided for @potCloseHistory.
  ///
  /// In en, this message translates to:
  /// **'Its transactions stay in the history of the account. While it is in the archive, they cannot be cancelled, edited or deleted. After it is restored, a transfer to it can be cancelled only when there is enough money in it.'**
  String get potCloseHistory;

  /// No description provided for @potCloseRules.
  ///
  /// In en, this message translates to:
  /// **'Transfer rules for it do nothing while it is in the archive.'**
  String get potCloseRules;

  /// No description provided for @potCloseLater.
  ///
  /// In en, this message translates to:
  /// **'It can be restored later, from the archive in “Savings”.'**
  String get potCloseLater;

  /// No description provided for @potCloseKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep saving'**
  String get potCloseKeep;

  /// No description provided for @potClosed.
  ///
  /// In en, this message translates to:
  /// **'The savings pot is in the archive'**
  String get potClosed;

  /// No description provided for @potCloseSpent.
  ///
  /// In en, this message translates to:
  /// **'{name} is empty now.'**
  String potCloseSpent(String name);

  /// No description provided for @potSpentEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Contributions go on for the same goal. If you do not need it any more, archive the savings pot.'**
  String get potSpentEmptyText;

  /// No description provided for @withdrawalTransferStays.
  ///
  /// In en, this message translates to:
  /// **'The transfer to {account} stays'**
  String withdrawalTransferStays(String account);

  /// No description provided for @withdrawalTransferStaysText.
  ///
  /// In en, this message translates to:
  /// **'The money is still there. If you move it back in your bank, record that transfer too.'**
  String get withdrawalTransferStaysText;

  /// No description provided for @purchaseNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The transfer is saved, the purchase is not recorded'**
  String get purchaseNotSaved;

  /// No description provided for @purchaseLeave.
  ///
  /// In en, this message translates to:
  /// **'The purchase is not recorded'**
  String get purchaseLeave;

  /// No description provided for @purchaseLeaveText.
  ///
  /// In en, this message translates to:
  /// **'Only the transfer is saved: {account} has {amount} more than in the bank.'**
  String purchaseLeaveText(String account, String amount);

  /// No description provided for @purchaseSkipNote.
  ///
  /// In en, this message translates to:
  /// **'Then choose \"Other large\" in Review.'**
  String get purchaseSkipNote;

  /// No description provided for @cushionFullAgain.
  ///
  /// In en, this message translates to:
  /// **'The cushion is full again: {date}.'**
  String cushionFullAgain(String date);

  /// No description provided for @spentClosedText.
  ///
  /// In en, this message translates to:
  /// **'Nothing can be put back into it, so this transaction cannot be edited or deleted. If the pot is in the archive, restore it in “Savings” first.'**
  String get spentClosedText;

  /// No description provided for @potCloseGone.
  ///
  /// In en, this message translates to:
  /// **'This savings pot is in the archive already, or it was deleted'**
  String get potCloseGone;

  /// No description provided for @templates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get templates;

  /// No description provided for @templatesText.
  ///
  /// In en, this message translates to:
  /// **'How the notifications of your bank are read'**
  String get templatesText;

  /// No description provided for @templatesSame.
  ///
  /// In en, this message translates to:
  /// **'The same on all your devices'**
  String get templatesSame;

  /// No description provided for @templatesNone.
  ///
  /// In en, this message translates to:
  /// **'No templates yet'**
  String get templatesNone;

  /// No description provided for @templatesNoneText.
  ///
  /// In en, this message translates to:
  /// **'A template tells the app where the amount, the shop and the balance are in the notifications of your bank. Paste one of them, and Vektor makes a template from it.'**
  String get templatesNoneText;

  /// No description provided for @templatesOffline.
  ///
  /// In en, this message translates to:
  /// **'Templates can be changed only with a connection.'**
  String get templatesOffline;

  /// No description provided for @templateNoAccount.
  ///
  /// In en, this message translates to:
  /// **'The account is chosen in “Bank notifications”'**
  String get templateNoAccount;

  /// No description provided for @templateNew.
  ///
  /// In en, this message translates to:
  /// **'New template'**
  String get templateNew;

  /// No description provided for @templateImport.
  ///
  /// In en, this message translates to:
  /// **'Import from a file'**
  String get templateImport;

  /// No description provided for @sampleTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste a notification'**
  String get sampleTitle;

  /// No description provided for @sampleText.
  ///
  /// In en, this message translates to:
  /// **'Copy the text of a notification about a purchase and paste it here. Vektor shows what it understands before anything is saved.'**
  String get sampleText;

  /// No description provided for @sampleAnother.
  ///
  /// In en, this message translates to:
  /// **'Another sample'**
  String get sampleAnother;

  /// No description provided for @sampleAnotherText.
  ///
  /// In en, this message translates to:
  /// **'Paste a cash withdrawal, an income or a refund: one template reads all notifications of the bank.'**
  String get sampleAnotherText;

  /// No description provided for @sampleField.
  ///
  /// In en, this message translates to:
  /// **'Text of the notification'**
  String get sampleField;

  /// No description provided for @samplePrivate.
  ///
  /// In en, this message translates to:
  /// **'The text stays on this device'**
  String get samplePrivate;

  /// No description provided for @samplePrivateText.
  ///
  /// In en, this message translates to:
  /// **'It goes neither to the server nor into a file. Only the rules made from it are saved.'**
  String get samplePrivateText;

  /// No description provided for @sampleUse.
  ///
  /// In en, this message translates to:
  /// **'Use this text'**
  String get sampleUse;

  /// No description provided for @sampleReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get sampleReading;

  /// No description provided for @sampleMissing.
  ///
  /// In en, this message translates to:
  /// **'Paste a text.'**
  String get sampleMissing;

  /// No description provided for @sampleTooLong.
  ///
  /// In en, this message translates to:
  /// **'This is longer than a notification. Paste only its text.'**
  String get sampleTooLong;

  /// No description provided for @sampleThere.
  ///
  /// In en, this message translates to:
  /// **'This text is there already.'**
  String get sampleThere;

  /// No description provided for @sampleRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove this sample'**
  String get sampleRemove;

  /// No description provided for @templateOf.
  ///
  /// In en, this message translates to:
  /// **'Template for notifications'**
  String get templateOf;

  /// No description provided for @templateForm.
  ///
  /// In en, this message translates to:
  /// **'Form'**
  String get templateForm;

  /// No description provided for @templateText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get templateText;

  /// No description provided for @templateRecognized.
  ///
  /// In en, this message translates to:
  /// **'What is recognized'**
  String get templateRecognized;

  /// No description provided for @templateShop.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get templateShop;

  /// No description provided for @templateBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get templateBalance;

  /// No description provided for @templateNotFound.
  ///
  /// In en, this message translates to:
  /// **'not found'**
  String get templateNotFound;

  /// No description provided for @templateAvailable.
  ///
  /// In en, this message translates to:
  /// **'{amount}, available'**
  String templateAvailable(String amount);

  /// No description provided for @templatePosted.
  ///
  /// In en, this message translates to:
  /// **'{amount}, posted'**
  String templatePosted(String amount);

  /// No description provided for @templateIsHold.
  ///
  /// In en, this message translates to:
  /// **'On hold: the bank has not posted it yet'**
  String get templateIsHold;

  /// No description provided for @unreadTitle.
  ///
  /// In en, this message translates to:
  /// **'Not recognized'**
  String get unreadTitle;

  /// No description provided for @unreadSkipped.
  ///
  /// In en, this message translates to:
  /// **'The text has a word from “Skip if the text has”, so it is not a transaction.'**
  String get unreadSkipped;

  /// No description provided for @unreadTooLong.
  ///
  /// In en, this message translates to:
  /// **'The text is longer than a notification. Paste only its text.'**
  String get unreadTooLong;

  /// No description provided for @unreadNotDone.
  ///
  /// In en, this message translates to:
  /// **'“{word}” says that no money has moved. Such a notification is not recorded as a transaction.'**
  String unreadNotDone(String word);

  /// No description provided for @unreadNoAmount.
  ///
  /// In en, this message translates to:
  /// **'There is no clear amount. Look below at what stands right before and right after it, or paste another notification.'**
  String get unreadNoAmount;

  /// No description provided for @unreadWords.
  ///
  /// In en, this message translates to:
  /// **'Vektor does not know these words and does not guess. Tap a word and say what it means.'**
  String get unreadWords;

  /// No description provided for @unreadNumbers.
  ///
  /// In en, this message translates to:
  /// **'There is one more number, and it is not clear what it means. You will enter such a transaction by hand.'**
  String get unreadNumbers;

  /// No description provided for @unreadCurrency.
  ///
  /// In en, this message translates to:
  /// **'The amount is not in {currency}, the currency of your accounts.'**
  String unreadCurrency(String currency);

  /// No description provided for @unreadSign.
  ///
  /// In en, this message translates to:
  /// **'It is not clear whether money was spent or came in. If a word says it, tap this word.'**
  String get unreadSign;

  /// No description provided for @unreadSignNone.
  ///
  /// In en, this message translates to:
  /// **'It is not clear whether money was spent or came in. You will enter such a transaction by hand.'**
  String get unreadSignNone;

  /// No description provided for @unreadUnclear.
  ///
  /// In en, this message translates to:
  /// **'Not everything is clear, and a wrong amount is worse than none. You will enter such a transaction by hand.'**
  String get unreadUnclear;

  /// No description provided for @unreadSlow.
  ///
  /// In en, this message translates to:
  /// **'A rule takes too long. Make it simpler in “Text”.'**
  String get unreadSlow;

  /// No description provided for @unreadShop.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is the name of a shop'**
  String unreadShop(String name);

  /// No description provided for @wordTitle.
  ///
  /// In en, this message translates to:
  /// **'What does “{word}” mean?'**
  String wordTitle(String word);

  /// No description provided for @wordNotName.
  ///
  /// In en, this message translates to:
  /// **'Not for names'**
  String get wordNotName;

  /// No description provided for @wordNotNameText.
  ///
  /// In en, this message translates to:
  /// **'For the name of a person, a shop or a street choose the first answer: the word is then not saved. With any other answer it is saved on the server with the template.'**
  String get wordNotNameText;

  /// No description provided for @wordAlways.
  ///
  /// In en, this message translates to:
  /// **'Choose only what it means in every notification of this bank.'**
  String get wordAlways;

  /// No description provided for @wordExpense.
  ///
  /// In en, this message translates to:
  /// **'Money was spent'**
  String get wordExpense;

  /// No description provided for @wordIncome.
  ///
  /// In en, this message translates to:
  /// **'Money came in'**
  String get wordIncome;

  /// No description provided for @wordNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing about the money'**
  String get wordNothing;

  /// No description provided for @wordsOwn.
  ///
  /// In en, this message translates to:
  /// **'Your words'**
  String get wordsOwn;

  /// No description provided for @wordsOwnText.
  ///
  /// In en, this message translates to:
  /// **'They are saved on the server with the template, and are not in its file.'**
  String get wordsOwnText;

  /// No description provided for @wordRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove “{word}”'**
  String wordRemove(String word);

  /// No description provided for @shopMarkTitle.
  ///
  /// In en, this message translates to:
  /// **'Is it the name of a shop?'**
  String get shopMarkTitle;

  /// No description provided for @shopMarkText.
  ///
  /// In en, this message translates to:
  /// **'Vektor will read any name in this place, also one that is not in capitals. The name itself is not saved in the template.'**
  String get shopMarkText;

  /// No description provided for @shopMarkWarning.
  ///
  /// In en, this message translates to:
  /// **'A refusal can be taken for a purchase'**
  String get shopMarkWarning;

  /// No description provided for @shopMarkWarningText.
  ///
  /// In en, this message translates to:
  /// **'If the bank writes in this place that a payment has failed, in words that Vektor does not know, it will be recorded as a purchase.'**
  String get shopMarkWarningText;

  /// No description provided for @shopMarkUse.
  ///
  /// In en, this message translates to:
  /// **'Read it as a shop'**
  String get shopMarkUse;

  /// No description provided for @shopMarkCancel.
  ///
  /// In en, this message translates to:
  /// **'Do not read'**
  String get shopMarkCancel;

  /// No description provided for @shopAny.
  ///
  /// In en, this message translates to:
  /// **'Any name is read as a shop'**
  String get shopAny;

  /// No description provided for @shopAnyText.
  ///
  /// In en, this message translates to:
  /// **'Also one that is not in capitals. A refusal that Vektor does not know can be taken for a purchase.'**
  String get shopAnyText;

  /// No description provided for @shopAnyUndo.
  ///
  /// In en, this message translates to:
  /// **'Read only clear names'**
  String get shopAnyUndo;

  /// No description provided for @templateApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get templateApp;

  /// No description provided for @templateAppHint.
  ///
  /// In en, this message translates to:
  /// **'The package of the app, for example com.example.bank. On an Android phone you choose it from a list.'**
  String get templateAppHint;

  /// No description provided for @templateAppMissing.
  ///
  /// In en, this message translates to:
  /// **'Say which app sends the notifications.'**
  String get templateAppMissing;

  /// No description provided for @templateBefore.
  ///
  /// In en, this message translates to:
  /// **'Right before an amount'**
  String get templateBefore;

  /// No description provided for @templateAfter.
  ///
  /// In en, this message translates to:
  /// **'Right after an amount'**
  String get templateAfter;

  /// No description provided for @templatePlaceHint.
  ///
  /// In en, this message translates to:
  /// **'The sign of the currency, for example: in “Purchase 5.00 EUR” it is “EUR” after the amount. Leave it empty if there is none. It is the same for the balance.'**
  String get templatePlaceHint;

  /// No description provided for @templateWhichBalance.
  ///
  /// In en, this message translates to:
  /// **'Which balance'**
  String get templateWhichBalance;

  /// No description provided for @templateHoldIf.
  ///
  /// In en, this message translates to:
  /// **'It is a hold if the text has'**
  String get templateHoldIf;

  /// No description provided for @templateSkipIf.
  ///
  /// In en, this message translates to:
  /// **'Skip if the text has'**
  String get templateSkipIf;

  /// No description provided for @templateWordsHint.
  ///
  /// In en, this message translates to:
  /// **'Several words with commas between them.'**
  String get templateWordsHint;

  /// No description provided for @templateByHand.
  ///
  /// In en, this message translates to:
  /// **'Written by hand. Change it in “Text”.'**
  String get templateByHand;

  /// No description provided for @templateJson.
  ///
  /// In en, this message translates to:
  /// **'Text of the template'**
  String get templateJson;

  /// No description provided for @templateJsonHint.
  ///
  /// In en, this message translates to:
  /// **'For those who know regular expressions. The form shows the same template.'**
  String get templateJsonHint;

  /// No description provided for @templateJsonWrong.
  ///
  /// In en, this message translates to:
  /// **'This is not a template: check the brackets, the quotes and the commas.'**
  String get templateJsonWrong;

  /// No description provided for @templateFieldsWrong.
  ///
  /// In en, this message translates to:
  /// **'Correct this: {fields}.'**
  String templateFieldsWrong(String fields);

  /// No description provided for @templateSave.
  ///
  /// In en, this message translates to:
  /// **'Save the template'**
  String get templateSave;

  /// No description provided for @templateSaved.
  ///
  /// In en, this message translates to:
  /// **'The template is saved'**
  String get templateSaved;

  /// No description provided for @templateLeave.
  ///
  /// In en, this message translates to:
  /// **'The template may have been saved already'**
  String get templateLeave;

  /// No description provided for @templateGone.
  ///
  /// In en, this message translates to:
  /// **'This template was deleted on another device'**
  String get templateGone;

  /// No description provided for @templateExport.
  ///
  /// In en, this message translates to:
  /// **'Export to a file'**
  String get templateExport;

  /// No description provided for @templateExportText.
  ///
  /// In en, this message translates to:
  /// **'The file has only this. Your accounts, amounts, samples and your own words are not in it.'**
  String get templateExportText;

  /// No description provided for @templateExportSave.
  ///
  /// In en, this message translates to:
  /// **'Save the file'**
  String get templateExportSave;

  /// No description provided for @templateExported.
  ///
  /// In en, this message translates to:
  /// **'The file is saved'**
  String get templateExported;

  /// No description provided for @templateNotExported.
  ///
  /// In en, this message translates to:
  /// **'The file is not saved'**
  String get templateNotExported;

  /// No description provided for @templateNotExportedText.
  ///
  /// In en, this message translates to:
  /// **'Choose another place and try again.'**
  String get templateNotExportedText;

  /// No description provided for @templateImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import a template'**
  String get templateImportTitle;

  /// No description provided for @templateImportText.
  ///
  /// In en, this message translates to:
  /// **'For notifications. The file has no accounts, amounts or texts.'**
  String get templateImportText;

  /// No description provided for @templateImportAccount.
  ///
  /// In en, this message translates to:
  /// **'Use it for the account'**
  String get templateImportAccount;

  /// No description provided for @templateImportAccountMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose an account.'**
  String get templateImportAccountMissing;

  /// No description provided for @templateImportNoAccounts.
  ///
  /// In en, this message translates to:
  /// **'Add an account first.'**
  String get templateImportNoAccounts;

  /// No description provided for @templateImportTry.
  ///
  /// In en, this message translates to:
  /// **'Try it on a notification of yours'**
  String get templateImportTry;

  /// No description provided for @templateImportTryText.
  ///
  /// In en, this message translates to:
  /// **'Another person has made it. After it is added, open it and paste a text of your bank.'**
  String get templateImportTryText;

  /// No description provided for @templateImportThere.
  ///
  /// In en, this message translates to:
  /// **'There is a template for this app already'**
  String get templateImportThere;

  /// No description provided for @templateImportThereText.
  ///
  /// In en, this message translates to:
  /// **'On this device the new one will be used instead. The old one stays in the list.'**
  String get templateImportThereText;

  /// No description provided for @templateImportAdd.
  ///
  /// In en, this message translates to:
  /// **'Add the template'**
  String get templateImportAdd;

  /// No description provided for @templateImported.
  ///
  /// In en, this message translates to:
  /// **'The template is added'**
  String get templateImported;

  /// No description provided for @templateImportBad.
  ///
  /// In en, this message translates to:
  /// **'Template not read'**
  String get templateImportBad;

  /// No description provided for @templateImportBadText.
  ///
  /// In en, this message translates to:
  /// **'The file is damaged or made by another version. Nothing was changed.'**
  String get templateImportBadText;

  /// No description provided for @templateImportAgain.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get templateImportAgain;

  /// No description provided for @templateDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the template'**
  String get templateDelete;

  /// No description provided for @templateDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the template?'**
  String get templateDeleteTitle;

  /// No description provided for @templateDeleteText.
  ///
  /// In en, this message translates to:
  /// **'Recorded transactions stay. New notifications of this app will go to review as unrecognized. The samples on this device are deleted too.'**
  String get templateDeleteText;

  /// No description provided for @templateDeleted.
  ///
  /// In en, this message translates to:
  /// **'The template is deleted'**
  String get templateDeleted;

  /// No description provided for @wordName.
  ///
  /// In en, this message translates to:
  /// **'The name of a shop or a person'**
  String get wordName;

  /// No description provided for @nameTitle.
  ///
  /// In en, this message translates to:
  /// **'The word is not saved'**
  String get nameTitle;

  /// No description provided for @nameNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Names do not get into the template and do not go to the server.'**
  String get nameNotSaved;

  /// No description provided for @nameNotFound.
  ///
  /// In en, this message translates to:
  /// **'Vektor cannot find the shop here'**
  String get nameNotFound;

  /// No description provided for @nameNotFoundText.
  ///
  /// In en, this message translates to:
  /// **'The bank puts it between other words, and it is not clear where the name ends. You will enter such transactions by hand. Try another notification of the bank: its order of words can be different.'**
  String get nameNotFoundText;

  /// No description provided for @nameBack.
  ///
  /// In en, this message translates to:
  /// **'Back to the template'**
  String get nameBack;

  /// No description provided for @unreadConflict.
  ///
  /// In en, this message translates to:
  /// **'“{expense}” means an expense, and “{income}” means an income.'**
  String unreadConflict(String expense, String income);

  /// No description provided for @unreadConflictIncome.
  ///
  /// In en, this message translates to:
  /// **'“{expense}” means an expense, and you have marked “{income}” as an income. If that is wrong, remove the word below.'**
  String unreadConflictIncome(String expense, String income);

  /// No description provided for @unreadConflictExpense.
  ///
  /// In en, this message translates to:
  /// **'“{income}” means an income, and you have marked “{expense}” as an expense. If that is wrong, remove the word below.'**
  String unreadConflictExpense(String expense, String income);

  /// No description provided for @unreadConflictBoth.
  ///
  /// In en, this message translates to:
  /// **'You have marked “{expense}” as an expense and “{income}” as an income. Remove one of them below.'**
  String unreadConflictBoth(String expense, String income);

  /// No description provided for @templateUnread.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This sample is not recognized} other{{count} samples are not recognized}}'**
  String templateUnread(int count);

  /// No description provided for @templateUnreadText.
  ///
  /// In en, this message translates to:
  /// **'You will have to enter the transactions of such notifications by hand.'**
  String get templateUnreadText;

  /// No description provided for @templateCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct the template'**
  String get templateCorrect;

  /// No description provided for @templateSaveAnyway.
  ///
  /// In en, this message translates to:
  /// **'Save anyway'**
  String get templateSaveAnyway;

  /// No description provided for @templateNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The template is not saved'**
  String get templateNotSaved;

  /// No description provided for @templateNotSavedText.
  ///
  /// In en, this message translates to:
  /// **'What you have changed will be lost.'**
  String get templateNotSavedText;

  /// No description provided for @templateTextFirst.
  ///
  /// In en, this message translates to:
  /// **'Correct the text to go back to the form.'**
  String get templateTextFirst;

  /// No description provided for @templateAppWrong.
  ///
  /// In en, this message translates to:
  /// **'It must look like com.example.bank. It is easier to make a template on an Android phone: there you choose the app from a list.'**
  String get templateAppWrong;

  /// No description provided for @templateNotPortable.
  ///
  /// In en, this message translates to:
  /// **'The template cannot be shared yet'**
  String get templateNotPortable;

  /// No description provided for @templateNotPortableText.
  ///
  /// In en, this message translates to:
  /// **'Your word “{word}” is in a rule that is written by hand. Take it out of the rule in “Text”.'**
  String templateNotPortableText(String word);

  /// No description provided for @templateSaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Save the template?'**
  String get templateSaveTitle;

  /// No description provided for @assignTitle.
  ///
  /// In en, this message translates to:
  /// **'What was it?'**
  String get assignTitle;

  /// No description provided for @assignPeople.
  ///
  /// In en, this message translates to:
  /// **'People / unexpected'**
  String get assignPeople;

  /// No description provided for @assignPeopleLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} left in this period'**
  String assignPeopleLeft(String amount);

  /// No description provided for @assignOwn.
  ///
  /// In en, this message translates to:
  /// **'Between own accounts'**
  String get assignOwn;

  /// No description provided for @assignArchived.
  ///
  /// In en, this message translates to:
  /// **'The account is in the archive: the answer counts when it is restored'**
  String get assignArchived;

  /// No description provided for @assignPayout.
  ///
  /// In en, this message translates to:
  /// **'Payout'**
  String get assignPayout;

  /// No description provided for @assignPayoutNote.
  ///
  /// In en, this message translates to:
  /// **'Opens the confirmation'**
  String get assignPayoutNote;

  /// No description provided for @assignIncomeNote.
  ///
  /// In en, this message translates to:
  /// **'Becomes part of “can spend”'**
  String get assignIncomeNote;

  /// No description provided for @assignSavings.
  ///
  /// In en, this message translates to:
  /// **'To a savings pot or the cushion'**
  String get assignSavings;

  /// No description provided for @assignElse.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get assignElse;

  /// No description provided for @assignChange.
  ///
  /// In en, this message translates to:
  /// **'Change what it was'**
  String get assignChange;

  /// No description provided for @assignSay.
  ///
  /// In en, this message translates to:
  /// **'Say what it was'**
  String get assignSay;

  /// No description provided for @assignSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get assignSaved;

  /// No description provided for @assignReserveBecomes.
  ///
  /// In en, this message translates to:
  /// **'The reserve becomes {amount}.'**
  String assignReserveBecomes(String amount);

  /// No description provided for @assignWhichEvent.
  ///
  /// In en, this message translates to:
  /// **'Which event?'**
  String get assignWhichEvent;

  /// No description provided for @assignWhichPayment.
  ///
  /// In en, this message translates to:
  /// **'Which payment?'**
  String get assignWhichPayment;

  /// No description provided for @assignEventEffect.
  ///
  /// In en, this message translates to:
  /// **'Expected {planned}, spent {spent}'**
  String assignEventEffect(String planned, String spent);

  /// No description provided for @assignPaid.
  ///
  /// In en, this message translates to:
  /// **'The payment becomes paid'**
  String get assignPaid;

  /// No description provided for @assignPaidText.
  ///
  /// In en, this message translates to:
  /// **'Even if the amount differs from the plan.'**
  String get assignPaidText;

  /// No description provided for @assignMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose what it was.'**
  String get assignMissing;

  /// No description provided for @assignOneSide.
  ///
  /// In en, this message translates to:
  /// **'Only one side is visible'**
  String get assignOneSide;

  /// No description provided for @assignCameTo.
  ///
  /// In en, this message translates to:
  /// **'Came to the account'**
  String get assignCameTo;

  /// No description provided for @assignLeft.
  ///
  /// In en, this message translates to:
  /// **'Left the account'**
  String get assignLeft;

  /// No description provided for @assignOtherLater.
  ///
  /// In en, this message translates to:
  /// **'If the other side arrives later, both are merged into one transfer.'**
  String get assignOtherLater;

  /// No description provided for @assignRefused.
  ///
  /// In en, this message translates to:
  /// **'It could not be saved'**
  String get assignRefused;

  /// No description provided for @assignRefusedText.
  ///
  /// In en, this message translates to:
  /// **'The plan or the transaction has changed since. Go back and choose again.'**
  String get assignRefusedText;

  /// No description provided for @assignClosed.
  ///
  /// In en, this message translates to:
  /// **'It has paid a payment of a closed period'**
  String get assignClosed;

  /// No description provided for @assignClosedText.
  ///
  /// In en, this message translates to:
  /// **'What a closed period has counted stays.'**
  String get assignClosedText;

  /// No description provided for @transactionPeople.
  ///
  /// In en, this message translates to:
  /// **'for people / unexpected'**
  String get transactionPeople;

  /// No description provided for @transactionPayout.
  ///
  /// In en, this message translates to:
  /// **'payout'**
  String get transactionPayout;

  /// No description provided for @reviewDoneAs.
  ///
  /// In en, this message translates to:
  /// **'{amount}: {what}'**
  String reviewDoneAs(String amount, String what);

  /// No description provided for @assignFromLine.
  ///
  /// In en, this message translates to:
  /// **'{amount} from the line'**
  String assignFromLine(String amount);

  /// No description provided for @assignFromReserve.
  ///
  /// In en, this message translates to:
  /// **'{amount} from the reserve'**
  String assignFromReserve(String amount);

  /// No description provided for @assignUncovered.
  ///
  /// In en, this message translates to:
  /// **'{amount} not covered'**
  String assignUncovered(String amount);

  /// No description provided for @wordIsName.
  ///
  /// In en, this message translates to:
  /// **'“{word}” is a name: enter such transactions by hand, or paste another sample.'**
  String wordIsName(String word);

  /// No description provided for @assignPaymentsHidden.
  ///
  /// In en, this message translates to:
  /// **'Not in the list'**
  String get assignPaymentsHidden;

  /// No description provided for @assignPaymentsMarked.
  ///
  /// In en, this message translates to:
  /// **'Every payment is marked already'**
  String get assignPaymentsMarked;

  /// No description provided for @assignPaymentHidden.
  ///
  /// In en, this message translates to:
  /// **'{name}: {state}.'**
  String assignPaymentHidden(String name, String state);

  /// No description provided for @assignPaidElse.
  ///
  /// In en, this message translates to:
  /// **'Paid with another transaction'**
  String get assignPaidElse;

  /// No description provided for @assignPaymentsHiddenText.
  ///
  /// In en, this message translates to:
  /// **'To choose such a payment, mark it as unpaid in the Plan section first.'**
  String get assignPaymentsHiddenText;

  /// No description provided for @assignNothingToChoose.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to choose.'**
  String get assignNothingToChoose;

  /// No description provided for @sampleChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a notification'**
  String get sampleChoose;

  /// No description provided for @samplePaste.
  ///
  /// In en, this message translates to:
  /// **'Or paste a text'**
  String get samplePaste;

  /// No description provided for @savedTitle.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device'**
  String get savedTitle;

  /// No description provided for @savedDays.
  ///
  /// In en, this message translates to:
  /// **'The last 90 days.'**
  String get savedDays;

  /// No description provided for @savedMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get savedMore;

  /// No description provided for @templateRerun.
  ///
  /// In en, this message translates to:
  /// **'Save and run again on saved notifications'**
  String get templateRerun;

  /// No description provided for @rerunTitle.
  ///
  /// In en, this message translates to:
  /// **'Run again'**
  String get rerunTitle;

  /// No description provided for @rerunRunning.
  ///
  /// In en, this message translates to:
  /// **'Reading the saved notifications'**
  String get rerunRunning;

  /// No description provided for @rerunNew.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new transactions} =1{1 new transaction} other{{count} new transactions}}'**
  String rerunNew(int count);

  /// No description provided for @rerunText.
  ///
  /// In en, this message translates to:
  /// **'From notifications saved on this device over the last 90 days.'**
  String get rerunText;

  /// No description provided for @rerunWaiting.
  ///
  /// In en, this message translates to:
  /// **'Sent when there is a connection'**
  String get rerunWaiting;

  /// No description provided for @rerunLeft.
  ///
  /// In en, this message translates to:
  /// **'Left the review queue'**
  String get rerunLeft;

  /// No description provided for @rerunKnown.
  ///
  /// In en, this message translates to:
  /// **'Recorded before, not changed'**
  String get rerunKnown;

  /// No description provided for @rerunDismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismissed before, not changed'**
  String get rerunDismissed;

  /// No description provided for @rerunUnread.
  ///
  /// In en, this message translates to:
  /// **'Still unrecognized'**
  String get rerunUnread;

  /// No description provided for @rerunReview.
  ///
  /// In en, this message translates to:
  /// **'Go to review'**
  String get rerunReview;

  /// No description provided for @rerunDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get rerunDone;

  /// No description provided for @rerunBack.
  ///
  /// In en, this message translates to:
  /// **'Back to the template'**
  String get rerunBack;

  /// No description provided for @rerunNone.
  ///
  /// In en, this message translates to:
  /// **'There are no saved notifications on this device'**
  String get rerunNone;

  /// No description provided for @rerunNoneText.
  ///
  /// In en, this message translates to:
  /// **'Run the template again on the phone that caught them.'**
  String get rerunNoneText;

  /// No description provided for @rerunNotChosen.
  ///
  /// In en, this message translates to:
  /// **'This device does not read this app any more'**
  String get rerunNotChosen;

  /// No description provided for @rerunNotChosenText.
  ///
  /// In en, this message translates to:
  /// **'The template is saved. Nothing is recorded from the saved notifications until the app is read again.'**
  String get rerunNotChosenText;

  /// No description provided for @rerunNoAccount.
  ///
  /// In en, this message translates to:
  /// **'This app has no account'**
  String get rerunNoAccount;

  /// No description provided for @rerunNoAccountText.
  ///
  /// In en, this message translates to:
  /// **'The template is saved. Choose the account, then the saved notifications are read.'**
  String get rerunNoAccountText;

  /// No description provided for @rerunFailed.
  ///
  /// In en, this message translates to:
  /// **'Not everything was read'**
  String get rerunFailed;

  /// No description provided for @rerunFailedText.
  ///
  /// In en, this message translates to:
  /// **'What is recorded already stays, and nothing is recorded twice.'**
  String get rerunFailedText;

  /// No description provided for @unrecognizedTitle.
  ///
  /// In en, this message translates to:
  /// **'Unrecognized notification'**
  String get unrecognizedTitle;

  /// No description provided for @unrecognizedUnbound.
  ///
  /// In en, this message translates to:
  /// **'Not bound to an account'**
  String get unrecognizedUnbound;

  /// No description provided for @unrecognizedHere.
  ///
  /// In en, this message translates to:
  /// **'The text is only on this device.'**
  String get unrecognizedHere;

  /// No description provided for @unrecognizedGone.
  ///
  /// In en, this message translates to:
  /// **'The text is not on this device any more.'**
  String get unrecognizedGone;

  /// No description provided for @unrecognizedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Text on device {name}'**
  String unrecognizedElsewhere(String name);

  /// No description provided for @unrecognizedCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a template from this text'**
  String get unrecognizedCreate;

  /// No description provided for @unrecognizedCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct the template'**
  String get unrecognizedCorrect;

  /// No description provided for @unrecognizedDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get unrecognizedDismiss;

  /// No description provided for @unrecognizedEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter manually instead'**
  String get unrecognizedEnter;

  /// No description provided for @unrecognizedDismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismissed, nothing is recorded'**
  String get unrecognizedDismissed;

  /// No description provided for @unrecognizedEntered.
  ///
  /// In en, this message translates to:
  /// **'Entered by hand'**
  String get unrecognizedEntered;

  /// No description provided for @unrecognizedRun.
  ///
  /// In en, this message translates to:
  /// **'Save and run again'**
  String get unrecognizedRun;

  /// No description provided for @unrecognizedDismissTitle.
  ///
  /// In en, this message translates to:
  /// **'Dismiss the notification?'**
  String get unrecognizedDismissTitle;

  /// No description provided for @unrecognizedDismissExpense.
  ///
  /// In en, this message translates to:
  /// **'The expense will not be recorded. This cannot be undone.'**
  String get unrecognizedDismissExpense;

  /// No description provided for @unrecognizedDismissText.
  ///
  /// In en, this message translates to:
  /// **'Nothing will be recorded. This cannot be undone.'**
  String get unrecognizedDismissText;

  /// No description provided for @sources.
  ///
  /// In en, this message translates to:
  /// **'Bank notifications'**
  String get sources;

  /// No description provided for @sourcesNoneShort.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get sourcesNoneShort;

  /// No description provided for @sourcesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} app is read} other{{count} apps are read}}'**
  String sourcesCount(int count);

  /// No description provided for @sourcesAndroidShort.
  ///
  /// In en, this message translates to:
  /// **'Only on Android'**
  String get sourcesAndroidShort;

  /// No description provided for @sourcesThisPhone.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get sourcesThisPhone;

  /// No description provided for @sourcesNone.
  ///
  /// In en, this message translates to:
  /// **'No banking apps connected'**
  String get sourcesNone;

  /// No description provided for @sourcesNoneText.
  ///
  /// In en, this message translates to:
  /// **'Balances and purchases can come from the notifications of your bank.'**
  String get sourcesNoneText;

  /// No description provided for @sourcesConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get sourcesConnect;

  /// No description provided for @sourcesConnectAnother.
  ///
  /// In en, this message translates to:
  /// **'Connect another app'**
  String get sourcesConnectAnother;

  /// No description provided for @sourcesOff.
  ///
  /// In en, this message translates to:
  /// **'Bank notifications are not being read'**
  String get sourcesOff;

  /// No description provided for @sourcesOffText.
  ///
  /// In en, this message translates to:
  /// **'Vektor has no access to notifications on this phone.'**
  String get sourcesOffText;

  /// No description provided for @sourcesRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get sourcesRestore;

  /// No description provided for @sourcesEachPhone.
  ///
  /// In en, this message translates to:
  /// **'Each phone has its own list of apps.'**
  String get sourcesEachPhone;

  /// No description provided for @sourcesAndroid.
  ///
  /// In en, this message translates to:
  /// **'Auto-entry from notifications is available only on Android'**
  String get sourcesAndroid;

  /// No description provided for @sourcesAndroidText.
  ///
  /// In en, this message translates to:
  /// **'On this device you can import a statement or add transactions by hand. What Vektor reads on an Android phone shows up here too.'**
  String get sourcesAndroidText;

  /// No description provided for @sourceRead.
  ///
  /// In en, this message translates to:
  /// **'read'**
  String get sourceRead;

  /// No description provided for @sourceNotRead.
  ///
  /// In en, this message translates to:
  /// **'not read'**
  String get sourceNotRead;

  /// No description provided for @sourceLast.
  ///
  /// In en, this message translates to:
  /// **'Last notification'**
  String get sourceLast;

  /// No description provided for @sourceNever.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get sourceNever;

  /// No description provided for @silenceTitle.
  ///
  /// In en, this message translates to:
  /// **'No notifications from {app} for {count, plural, =1{1 day} other{{count} days}}'**
  String silenceTitle(String app, int count);

  /// No description provided for @silenceText.
  ///
  /// In en, this message translates to:
  /// **'Check access or enter the balance.'**
  String get silenceText;

  /// No description provided for @silenceCheck.
  ///
  /// In en, this message translates to:
  /// **'Check access'**
  String get silenceCheck;

  /// No description provided for @silenceHide.
  ///
  /// In en, this message translates to:
  /// **'Hide until the next notification'**
  String get silenceHide;

  /// No description provided for @silenceHidden.
  ///
  /// In en, this message translates to:
  /// **'The warning about silence is hidden until the next notification.'**
  String get silenceHidden;

  /// No description provided for @sourceSilent.
  ///
  /// In en, this message translates to:
  /// **'silent for {count, plural, =1{1 day} other{{count} days}}'**
  String sourceSilent(int count);

  /// No description provided for @sourceSilenceDays.
  ///
  /// In en, this message translates to:
  /// **'Warn if silent for'**
  String get sourceSilenceDays;

  /// No description provided for @sourceDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String sourceDays(int count);

  /// No description provided for @crowdedTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove the notifications of {app}'**
  String crowdedTitle(String app);

  /// No description provided for @crowdedText.
  ///
  /// In en, this message translates to:
  /// **'{count} of them are on the phone. Swipe them away in the notification shade. Android keeps no more than 50 of one app: purchases over that are lost.'**
  String crowdedText(int count);

  /// No description provided for @sourceNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Not bound to an account'**
  String get sourceNoAccount;

  /// No description provided for @sourceNoAccountText.
  ///
  /// In en, this message translates to:
  /// **'Its notifications wait in review until you choose the account.'**
  String get sourceNoAccountText;

  /// No description provided for @sourceNoTemplate.
  ///
  /// In en, this message translates to:
  /// **'no template yet'**
  String get sourceNoTemplate;

  /// No description provided for @sourceGone.
  ///
  /// In en, this message translates to:
  /// **'This app is not on the phone any more.'**
  String get sourceGone;

  /// No description provided for @sourceDroppedText.
  ///
  /// In en, this message translates to:
  /// **'They looked like a message with a one-time code, or had the words that the template skips. Their texts are not kept. If a payment is missing, enter it by hand.'**
  String get sourceDroppedText;

  /// No description provided for @sourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification source'**
  String get sourceTitle;

  /// No description provided for @sourceAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get sourceAccount;

  /// No description provided for @sourceTemplate.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get sourceTemplate;

  /// No description provided for @sourceTemplateNone.
  ///
  /// In en, this message translates to:
  /// **'Without a template'**
  String get sourceTemplateNone;

  /// No description provided for @sourceTemplateNoneText.
  ///
  /// In en, this message translates to:
  /// **'Its notifications come to review. Make a template from the first one, and the next ones are read by themselves.'**
  String get sourceTemplateNoneText;

  /// No description provided for @sourceTemplateSame.
  ///
  /// In en, this message translates to:
  /// **'The template of this app'**
  String get sourceTemplateSame;

  /// No description provided for @sourceTemplateNumber.
  ///
  /// In en, this message translates to:
  /// **'Template {number}'**
  String sourceTemplateNumber(int number);

  /// No description provided for @sourceConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get sourceConnected;

  /// No description provided for @sourceAccountMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the account.'**
  String get sourceAccountMissing;

  /// No description provided for @sourceChooseAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose the account'**
  String get sourceChooseAccount;

  /// No description provided for @sourceSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get sourceSaved;

  /// No description provided for @sourceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop reading this app'**
  String get sourceStop;

  /// No description provided for @sourceStopTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop reading this app?'**
  String get sourceStopTitle;

  /// No description provided for @sourceStopText.
  ///
  /// In en, this message translates to:
  /// **'Its new notifications will not be read. Recorded transactions stay. The saved texts stay on this phone until they are 90 days old.'**
  String get sourceStopText;

  /// No description provided for @sourceStopAction.
  ///
  /// In en, this message translates to:
  /// **'Stop reading'**
  String get sourceStopAction;

  /// No description provided for @sourceStopped.
  ///
  /// In en, this message translates to:
  /// **'The app is not read any more'**
  String get sourceStopped;

  /// No description provided for @connectRead.
  ///
  /// In en, this message translates to:
  /// **'What the app will read'**
  String get connectRead;

  /// No description provided for @connectReadChosen.
  ///
  /// In en, this message translates to:
  /// **'Only notifications of the banking apps you choose.'**
  String get connectReadChosen;

  /// No description provided for @connectReadHere.
  ///
  /// In en, this message translates to:
  /// **'They are parsed on this phone.'**
  String get connectReadHere;

  /// No description provided for @connectReadKept.
  ///
  /// In en, this message translates to:
  /// **'The original text stays only on this phone, for 90 days.'**
  String get connectReadKept;

  /// No description provided for @connectReadServer.
  ///
  /// In en, this message translates to:
  /// **'The server gets parsed transactions and which apps are read: their names and packages. For an unrecognized notification it gets only a mark, without the text.'**
  String get connectReadServer;

  /// No description provided for @connectNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get connectNotNow;

  /// No description provided for @connectOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open the settings'**
  String get connectOpenSettings;

  /// No description provided for @connectDone.
  ///
  /// In en, this message translates to:
  /// **'Done, continue'**
  String get connectDone;

  /// No description provided for @connectRestricted.
  ///
  /// In en, this message translates to:
  /// **'Allow restricted settings'**
  String get connectRestricted;

  /// No description provided for @connectRestricted1.
  ///
  /// In en, this message translates to:
  /// **'Open the page of this app in the phone settings.'**
  String get connectRestricted1;

  /// No description provided for @connectRestricted2.
  ///
  /// In en, this message translates to:
  /// **'Tap the three dots at the top.'**
  String get connectRestricted2;

  /// No description provided for @connectRestricted3.
  ///
  /// In en, this message translates to:
  /// **'Choose “Allow restricted settings”.'**
  String get connectRestricted3;

  /// No description provided for @connectRestrictedWhy.
  ///
  /// In en, this message translates to:
  /// **'Why this is needed'**
  String get connectRestrictedWhy;

  /// No description provided for @connectRestrictedWhyText.
  ///
  /// In en, this message translates to:
  /// **'The app was installed from a file, not from a store.'**
  String get connectRestrictedWhyText;

  /// No description provided for @connectRestrictedNone.
  ///
  /// In en, this message translates to:
  /// **'Is there no such item?'**
  String get connectRestrictedNone;

  /// No description provided for @connectRestrictedNoneText.
  ///
  /// In en, this message translates to:
  /// **'Go on to the next step. If the phone does not let you switch Vektor on there, come back: the item appears after that.'**
  String get connectRestrictedNoneText;

  /// No description provided for @connectAccess.
  ///
  /// In en, this message translates to:
  /// **'Give access to notifications'**
  String get connectAccess;

  /// No description provided for @connectAccess1.
  ///
  /// In en, this message translates to:
  /// **'Open the list of apps with notification access.'**
  String get connectAccess1;

  /// No description provided for @connectAccess2.
  ///
  /// In en, this message translates to:
  /// **'Switch on Vektor.'**
  String get connectAccess2;

  /// No description provided for @connectAccess3.
  ///
  /// In en, this message translates to:
  /// **'Come back here.'**
  String get connectAccess3;

  /// No description provided for @connectAccessWarning.
  ///
  /// In en, this message translates to:
  /// **'The phone will warn you'**
  String get connectAccessWarning;

  /// No description provided for @connectAccessWarningText.
  ///
  /// In en, this message translates to:
  /// **'It says that Vektor could read all notifications. Vektor reads and keeps only those of the apps you choose. You can take the access back in the same list at any time.'**
  String get connectAccessWarningText;

  /// No description provided for @connectNotGranted.
  ///
  /// In en, this message translates to:
  /// **'Access not granted'**
  String get connectNotGranted;

  /// No description provided for @connectNotGrantedText.
  ///
  /// In en, this message translates to:
  /// **'The setup stopped at this step. Switch on Vektor in the list. If the phone does not allow it, allow restricted settings first.'**
  String get connectNotGrantedText;

  /// No description provided for @connectGranted.
  ///
  /// In en, this message translates to:
  /// **'Access granted'**
  String get connectGranted;

  /// No description provided for @connectGrantedText.
  ///
  /// In en, this message translates to:
  /// **'Now the phone must not put the app to sleep.'**
  String get connectGrantedText;

  /// No description provided for @connectCheckText.
  ///
  /// In en, this message translates to:
  /// **'Vektor can read the notifications. Check the rest too.'**
  String get connectCheckText;

  /// No description provided for @connectCheck1.
  ///
  /// In en, this message translates to:
  /// **'Notifications are switched on in the app of the bank and for it in the settings of the phone.'**
  String get connectCheck1;

  /// No description provided for @connectCheck2.
  ///
  /// In en, this message translates to:
  /// **'The phone does not put Vektor to sleep: battery optimization is off for it, autostart is allowed.'**
  String get connectCheck2;

  /// No description provided for @connectCheck3.
  ///
  /// In en, this message translates to:
  /// **'If you do not use this card, hide the warning until the next notification.'**
  String get connectCheck3;

  /// No description provided for @connectOpenVektor.
  ///
  /// In en, this message translates to:
  /// **'Open the settings of Vektor'**
  String get connectOpenVektor;

  /// No description provided for @connectAwake.
  ///
  /// In en, this message translates to:
  /// **'Keep the app awake'**
  String get connectAwake;

  /// No description provided for @connectAwake1.
  ///
  /// In en, this message translates to:
  /// **'Switch off battery optimization for Vektor.'**
  String get connectAwake1;

  /// No description provided for @connectAwake2.
  ///
  /// In en, this message translates to:
  /// **'Allow autostart, if your phone has this setting.'**
  String get connectAwake2;

  /// No description provided for @connectAwakeHint.
  ///
  /// In en, this message translates to:
  /// **'Where to find it'**
  String get connectAwakeHint;

  /// No description provided for @connectAwakeHintText.
  ///
  /// In en, this message translates to:
  /// **'Usually: Battery, “Unrestricted”.\nXiaomi, Redmi, POCO: “Autostart”, and Battery saver, “No restrictions”.\nHuawei, Honor: Battery, App launch, manage manually.'**
  String get connectAwakeHintText;

  /// No description provided for @connectChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose banking apps'**
  String get connectChoose;

  /// No description provided for @connectChooseNone.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one app.'**
  String get connectChooseNone;

  /// No description provided for @connectAppMissing.
  ///
  /// In en, this message translates to:
  /// **'Is your bank not in the list? Install its app on this phone and sign in to it first.'**
  String get connectAppMissing;

  /// No description provided for @connectAppsFailed.
  ///
  /// In en, this message translates to:
  /// **'The list of apps could not be read'**
  String get connectAppsFailed;

  /// No description provided for @connectAccountOf.
  ///
  /// In en, this message translates to:
  /// **'Choose the account of {app}.'**
  String connectAccountOf(String app);

  /// No description provided for @connectAsks.
  ///
  /// In en, this message translates to:
  /// **'Then the phone may ask whether Vektor may show notifications. That is only to warn you when a bank goes silent. Everything else works without it.'**
  String get connectAsks;

  /// No description provided for @connectReadApps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Read {count} app} other{Read {count} apps}}'**
  String connectReadApps(int count);

  /// No description provided for @setupNotifications.
  ///
  /// In en, this message translates to:
  /// **'Let the balance update itself'**
  String get setupNotifications;

  /// No description provided for @setupNotificationsText.
  ///
  /// In en, this message translates to:
  /// **'The app can read the notifications of your bank. Everyday purchases then need no entry at all.'**
  String get setupNotificationsText;

  /// No description provided for @setupNotificationsNote.
  ///
  /// In en, this message translates to:
  /// **'Only the apps you choose, and the texts stay on this phone. You can do it later: “More”, “Bank notifications”.'**
  String get setupNotificationsNote;

  /// No description provided for @setupNotificationsConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect notifications'**
  String get setupNotificationsConnect;

  /// No description provided for @setupNotificationsSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get setupNotificationsSkip;

  /// No description provided for @sourceDropped.
  ///
  /// In en, this message translates to:
  /// **'Notifications skipped in 90 days: {count}'**
  String sourceDropped(int count);

  /// No description provided for @sourceDroppedShort.
  ///
  /// In en, this message translates to:
  /// **'codes and skipped words'**
  String get sourceDroppedShort;

  /// No description provided for @sourceGoneText.
  ///
  /// In en, this message translates to:
  /// **'If you do not need it, choose “Stop reading this app”.'**
  String get sourceGoneText;

  /// No description provided for @sourcesNoAccess.
  ///
  /// In en, this message translates to:
  /// **'No access'**
  String get sourcesNoAccess;

  /// No description provided for @sourcesSavedNoAccess.
  ///
  /// In en, this message translates to:
  /// **'Saved. Vektor has no access to notifications'**
  String get sourcesSavedNoAccess;

  /// No description provided for @sourcesAccessLeft.
  ///
  /// In en, this message translates to:
  /// **'Vektor still has access to notifications'**
  String get sourcesAccessLeft;

  /// No description provided for @sourcesAccessLeftText.
  ///
  /// In en, this message translates to:
  /// **'Without chosen apps nothing is read. To take the access back, switch Vektor off in the list on the phone.'**
  String get sourcesAccessLeftText;

  /// No description provided for @statementTitle.
  ///
  /// In en, this message translates to:
  /// **'Import a statement'**
  String get statementTitle;

  /// No description provided for @statementEntryText.
  ///
  /// In en, this message translates to:
  /// **'Transactions from a file of your bank'**
  String get statementEntryText;

  /// No description provided for @statementChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose the file from your bank'**
  String get statementChoose;

  /// No description provided for @statementFormats.
  ///
  /// In en, this message translates to:
  /// **'CSV, PDF, PDF with attachments or a signed .p7s file. At most 20 MB and 10,000 lines.'**
  String get statementFormats;

  /// No description provided for @statementAccount.
  ///
  /// In en, this message translates to:
  /// **'Transactions go to the account'**
  String get statementAccount;

  /// No description provided for @statementChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get statementChooseFile;

  /// No description provided for @statementPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The file stays on this device'**
  String get statementPrivacy;

  /// No description provided for @statementPrivacyText.
  ///
  /// In en, this message translates to:
  /// **'Only transactions with their whole texts, the balance and the file name go to the server. There can be names and account numbers in them.'**
  String get statementPrivacyText;

  /// No description provided for @statementBefore.
  ///
  /// In en, this message translates to:
  /// **'Imported before'**
  String get statementBefore;

  /// No description provided for @statementLines.
  ///
  /// In en, this message translates to:
  /// **'{date}, {count, plural, =1{1 line} other{{count} lines}}'**
  String statementLines(String date, int count);

  /// No description provided for @statementOffline.
  ///
  /// In en, this message translates to:
  /// **'Import works when the connection is back.'**
  String get statementOffline;

  /// No description provided for @statementChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get statementChange;

  /// No description provided for @statementChangeSpoken.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get statementChangeSpoken;

  /// No description provided for @statementReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the file'**
  String get statementReading;

  /// No description provided for @statementReadingText.
  ///
  /// In en, this message translates to:
  /// **'A large file can take up to a minute.'**
  String get statementReadingText;

  /// No description provided for @statementCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get statementCancel;

  /// No description provided for @statementPassword.
  ///
  /// In en, this message translates to:
  /// **'Password of the file'**
  String get statementPassword;

  /// No description provided for @statementPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'It is not saved: you enter it for each import.'**
  String get statementPasswordHint;

  /// No description provided for @statementPasswordWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong password. Nothing was recorded.'**
  String get statementPasswordWrong;

  /// No description provided for @statementPasswordMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter the password.'**
  String get statementPasswordMissing;

  /// No description provided for @statementPasswordOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the file'**
  String get statementPasswordOpen;

  /// No description provided for @statementNoTemplate.
  ///
  /// In en, this message translates to:
  /// **'No template fits this file'**
  String get statementNoTemplate;

  /// No description provided for @statementNoTemplateText.
  ///
  /// In en, this message translates to:
  /// **'Choose the one to read it with.'**
  String get statementNoTemplateText;

  /// No description provided for @statementNoTemplates.
  ///
  /// In en, this message translates to:
  /// **'A template says in which column the date, the amount and the name are. You have none for statements yet.'**
  String get statementNoTemplates;

  /// No description provided for @statementTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File too large: at most 20 MB and 10,000 lines, export a shorter period'**
  String get statementTooLarge;

  /// No description provided for @statementNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing was recorded.'**
  String get statementNothing;

  /// No description provided for @statementUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not read the file: {reason}'**
  String statementUnreadable(String reason);

  /// No description provided for @statementReasonTooLarge.
  ///
  /// In en, this message translates to:
  /// **'there is too much inside it'**
  String get statementReasonTooLarge;

  /// No description provided for @statementReasonTimeout.
  ///
  /// In en, this message translates to:
  /// **'it takes too long'**
  String get statementReasonTimeout;

  /// No description provided for @statementReasonDamaged.
  ///
  /// In en, this message translates to:
  /// **'it is damaged'**
  String get statementReasonDamaged;

  /// No description provided for @statementReasonFailed.
  ///
  /// In en, this message translates to:
  /// **'the app could not open it'**
  String get statementReasonFailed;

  /// No description provided for @statementReasonProtection.
  ///
  /// In en, this message translates to:
  /// **'the app does not know this kind of protection'**
  String get statementReasonProtection;

  /// No description provided for @statementReasonNoContent.
  ///
  /// In en, this message translates to:
  /// **'there is a signature in it, but no statement'**
  String get statementReasonNoContent;

  /// No description provided for @statementReasonTemplate.
  ///
  /// In en, this message translates to:
  /// **'the template is for another file'**
  String get statementReasonTemplate;

  /// No description provided for @statementAlready.
  ///
  /// In en, this message translates to:
  /// **'This file was already imported on {date}'**
  String statementAlready(String date);

  /// No description provided for @statementAlreadyText.
  ///
  /// In en, this message translates to:
  /// **'No new transactions will appear.'**
  String get statementAlreadyText;

  /// No description provided for @statementSignature.
  ///
  /// In en, this message translates to:
  /// **'Signature invalid'**
  String get statementSignature;

  /// No description provided for @statementSignatureText.
  ///
  /// In en, this message translates to:
  /// **'The file may have been changed after the bank signed it.'**
  String get statementSignatureText;

  /// No description provided for @statementUnverified.
  ///
  /// In en, this message translates to:
  /// **'The signature cannot be checked'**
  String get statementUnverified;

  /// No description provided for @statementSignatureUnknown.
  ///
  /// In en, this message translates to:
  /// **'The app does not know this kind of signature.'**
  String get statementSignatureUnknown;

  /// No description provided for @statementSignatureWeak.
  ///
  /// In en, this message translates to:
  /// **'It is of an old kind that can be forged.'**
  String get statementSignatureWeak;

  /// No description provided for @statementSignatureNobody.
  ///
  /// In en, this message translates to:
  /// **'The file does not say whose signature it is.'**
  String get statementSignatureNobody;

  /// No description provided for @statementSignatureNone.
  ///
  /// In en, this message translates to:
  /// **'The file looks like a signed one, but nobody has signed it.'**
  String get statementSignatureNone;

  /// No description provided for @statementAnyway.
  ///
  /// In en, this message translates to:
  /// **'Read it anyway'**
  String get statementAnyway;

  /// No description provided for @statementCheck.
  ///
  /// In en, this message translates to:
  /// **'Check the statement'**
  String get statementCheck;

  /// No description provided for @statementChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking'**
  String get statementChecking;

  /// No description provided for @statementRead.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{line read} other{lines read}}'**
  String statementRead(int count);

  /// No description provided for @statementUnread.
  ///
  /// In en, this message translates to:
  /// **'not read'**
  String get statementUnread;

  /// No description provided for @statementPeriod.
  ///
  /// In en, this message translates to:
  /// **'{account}, {from} to {to}'**
  String statementPeriod(String account, String from, String to);

  /// No description provided for @statementTotal.
  ///
  /// In en, this message translates to:
  /// **'New ones add up to {amount}'**
  String statementTotal(String amount);

  /// No description provided for @statementNew.
  ///
  /// In en, this message translates to:
  /// **'New {count}'**
  String statementNew(int count);

  /// No description provided for @statementNewNote.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{They will be recorded.} =1{They will be recorded. 1 of them will wait in “Review”.} other{They will be recorded. {count} of them will wait in “Review”.}}'**
  String statementNewNote(int count);

  /// No description provided for @statementNoNew.
  ///
  /// In en, this message translates to:
  /// **'There is nothing new in the file.'**
  String get statementNoNew;

  /// No description provided for @statementKnown.
  ///
  /// In en, this message translates to:
  /// **'Known {count}'**
  String statementKnown(int count);

  /// No description provided for @statementKnownNote.
  ///
  /// In en, this message translates to:
  /// **'They were recorded before and will not be added again.'**
  String get statementKnownNote;

  /// No description provided for @statementSame.
  ///
  /// In en, this message translates to:
  /// **'Same? {count}'**
  String statementSame(int count);

  /// No description provided for @statementSameNote.
  ///
  /// In en, this message translates to:
  /// **'They look like transactions that you have already. After the import say in “Review” whether they are the same.'**
  String get statementSameNote;

  /// No description provided for @statementHold.
  ///
  /// In en, this message translates to:
  /// **'Was on hold {count}'**
  String statementHold(int count);

  /// No description provided for @statementHoldNote.
  ///
  /// In en, this message translates to:
  /// **'The bank held this money before and has posted it now. After the import say in “Review” whether it is the same.'**
  String get statementHoldNote;

  /// No description provided for @statementMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Show {count} more}}'**
  String statementMore(int count);

  /// No description provided for @statementLeftOut.
  ///
  /// In en, this message translates to:
  /// **'Not read, will be left out'**
  String get statementLeftOut;

  /// No description provided for @statementLine.
  ///
  /// In en, this message translates to:
  /// **'line {number}: {reason}'**
  String statementLine(int number, String reason);

  /// No description provided for @statementLineNoAmount.
  ///
  /// In en, this message translates to:
  /// **'no amount'**
  String get statementLineNoAmount;

  /// No description provided for @statementLineZero.
  ///
  /// In en, this message translates to:
  /// **'the amount is 0'**
  String get statementLineZero;

  /// No description provided for @statementLineCurrency.
  ///
  /// In en, this message translates to:
  /// **'another currency'**
  String get statementLineCurrency;

  /// No description provided for @statementLineNoDate.
  ///
  /// In en, this message translates to:
  /// **'date not recognized'**
  String get statementLineNoDate;

  /// No description provided for @statementLineCells.
  ///
  /// In en, this message translates to:
  /// **'the columns have moved, so the amount is not clear'**
  String get statementLineCells;

  /// No description provided for @statementLineBalance.
  ///
  /// In en, this message translates to:
  /// **'the balance after it does not match, the amount can be wrong'**
  String get statementLineBalance;

  /// No description provided for @statementLineFuture.
  ///
  /// In en, this message translates to:
  /// **'the date is in the future'**
  String get statementLineFuture;

  /// No description provided for @statementBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance at the end of {date}: {amount}'**
  String statementBalance(String date, String amount);

  /// No description provided for @statementBalanceNote.
  ///
  /// In en, this message translates to:
  /// **'If it is the newest balance of the account, the app counts from it. A difference that it cannot explain goes to everyday spending, a large one to “Review”.'**
  String get statementBalanceNote;

  /// No description provided for @statementNoBalance.
  ///
  /// In en, this message translates to:
  /// **'There is no balance in the file'**
  String get statementNoBalance;

  /// No description provided for @statementNoBalanceNote.
  ///
  /// In en, this message translates to:
  /// **'What is on the account changes only by new transactions that are later than its last balance.'**
  String get statementNoBalanceNote;

  /// No description provided for @statementImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get statementImport;

  /// No description provided for @statementImportRest.
  ///
  /// In en, this message translates to:
  /// **'Import the rest'**
  String get statementImportRest;

  /// No description provided for @statementImporting.
  ///
  /// In en, this message translates to:
  /// **'Importing'**
  String get statementImporting;

  /// No description provided for @statementMaybe.
  ///
  /// In en, this message translates to:
  /// **'The statement may have been imported already. Try again: nothing will be recorded twice.'**
  String get statementMaybe;

  /// No description provided for @statementLeave.
  ///
  /// In en, this message translates to:
  /// **'The statement may have been imported already'**
  String get statementLeave;

  /// No description provided for @statementLeaveText.
  ///
  /// In en, this message translates to:
  /// **'When there is a connection, look for the file in “Imported before”.'**
  String get statementLeaveText;

  /// No description provided for @statementEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to import'**
  String get statementEmpty;

  /// No description provided for @statementEmptyText.
  ///
  /// In en, this message translates to:
  /// **'The template has found no transactions in this file.'**
  String get statementEmptyText;

  /// No description provided for @statementAllIncome.
  ///
  /// In en, this message translates to:
  /// **'Every amount is an income'**
  String get statementAllIncome;

  /// No description provided for @statementAllIncomeText.
  ///
  /// In en, this message translates to:
  /// **'If something was spent here, the template reads the file wrongly: do not import it.'**
  String get statementAllIncomeText;

  /// No description provided for @statementStatus.
  ///
  /// In en, this message translates to:
  /// **'The file has the column “{name}”'**
  String statementStatus(String name);

  /// No description provided for @statementStatusText.
  ///
  /// In en, this message translates to:
  /// **'The app does not look at it: every line is imported as a finished transaction. Check that none of them was declined or is still waiting.'**
  String get statementStatusText;

  /// No description provided for @statementOthers.
  ///
  /// In en, this message translates to:
  /// **'There are several statements in the file'**
  String get statementOthers;

  /// No description provided for @statementOthersText.
  ///
  /// In en, this message translates to:
  /// **'Only the first one was read.'**
  String get statementOthersText;

  /// No description provided for @statementNoYear.
  ///
  /// In en, this message translates to:
  /// **'The dates in the file have no year'**
  String get statementNoYear;

  /// No description provided for @statementNoYearText.
  ///
  /// In en, this message translates to:
  /// **'The app takes the last year that fits. If the statement is older, do not import it.'**
  String get statementNoYearText;

  /// No description provided for @statementDone.
  ///
  /// In en, this message translates to:
  /// **'Import finished'**
  String get statementDone;

  /// No description provided for @statementRecorded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new transactions} =1{1 transaction recorded} other{{count} transactions recorded}}'**
  String statementRecorded(int count);

  /// No description provided for @statementKnownDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 was known already.} other{{count} were known already.}}'**
  String statementKnownDone(int count);

  /// No description provided for @statementDoneText.
  ///
  /// In en, this message translates to:
  /// **'You see them in the history of the account.'**
  String get statementDoneText;

  /// No description provided for @statementReview.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction to review} other{{count} transactions to review}}'**
  String statementReview(int count);

  /// No description provided for @statementReviewSame.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 possible duplicate to review} other{{count} possible duplicates to review}}'**
  String statementReviewSame(int count);

  /// No description provided for @statementReviewHold.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hold and its posting to review} other{{count} holds and their postings to review}}'**
  String statementReviewHold(int count);

  /// No description provided for @statementBalanceOn.
  ///
  /// In en, this message translates to:
  /// **'Balance on {date}'**
  String statementBalanceOn(String date);

  /// No description provided for @statementUnreadLines.
  ///
  /// In en, this message translates to:
  /// **'Lines not read'**
  String get statementUnreadLines;

  /// No description provided for @statementToFeed.
  ///
  /// In en, this message translates to:
  /// **'To the feed'**
  String get statementToFeed;

  /// No description provided for @statementAgain.
  ///
  /// In en, this message translates to:
  /// **'Import another file'**
  String get statementAgain;

  /// No description provided for @statementSizeKb.
  ///
  /// In en, this message translates to:
  /// **'{size} KB'**
  String statementSizeKb(int size);

  /// No description provided for @statementSizeMb.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String statementSizeMb(int size);

  /// No description provided for @statementSaved.
  ///
  /// In en, this message translates to:
  /// **'What the server saves with the import'**
  String get statementSaved;

  /// No description provided for @statementSavedText.
  ///
  /// In en, this message translates to:
  /// **'The texts of the lines that were read, also with names and account numbers, the numbers that the bank gives them, the balance, the file name “{name}”, the first and the last day, the number of lines, and a fingerprint of the file, by which the same file is known again. The file itself is not sent.'**
  String statementSavedText(String name);

  /// No description provided for @statementLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave the import?'**
  String get statementLeaveTitle;

  /// No description provided for @statementLeftOutText.
  ///
  /// In en, this message translates to:
  /// **'If these are transactions, enter them by hand.'**
  String get statementLeftOutText;

  /// No description provided for @statementBalanceNew.
  ///
  /// In en, this message translates to:
  /// **'Now the account has {now}. After the import the app counts from {amount} at the end of {date}. A difference that it cannot explain goes to everyday spending, a large one to “Review”.'**
  String statementBalanceNew(String now, String amount, String date);

  /// No description provided for @statementBalanceOld.
  ///
  /// In en, this message translates to:
  /// **'The account has a newer balance, so the import does not change it: {now}.'**
  String statementBalanceOld(String now);

  /// No description provided for @statementBalanceKept.
  ///
  /// In en, this message translates to:
  /// **'The import does not change the balance of the account: {now}.'**
  String statementBalanceKept(String now);

  /// No description provided for @statementBalanceLater.
  ///
  /// In en, this message translates to:
  /// **'Now the account has {now}. Only the new transactions after {date} change it.'**
  String statementBalanceLater(String now, String date);

  /// No description provided for @statementWasLeftOut.
  ///
  /// In en, this message translates to:
  /// **'Not read and not imported'**
  String get statementWasLeftOut;

  /// No description provided for @statementUnchecked.
  ///
  /// In en, this message translates to:
  /// **'The statement is not checked yet'**
  String get statementUnchecked;

  /// No description provided for @statementUncheckedText.
  ///
  /// In en, this message translates to:
  /// **'Press “Try again” to see what is new in it.'**
  String get statementUncheckedText;

  /// No description provided for @templateForNotifications.
  ///
  /// In en, this message translates to:
  /// **'For notifications'**
  String get templateForNotifications;

  /// No description provided for @templateForNotificationsText.
  ///
  /// In en, this message translates to:
  /// **'The app reads them on this phone'**
  String get templateForNotificationsText;

  /// No description provided for @templateForStatements.
  ///
  /// In en, this message translates to:
  /// **'For statements'**
  String get templateForStatements;

  /// No description provided for @templateForStatementsText.
  ///
  /// In en, this message translates to:
  /// **'CSV or PDF files from the bank'**
  String get templateForStatementsText;

  /// No description provided for @templateOfStatements.
  ///
  /// In en, this message translates to:
  /// **'Template for statements'**
  String get templateOfStatements;

  /// No description provided for @templateStatementRow.
  ///
  /// In en, this message translates to:
  /// **'Statements, {type}'**
  String templateStatementRow(String type);

  /// No description provided for @statementCreateTemplate.
  ///
  /// In en, this message translates to:
  /// **'Create a template'**
  String get statementCreateTemplate;

  /// No description provided for @statementFixTemplate.
  ///
  /// In en, this message translates to:
  /// **'Fix the template'**
  String get statementFixTemplate;

  /// No description provided for @statementSampleTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a statement'**
  String get statementSampleTitle;

  /// No description provided for @statementSampleText.
  ///
  /// In en, this message translates to:
  /// **'Take any statement of this bank: the template is made with it, and you see at once what is read from it.'**
  String get statementSampleText;

  /// No description provided for @statementSamplePrivate.
  ///
  /// In en, this message translates to:
  /// **'Only the template is saved: where the date, the amount and the name are, and what the file is recognized by.'**
  String get statementSamplePrivate;

  /// No description provided for @statementSampleNoText.
  ///
  /// In en, this message translates to:
  /// **'There is no text in this file'**
  String get statementSampleNoText;

  /// No description provided for @statementSampleNoTextHint.
  ///
  /// In en, this message translates to:
  /// **'It may be a scan. Download the statement from the bank as CSV or PDF.'**
  String get statementSampleNoTextHint;

  /// No description provided for @statementSampleNone.
  ///
  /// In en, this message translates to:
  /// **'Choose a statement to see what is read from it.'**
  String get statementSampleNone;

  /// No description provided for @statementSampleChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a sample file'**
  String get statementSampleChoose;

  /// No description provided for @statementSampleAnother.
  ///
  /// In en, this message translates to:
  /// **'Another sample file'**
  String get statementSampleAnother;

  /// No description provided for @statementTrialMissing.
  ///
  /// In en, this message translates to:
  /// **'Fill in the marked fields to see what is read.'**
  String get statementTrialMissing;

  /// No description provided for @statementTrialLines.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get statementTrialLines;

  /// No description provided for @statementTrialCount.
  ///
  /// In en, this message translates to:
  /// **'{read} read, {unread} not read'**
  String statementTrialCount(int read, int unread);

  /// No description provided for @statementTrialReason.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 line} other{{count} lines}}: {reason}'**
  String statementTrialReason(int count, String reason);

  /// No description provided for @statementTrialBalanceOn.
  ///
  /// In en, this message translates to:
  /// **'Balance on {date}'**
  String statementTrialBalanceOn(String date);

  /// No description provided for @statementTrialNoBalance.
  ///
  /// In en, this message translates to:
  /// **'not read'**
  String get statementTrialNoBalance;

  /// No description provided for @statementTrialOther.
  ///
  /// In en, this message translates to:
  /// **'The template would not find this file'**
  String get statementTrialOther;

  /// No description provided for @statementTrialOtherText.
  ///
  /// In en, this message translates to:
  /// **'Check what the file is recognized by.'**
  String get statementTrialOtherText;

  /// No description provided for @statementTrialBalance.
  ///
  /// In en, this message translates to:
  /// **'The column of the balance may not fit'**
  String get statementTrialBalance;

  /// No description provided for @statementTrialBalanceText.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Without it 1 line is read.} other{Without it {count} lines are read.}} The balance of the account will not be taken from the file then.'**
  String statementTrialBalanceText(int count);

  /// No description provided for @statementTrialBalanceOff.
  ///
  /// In en, this message translates to:
  /// **'Do not read the balance'**
  String get statementTrialBalanceOff;

  /// No description provided for @statementTrialAllIncomeText.
  ///
  /// In en, this message translates to:
  /// **'If something was spent here, change what a minus means or choose another column.'**
  String get statementTrialAllIncomeText;

  /// No description provided for @statementFormNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing is read from this file yet.'**
  String get statementFormNothing;

  /// No description provided for @statementFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name in the list'**
  String get statementFieldName;

  /// No description provided for @statementFieldNameHint.
  ///
  /// In en, this message translates to:
  /// **'For example, the name of the bank. It does not get into an exported file.'**
  String get statementFieldNameHint;

  /// No description provided for @statementFieldNameWrong.
  ///
  /// In en, this message translates to:
  /// **'This name is too long.'**
  String get statementFieldNameWrong;

  /// No description provided for @statementFieldType.
  ///
  /// In en, this message translates to:
  /// **'File type'**
  String get statementFieldType;

  /// No description provided for @statementFieldHeader.
  ///
  /// In en, this message translates to:
  /// **'Recognize by the header'**
  String get statementFieldHeader;

  /// No description provided for @statementFieldNoHeader.
  ///
  /// In en, this message translates to:
  /// **'There is no such row in the file'**
  String get statementFieldNoHeader;

  /// No description provided for @statementFieldPage.
  ///
  /// In en, this message translates to:
  /// **'Recognize by the text on page 1'**
  String get statementFieldPage;

  /// No description provided for @statementFieldPageHint.
  ///
  /// In en, this message translates to:
  /// **'A text that is the same in every statement of this bank, such as its title. Not your name or a number: it is saved on the server and goes into an exported file.'**
  String get statementFieldPageHint;

  /// No description provided for @statementFieldFileName.
  ///
  /// In en, this message translates to:
  /// **'And by a part of the file name'**
  String get statementFieldFileName;

  /// No description provided for @statementFieldFileNameHint.
  ///
  /// In en, this message translates to:
  /// **'The part that is the same every month. It can stay empty when the file is recognized by a text in it.'**
  String get statementFieldFileNameHint;

  /// No description provided for @statementFieldFileNameOf.
  ///
  /// In en, this message translates to:
  /// **'This file is “{name}”. Enter the part that is the same every month. It can stay empty when the file is recognized by a text in it.'**
  String statementFieldFileNameOf(String name);

  /// No description provided for @statementFieldMark.
  ///
  /// In en, this message translates to:
  /// **'It is too long or has a long number, such as that of a card. Take a part without it.'**
  String get statementFieldMark;

  /// No description provided for @statementFieldEncoding.
  ///
  /// In en, this message translates to:
  /// **'Encoding'**
  String get statementFieldEncoding;

  /// No description provided for @statementFieldSeparator.
  ///
  /// In en, this message translates to:
  /// **'Separator'**
  String get statementFieldSeparator;

  /// No description provided for @statementSemicolon.
  ///
  /// In en, this message translates to:
  /// **'; semicolon'**
  String get statementSemicolon;

  /// No description provided for @statementComma.
  ///
  /// In en, this message translates to:
  /// **', comma'**
  String get statementComma;

  /// No description provided for @statementTab.
  ///
  /// In en, this message translates to:
  /// **'tab'**
  String get statementTab;

  /// No description provided for @statementPoint.
  ///
  /// In en, this message translates to:
  /// **'. point'**
  String get statementPoint;

  /// No description provided for @statementFieldDecimal.
  ///
  /// In en, this message translates to:
  /// **'Decimal sign'**
  String get statementFieldDecimal;

  /// No description provided for @statementFieldDates.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get statementFieldDates;

  /// No description provided for @statementDateLetters.
  ///
  /// In en, this message translates to:
  /// **'DMY'**
  String get statementDateLetters;

  /// No description provided for @statementFieldDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get statementFieldDate;

  /// No description provided for @statementFieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get statementFieldDescription;

  /// No description provided for @statementFieldDescriptionText.
  ///
  /// In en, this message translates to:
  /// **'The texts of these columns are joined in the order in which you choose them.'**
  String get statementFieldDescriptionText;

  /// No description provided for @statementFieldAmounts.
  ///
  /// In en, this message translates to:
  /// **'Amounts are'**
  String get statementFieldAmounts;

  /// No description provided for @statementAmountsOne.
  ///
  /// In en, this message translates to:
  /// **'in one column'**
  String get statementAmountsOne;

  /// No description provided for @statementAmountsTwo.
  ///
  /// In en, this message translates to:
  /// **'expenses and incomes apart'**
  String get statementAmountsTwo;

  /// No description provided for @statementFieldAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get statementFieldAmount;

  /// No description provided for @statementFieldSign.
  ///
  /// In en, this message translates to:
  /// **'An expense is written'**
  String get statementFieldSign;

  /// No description provided for @statementSignMinus.
  ///
  /// In en, this message translates to:
  /// **'with a minus'**
  String get statementSignMinus;

  /// No description provided for @statementSignPlus.
  ///
  /// In en, this message translates to:
  /// **'without a minus'**
  String get statementSignPlus;

  /// No description provided for @statementFieldExpense.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get statementFieldExpense;

  /// No description provided for @statementFieldIncome.
  ///
  /// In en, this message translates to:
  /// **'Incomes'**
  String get statementFieldIncome;

  /// No description provided for @statementFieldCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get statementFieldCurrency;

  /// No description provided for @statementFieldCurrencyHint.
  ///
  /// In en, this message translates to:
  /// **'With it only the lines in the currency of the account are read.'**
  String get statementFieldCurrencyHint;

  /// No description provided for @statementFieldBankId.
  ///
  /// In en, this message translates to:
  /// **'Number of the transaction at the bank'**
  String get statementFieldBankId;

  /// No description provided for @statementFieldBankIdHint.
  ///
  /// In en, this message translates to:
  /// **'It helps not to record a transaction twice.'**
  String get statementFieldBankIdHint;

  /// No description provided for @statementFieldNone.
  ///
  /// In en, this message translates to:
  /// **'no such column'**
  String get statementFieldNone;

  /// No description provided for @statementFieldBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get statementFieldBalance;

  /// No description provided for @statementBalanceNone.
  ///
  /// In en, this message translates to:
  /// **'do not read'**
  String get statementBalanceNone;

  /// No description provided for @statementBalanceColumn.
  ///
  /// In en, this message translates to:
  /// **'in a column'**
  String get statementBalanceColumn;

  /// No description provided for @statementBalanceText.
  ///
  /// In en, this message translates to:
  /// **'after a text'**
  String get statementBalanceText;

  /// No description provided for @statementFieldBalanceColumn.
  ///
  /// In en, this message translates to:
  /// **'Column of the balance'**
  String get statementFieldBalanceColumn;

  /// No description provided for @statementFieldBalanceLine.
  ///
  /// In en, this message translates to:
  /// **'The newest line is'**
  String get statementFieldBalanceLine;

  /// No description provided for @statementBalanceFirst.
  ///
  /// In en, this message translates to:
  /// **'at the top'**
  String get statementBalanceFirst;

  /// No description provided for @statementBalanceLast.
  ///
  /// In en, this message translates to:
  /// **'at the bottom'**
  String get statementBalanceLast;

  /// No description provided for @statementFieldBalanceAfter.
  ///
  /// In en, this message translates to:
  /// **'The text before the balance'**
  String get statementFieldBalanceAfter;

  /// No description provided for @statementFieldBalanceAfterHint.
  ///
  /// In en, this message translates to:
  /// **'For example, “Closing balance”.'**
  String get statementFieldBalanceAfterHint;

  /// No description provided for @statementFieldMissing.
  ///
  /// In en, this message translates to:
  /// **'Fill in this field.'**
  String get statementFieldMissing;

  /// No description provided for @statementColumn.
  ///
  /// In en, this message translates to:
  /// **'column {number}'**
  String statementColumn(int number);

  /// No description provided for @statementColumnNamed.
  ///
  /// In en, this message translates to:
  /// **'column {number}, {name}'**
  String statementColumnNamed(int number, String name);

  /// No description provided for @statementColumnEmpty.
  ///
  /// In en, this message translates to:
  /// **'empty'**
  String get statementColumnEmpty;

  /// No description provided for @statementColumnHas.
  ///
  /// In en, this message translates to:
  /// **'In it: {samples}'**
  String statementColumnHas(String samples);

  /// No description provided for @statementColumnsDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statementColumnsDone;

  /// No description provided for @statementPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Mark the columns'**
  String get statementPageTitle;

  /// No description provided for @statementPageText.
  ///
  /// In en, this message translates to:
  /// **'Move the lines between the columns, then say what each column is.'**
  String get statementPageText;

  /// No description provided for @statementPageLeft.
  ///
  /// In en, this message translates to:
  /// **'Line to the left'**
  String get statementPageLeft;

  /// No description provided for @statementPageRight.
  ///
  /// In en, this message translates to:
  /// **'Line to the right'**
  String get statementPageRight;

  /// No description provided for @statementPageAdd.
  ///
  /// In en, this message translates to:
  /// **'Split the column'**
  String get statementPageAdd;

  /// No description provided for @statementPageRemove.
  ///
  /// In en, this message translates to:
  /// **'Join with the one before'**
  String get statementPageRemove;

  /// No description provided for @statementExportText.
  ///
  /// In en, this message translates to:
  /// **'The file has only this. Check that there is no name or number of yours in it.'**
  String get statementExportText;

  /// No description provided for @statementTemplateDelete.
  ///
  /// In en, this message translates to:
  /// **'Recorded transactions stay. The next statement of this bank will need another template.'**
  String get statementTemplateDelete;

  /// No description provided for @statementJsonHint.
  ///
  /// In en, this message translates to:
  /// **'The form shows the same template. The number of columns always comes from the file.'**
  String get statementJsonHint;

  /// No description provided for @statementFormSample.
  ///
  /// In en, this message translates to:
  /// **'Choose a sample file: the number of columns is taken from it.'**
  String get statementFormSample;

  /// No description provided for @statementTrialColumns.
  ///
  /// In en, this message translates to:
  /// **'The file has {now, plural, =1{1 column} other{{now} columns}}, the template was made for {was}'**
  String statementTrialColumns(int now, int was);

  /// No description provided for @statementTrialColumnsText.
  ///
  /// In en, this message translates to:
  /// **'If you save it, the template will read files like this one, and may not read the ones before.'**
  String get statementTrialColumnsText;

  /// No description provided for @statementFormFields.
  ///
  /// In en, this message translates to:
  /// **'Fill in: {fields}.'**
  String statementFormFields(String fields);

  /// No description provided for @statementFormFieldsMore.
  ///
  /// In en, this message translates to:
  /// **'Fill in: {fields} and {count} more.'**
  String statementFormFieldsMore(String fields, int count);

  /// No description provided for @statementFormOtherCurrency.
  ///
  /// In en, this message translates to:
  /// **'Every line is in another currency. The account is in {currency}.'**
  String statementFormOtherCurrency(String currency);

  /// No description provided for @statementCurrencies.
  ///
  /// In en, this message translates to:
  /// **'Several columns have a currency'**
  String get statementCurrencies;

  /// No description provided for @statementCurrenciesText.
  ///
  /// In en, this message translates to:
  /// **'Choose the column with the amounts in {currency}, the currency of the account, and the column with the currency of these amounts.'**
  String statementCurrenciesText(String currency);

  /// No description provided for @statementFormMore.
  ///
  /// In en, this message translates to:
  /// **'More settings'**
  String get statementFormMore;

  /// No description provided for @statementPageWide.
  ///
  /// In en, this message translates to:
  /// **'The table is wider than the screen: move it sideways to see the rest.'**
  String get statementPageWide;

  /// No description provided for @statementFieldBalanceSeen.
  ///
  /// In en, this message translates to:
  /// **'The file seems to have a column of the balance. With it the app finds lines whose cells have moved.'**
  String get statementFieldBalanceSeen;

  /// No description provided for @statementFieldNoFile.
  ///
  /// In en, this message translates to:
  /// **'To change the columns, choose a sample file.'**
  String get statementFieldNoFile;

  /// No description provided for @statementFieldHeaderHint.
  ///
  /// In en, this message translates to:
  /// **'This text is saved on the server and goes into an exported file. Choose the row with the names of the columns, not one with your name or a number.'**
  String get statementFieldHeaderHint;

  /// No description provided for @statementHeaderOwn.
  ///
  /// In en, this message translates to:
  /// **'Check that your name or account number is not here'**
  String get statementHeaderOwn;

  /// No description provided for @statementHeaderOwnText.
  ///
  /// In en, this message translates to:
  /// **'If there is no row with the names of the columns, choose “{none}”.'**
  String statementHeaderOwnText(String none);

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archive;

  /// No description provided for @archiveAction.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archiveAction;

  /// No description provided for @archiveRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get archiveRestore;

  /// No description provided for @archiveEmpty.
  ///
  /// In en, this message translates to:
  /// **'The archive is empty'**
  String get archiveEmpty;

  /// No description provided for @archivedOn.
  ///
  /// In en, this message translates to:
  /// **'Archived on {day}'**
  String archivedOn(String day);

  /// No description provided for @archivedAlready.
  ///
  /// In en, this message translates to:
  /// **'In the archive'**
  String get archivedAlready;

  /// No description provided for @accountsArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived accounts'**
  String get accountsArchived;

  /// No description provided for @accountsArchivedText.
  ///
  /// In en, this message translates to:
  /// **'They are not part of any calculation. A restored account counts again with its last balance: enter the one it has now. If a bank app was read for it, choose the account for the app again.'**
  String get accountsArchivedText;

  /// No description provided for @accountRestoreEffect.
  ///
  /// In en, this message translates to:
  /// **'If you restore it: {effect}'**
  String accountRestoreEffect(String effect);

  /// No description provided for @accountRestoreBesides.
  ///
  /// In en, this message translates to:
  /// **'This also counts its holds and your answers since it was archived.'**
  String get accountRestoreBesides;

  /// No description provided for @accountRestoreFirst.
  ///
  /// In en, this message translates to:
  /// **'Restore the account first'**
  String get accountRestoreFirst;

  /// No description provided for @accountRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore the account'**
  String get accountRestore;

  /// No description provided for @accountRestored.
  ///
  /// In en, this message translates to:
  /// **'The account is back. Check its balance'**
  String get accountRestored;

  /// No description provided for @paidArchived.
  ///
  /// In en, this message translates to:
  /// **'Restore the account first'**
  String get paidArchived;

  /// No description provided for @paidArchivedText.
  ///
  /// In en, this message translates to:
  /// **'The payment was paid from an account that is in the archive. It stays paid until the account is back.'**
  String get paidArchivedText;

  /// No description provided for @accountArchiveNamed.
  ///
  /// In en, this message translates to:
  /// **'Archive {name}'**
  String accountArchiveNamed(String name);

  /// No description provided for @accountArchiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive the account?'**
  String get accountArchiveTitle;

  /// No description provided for @accountArchiveInstead.
  ///
  /// In en, this message translates to:
  /// **'Archive the account'**
  String get accountArchiveInstead;

  /// No description provided for @accountArchiveBack.
  ///
  /// In en, this message translates to:
  /// **'Back to the account'**
  String get accountArchiveBack;

  /// No description provided for @accountArchiveNotYet.
  ///
  /// In en, this message translates to:
  /// **'This account cannot be archived yet'**
  String get accountArchiveNotYet;

  /// No description provided for @accountArchiveFirst.
  ///
  /// In en, this message translates to:
  /// **'Change these first: choose another account for them. Transfer rules can also be deleted, and savings pots archived.'**
  String get accountArchiveFirst;

  /// No description provided for @accountArchiveNoOther.
  ///
  /// In en, this message translates to:
  /// **'Change these first. There is no other account of this type to choose for them: add one. Transfer rules can also be deleted, and savings pots archived.'**
  String get accountArchiveNoOther;

  /// No description provided for @accountUsePayment.
  ///
  /// In en, this message translates to:
  /// **'mandatory payment'**
  String get accountUsePayment;

  /// No description provided for @accountUseMoves.
  ///
  /// In en, this message translates to:
  /// **'moves to another account on {day}'**
  String accountUseMoves(String day);

  /// No description provided for @accountArchiveHolds.
  ///
  /// In en, this message translates to:
  /// **'Holds on this account will no longer be counted'**
  String get accountArchiveHolds;

  /// No description provided for @accountArchiveWithHolds.
  ///
  /// In en, this message translates to:
  /// **'Together with the holds on this account: {effect}'**
  String accountArchiveWithHolds(String effect);

  /// No description provided for @accountArchiveBalance.
  ///
  /// In en, this message translates to:
  /// **'The balance {amount} will no longer be counted'**
  String accountArchiveBalance(String amount);

  /// No description provided for @accountArchiveLast.
  ///
  /// In en, this message translates to:
  /// **'There is no other everyday account: “can spend” will have nothing to count'**
  String get accountArchiveLast;

  /// No description provided for @accountArchiveHistory.
  ///
  /// In en, this message translates to:
  /// **'The history stays. You can still answer what waits in the review, but the answers count only when the account is restored.'**
  String get accountArchiveHistory;

  /// No description provided for @accountArchiveApps.
  ///
  /// In en, this message translates to:
  /// **'New notifications of {apps} will wait in the review until you choose another account for them.'**
  String accountArchiveApps(String apps);

  /// No description provided for @accountArchived.
  ///
  /// In en, this message translates to:
  /// **'The account is in the archive'**
  String get accountArchived;

  /// No description provided for @canSpendLower.
  ///
  /// In en, this message translates to:
  /// **'“Can spend” and the forecast become lower by {amount}.'**
  String canSpendLower(String amount);

  /// No description provided for @canSpendHigher.
  ///
  /// In en, this message translates to:
  /// **'“Can spend” and the forecast become higher by {amount}.'**
  String canSpendHigher(String amount);

  /// No description provided for @canSpendSame.
  ///
  /// In en, this message translates to:
  /// **'“Can spend” does not change.'**
  String get canSpendSame;

  /// No description provided for @historyArchivedBalance.
  ///
  /// In en, this message translates to:
  /// **'The history stays. The last balance was {amount}, it counts again when you restore the account.'**
  String historyArchivedBalance(String amount);

  /// No description provided for @potsArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived savings pots'**
  String get potsArchived;

  /// No description provided for @potsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 savings pot} other{{count} savings pots}}'**
  String potsCount(int count);

  /// No description provided for @potBackEmpty.
  ///
  /// In en, this message translates to:
  /// **'A restored savings pot starts from 0.00: the money does not come back. Its contributions are planned again.'**
  String get potBackEmpty;

  /// No description provided for @potArchivedTo.
  ///
  /// In en, this message translates to:
  /// **'{amount} went to {name}'**
  String potArchivedTo(String amount, String name);

  /// No description provided for @potArchivedReleased.
  ///
  /// In en, this message translates to:
  /// **'{amount} was released'**
  String potArchivedReleased(String amount);

  /// No description provided for @potRestored.
  ///
  /// In en, this message translates to:
  /// **'The savings pot is back, with 0.00 in it'**
  String get potRestored;

  /// No description provided for @potRestoredElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Another device has restored this savings pot already. Its page says which account it is on'**
  String get potRestoredElsewhere;

  /// No description provided for @potRestoredOn.
  ///
  /// In en, this message translates to:
  /// **'The savings pot is back, on the account {account}'**
  String potRestoredOn(String account);

  /// No description provided for @potRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore the savings pot?'**
  String get potRestoreTitle;

  /// No description provided for @potRestoreAccount.
  ///
  /// In en, this message translates to:
  /// **'The account it was on is not in use any more. Choose where to save for it now.'**
  String get potRestoreAccount;

  /// No description provided for @potMoved.
  ///
  /// In en, this message translates to:
  /// **'Transfer of the accumulated amount: {from} to {to}'**
  String potMoved(String from, String to);

  /// No description provided for @potReleased.
  ///
  /// In en, this message translates to:
  /// **'Not set aside any more'**
  String get potReleased;

  /// No description provided for @potMoveAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} is in it'**
  String potMoveAmount(String amount);

  /// No description provided for @potMoveWhere.
  ///
  /// In en, this message translates to:
  /// **'Where does the money go?'**
  String get potMoveWhere;

  /// No description provided for @potMoveRelease.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get potMoveRelease;

  /// No description provided for @potMoveReleaseText.
  ///
  /// In en, this message translates to:
  /// **'The money stays on its savings account and is not set aside for anything any more. “Can spend” does not change.'**
  String get potMoveReleaseText;

  /// No description provided for @potMoveBank.
  ///
  /// In en, this message translates to:
  /// **'The money itself is still on {from}. Transfer it to {to} in your bank.'**
  String potMoveBank(String from, String to);

  /// No description provided for @potMoveMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose where the money goes.'**
  String get potMoveMissing;

  /// No description provided for @potCloseLaterEmpty.
  ///
  /// In en, this message translates to:
  /// **'It can be restored later, but it starts from 0.00: the money does not come back.'**
  String get potCloseLaterEmpty;

  /// No description provided for @potCloseGoneText.
  ///
  /// In en, this message translates to:
  /// **'Its money was not moved again.'**
  String get potCloseGoneText;

  /// No description provided for @potDeleteFinal.
  ///
  /// In en, this message translates to:
  /// **'It cannot be restored. The deletion can only be undone in the plan history until the next period begins, and the money does not come back. If you may need the savings pot again, archive it instead.'**
  String get potDeleteFinal;

  /// No description provided for @potDeleteRules.
  ///
  /// In en, this message translates to:
  /// **'Transfer rules for it stop working.'**
  String get potDeleteRules;

  /// No description provided for @potDeleteClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed periods still show this savings pot. Its transactions stay in the history of the account, but can no longer be cancelled, edited or deleted.'**
  String get potDeleteClosed;

  /// No description provided for @cushionStays.
  ///
  /// In en, this message translates to:
  /// **'The cushion cannot be deleted once money has come to it or gone out of it.'**
  String get cushionStays;

  /// No description provided for @dataTitle.
  ///
  /// In en, this message translates to:
  /// **'Data and account'**
  String get dataTitle;

  /// No description provided for @dataYours.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get dataYours;

  /// No description provided for @dataExportText.
  ///
  /// In en, this message translates to:
  /// **'One JSON file with everything: accounts, transactions, the plan and its history. It opens without the app. Notification texts are not in it: they are only on the phone. Records that were not sent to the server yet are not in it either.'**
  String get dataExportText;

  /// No description provided for @dataExportRunning.
  ///
  /// In en, this message translates to:
  /// **'Collecting your data'**
  String get dataExportRunning;

  /// No description provided for @dataExportRunningText.
  ///
  /// In en, this message translates to:
  /// **'The file will be saved on this device. Stay on this screen: if you leave it, there will be no file.'**
  String get dataExportRunningText;

  /// No description provided for @dataExportCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dataExportCancel;

  /// No description provided for @dataDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete your Vektor account'**
  String get dataDelete;

  /// No description provided for @dataDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your Vektor account?'**
  String get dataDeleteTitle;

  /// No description provided for @dataDeleteForGood.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone'**
  String get dataDeleteForGood;

  /// No description provided for @dataDeleteText.
  ///
  /// In en, this message translates to:
  /// **'Everything is deleted from the server: accounts, transactions, the plan, savings and their history. Shared ledgers stay with the joint payers, your name there becomes “deleted account”. Server backups keep a copy for up to 15 days.'**
  String get dataDeleteText;

  /// No description provided for @dataDeleteExport.
  ///
  /// In en, this message translates to:
  /// **'Export the data first'**
  String get dataDeleteExport;

  /// No description provided for @dataDeleteWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong password. Your Vektor account was not deleted.'**
  String get dataDeleteWrong;

  /// No description provided for @dataDeleteUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Your Vektor account may already be deleted. Check the connection and try again: if it is, this device will be signed out.'**
  String get dataDeleteUnconfirmed;

  /// No description provided for @dataDeleteDevices.
  ///
  /// In en, this message translates to:
  /// **'All your devices are signed out and delete their data as soon as they are online. Unsent records on them are lost. If a device already shows the sign-in screen, its data stays on it. To delete it too, sign in there before you delete your Vektor account.'**
  String get dataDeleteDevices;

  /// No description provided for @dataEntryText.
  ///
  /// In en, this message translates to:
  /// **'Save to a file, sign out, delete'**
  String get dataEntryText;

  /// No description provided for @dataExportBusy.
  ///
  /// In en, this message translates to:
  /// **'It is making another file. Try again in a minute.'**
  String get dataExportBusy;

  /// No description provided for @dataExportInBrowser.
  ///
  /// In en, this message translates to:
  /// **'The file was given to the browser, check the downloads'**
  String get dataExportInBrowser;

  /// No description provided for @dataExportUnsent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unsent record will not be in the file} other{{count} unsent records will not be in the file}}'**
  String dataExportUnsent(int count);

  /// No description provided for @dataDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your Vektor account is deleted'**
  String get dataDeleted;

  /// No description provided for @dataDeletedText.
  ///
  /// In en, this message translates to:
  /// **'Server backups keep a copy for up to 15 days.'**
  String get dataDeletedText;

  /// No description provided for @serverTooOld.
  ///
  /// In en, this message translates to:
  /// **'The server cannot do this yet'**
  String get serverTooOld;

  /// No description provided for @serverTooOldText.
  ///
  /// In en, this message translates to:
  /// **'The server has to be updated first. Nothing was changed.'**
  String get serverTooOldText;

  /// No description provided for @debts.
  ///
  /// In en, this message translates to:
  /// **'Debts'**
  String get debts;

  /// No description provided for @debtsText.
  ///
  /// In en, this message translates to:
  /// **'With people outside the app'**
  String get debtsText;

  /// No description provided for @debtsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No debts yet'**
  String get debtsEmpty;

  /// No description provided for @debtsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Add a person, then record who has lent to whom.'**
  String get debtsEmptyText;

  /// No description provided for @debtsAddPerson.
  ///
  /// In en, this message translates to:
  /// **'Add a counterparty'**
  String get debtsAddPerson;

  /// No description provided for @debtsToMe.
  ///
  /// In en, this message translates to:
  /// **'Owed to you'**
  String get debtsToMe;

  /// No description provided for @debtsByMe.
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get debtsByMe;

  /// No description provided for @debtsToMeSum.
  ///
  /// In en, this message translates to:
  /// **'owed to you {amount}'**
  String debtsToMeSum(String amount);

  /// No description provided for @debtsByMeSum.
  ///
  /// In en, this message translates to:
  /// **'you owe {amount}'**
  String debtsByMeSum(String amount);

  /// No description provided for @debtsClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get debtsClosed;

  /// No description provided for @debtsClosedText.
  ///
  /// In en, this message translates to:
  /// **'Nobody owes anything here.'**
  String get debtsClosedText;

  /// No description provided for @debtsPeople.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String debtsPeople(int count);

  /// No description provided for @debtsNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No records yet'**
  String get debtsNoRecords;

  /// No description provided for @debtsRecord.
  ///
  /// In en, this message translates to:
  /// **'Record a debt'**
  String get debtsRecord;

  /// No description provided for @debtExpectedBy.
  ///
  /// In en, this message translates to:
  /// **'expected by {day}'**
  String debtExpectedBy(String day);

  /// No description provided for @debtGiveBackBy.
  ///
  /// In en, this message translates to:
  /// **'to give back by {day}'**
  String debtGiveBackBy(String day);

  /// No description provided for @debtOverdueSince.
  ///
  /// In en, this message translates to:
  /// **'overdue since {day}'**
  String debtOverdueSince(String day);

  /// No description provided for @debtNoDate.
  ///
  /// In en, this message translates to:
  /// **'without a date'**
  String get debtNoDate;

  /// No description provided for @debtPartOf.
  ///
  /// In en, this message translates to:
  /// **'{amount} {when}'**
  String debtPartOf(String amount, String when);

  /// No description provided for @debtOwesMe.
  ///
  /// In en, this message translates to:
  /// **'Owes you'**
  String get debtOwesMe;

  /// No description provided for @debtIOwe.
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get debtIOwe;

  /// No description provided for @debtSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get debtSettled;

  /// No description provided for @debtClosedOn.
  ///
  /// In en, this message translates to:
  /// **'Closed on {day}'**
  String debtClosedOn(String day);

  /// No description provided for @debtInForecast.
  ///
  /// In en, this message translates to:
  /// **'It is in the forecast, not in “can spend”.'**
  String get debtInForecast;

  /// No description provided for @debtOutOfForecast.
  ///
  /// In en, this message translates to:
  /// **'The repayment is out of the forecast until you set a new date.'**
  String get debtOutOfForecast;

  /// No description provided for @debtInCanSpend.
  ///
  /// In en, this message translates to:
  /// **'It is subtracted from “can spend”.'**
  String get debtInCanSpend;

  /// No description provided for @debtNotYetInCanSpend.
  ///
  /// In en, this message translates to:
  /// **'It is in the forecast, not in “can spend” yet.'**
  String get debtNotYetInCanSpend;

  /// No description provided for @debtNotInForecast.
  ///
  /// In en, this message translates to:
  /// **'It is not in the forecast until it has a date.'**
  String get debtNotInForecast;

  /// No description provided for @debtSetNewDate.
  ///
  /// In en, this message translates to:
  /// **'Set a new date'**
  String get debtSetNewDate;

  /// No description provided for @debtSetDate.
  ///
  /// In en, this message translates to:
  /// **'Set a date'**
  String get debtSetDate;

  /// No description provided for @debtChangeDate.
  ///
  /// In en, this message translates to:
  /// **'Change the date'**
  String get debtChangeDate;

  /// No description provided for @debtLent.
  ///
  /// In en, this message translates to:
  /// **'You lent'**
  String get debtLent;

  /// No description provided for @debtBorrowed.
  ///
  /// In en, this message translates to:
  /// **'You borrowed'**
  String get debtBorrowed;

  /// No description provided for @debtReturnedToMe.
  ///
  /// In en, this message translates to:
  /// **'Gave back to you'**
  String get debtReturnedToMe;

  /// No description provided for @debtReturnedByMe.
  ///
  /// In en, this message translates to:
  /// **'You gave back'**
  String get debtReturnedByMe;

  /// No description provided for @debtRecordRepayment.
  ///
  /// In en, this message translates to:
  /// **'Record a repayment'**
  String get debtRecordRepayment;

  /// No description provided for @debtRecordMore.
  ///
  /// In en, this message translates to:
  /// **'Lend or borrow more'**
  String get debtRecordMore;

  /// No description provided for @debtRecordAgain.
  ///
  /// In en, this message translates to:
  /// **'Lend or borrow again'**
  String get debtRecordAgain;

  /// No description provided for @debtNew.
  ///
  /// In en, this message translates to:
  /// **'New record'**
  String get debtNew;

  /// No description provided for @debtRepayment.
  ///
  /// In en, this message translates to:
  /// **'Repayment'**
  String get debtRepayment;

  /// No description provided for @debtEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit the record'**
  String get debtEdit;

  /// No description provided for @debtEditNamed.
  ///
  /// In en, this message translates to:
  /// **'Edit, {record}'**
  String debtEditNamed(String record);

  /// No description provided for @debtWhat.
  ///
  /// In en, this message translates to:
  /// **'What happened'**
  String get debtWhat;

  /// No description provided for @debtWho.
  ///
  /// In en, this message translates to:
  /// **'Who'**
  String get debtWho;

  /// No description provided for @debtWhoMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose who.'**
  String get debtWhoMissing;

  /// No description provided for @debtSomeoneNew.
  ///
  /// In en, this message translates to:
  /// **'Someone new'**
  String get debtSomeoneNew;

  /// No description provided for @debtBackToMe.
  ///
  /// In en, this message translates to:
  /// **'Expected back by, if you like'**
  String get debtBackToMe;

  /// No description provided for @debtBackByMe.
  ///
  /// In en, this message translates to:
  /// **'To give back by, if you like'**
  String get debtBackByMe;

  /// No description provided for @debtRemoveDate.
  ///
  /// In en, this message translates to:
  /// **'Remove the date'**
  String get debtRemoveDate;

  /// No description provided for @debtToAccount.
  ///
  /// In en, this message translates to:
  /// **'To the account'**
  String get debtToAccount;

  /// No description provided for @debtFromAccount.
  ///
  /// In en, this message translates to:
  /// **'From the account'**
  String get debtFromAccount;

  /// No description provided for @debtNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account'**
  String get debtNoAccount;

  /// No description provided for @debtNoAccountNote.
  ///
  /// In en, this message translates to:
  /// **'Cash, or before the app: no balance changes'**
  String get debtNoAccountNote;

  /// No description provided for @debtRecordAction.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get debtRecordAction;

  /// No description provided for @debtRecordAmount.
  ///
  /// In en, this message translates to:
  /// **'Record {amount}'**
  String debtRecordAmount(String amount);

  /// No description provided for @debtFuture.
  ///
  /// In en, this message translates to:
  /// **'This day has not come yet.'**
  String get debtFuture;

  /// No description provided for @debtFutureMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose today or an earlier day.'**
  String get debtFutureMissing;

  /// No description provided for @debtOpposite.
  ///
  /// In en, this message translates to:
  /// **'The difference of {amount} will become a debt in the opposite direction'**
  String debtOpposite(String amount);

  /// No description provided for @debtOppositeByMe.
  ///
  /// In en, this message translates to:
  /// **'After this you owe {name} {amount}.'**
  String debtOppositeByMe(String name, String amount);

  /// No description provided for @debtOppositeToMe.
  ///
  /// In en, this message translates to:
  /// **'After this {name} owes you {amount}.'**
  String debtOppositeToMe(String name, String amount);

  /// No description provided for @debtNamedToMe.
  ///
  /// In en, this message translates to:
  /// **'{name} owes you'**
  String debtNamedToMe(String name);

  /// No description provided for @debtNamedByMe.
  ///
  /// In en, this message translates to:
  /// **'You owe {name}'**
  String debtNamedByMe(String name);

  /// No description provided for @debtOwesAmount.
  ///
  /// In en, this message translates to:
  /// **'{who}: {amount}'**
  String debtOwesAmount(String who, String amount);

  /// No description provided for @debtSaved.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get debtSaved;

  /// No description provided for @debtLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The record may have been saved already'**
  String get debtLeaveWarning;

  /// No description provided for @debtLeaveWarningText.
  ///
  /// In en, this message translates to:
  /// **'Check the debts when there is a connection.'**
  String get debtLeaveWarningText;

  /// No description provided for @debtPersonGone.
  ///
  /// In en, this message translates to:
  /// **'This person was deleted or archived.'**
  String get debtPersonGone;

  /// No description provided for @debtOfTransaction.
  ///
  /// In en, this message translates to:
  /// **'Debt or loan'**
  String get debtOfTransaction;

  /// No description provided for @debtOfTransactionNote.
  ///
  /// In en, this message translates to:
  /// **'Lent, borrowed or given back'**
  String get debtOfTransactionNote;

  /// No description provided for @debtCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct the amount, date or account'**
  String get debtCorrect;

  /// No description provided for @debtInArchive.
  ///
  /// In en, this message translates to:
  /// **'The account of this transaction is in the archive: restore it to delete the record or to make it something else'**
  String get debtInArchive;

  /// No description provided for @debtModuleOff.
  ///
  /// In en, this message translates to:
  /// **'The module “Debts” is off: turn it on in the settings to change what this was'**
  String get debtModuleOff;

  /// No description provided for @debtOffDeleted.
  ///
  /// In en, this message translates to:
  /// **'Its debt in the module “Debts” is deleted too.'**
  String get debtOffDeleted;

  /// No description provided for @debtOffFollows.
  ///
  /// In en, this message translates to:
  /// **'The amount of the debt in the module “Debts” changes too.'**
  String get debtOffFollows;

  /// No description provided for @debtOffStaysApart.
  ///
  /// In en, this message translates to:
  /// **'The debt of the second one stays in the module “Debts”, but without it.'**
  String get debtOffStaysApart;

  /// No description provided for @debtRefused.
  ///
  /// In en, this message translates to:
  /// **'The debt could not be saved'**
  String get debtRefused;

  /// No description provided for @debtRefusedText.
  ///
  /// In en, this message translates to:
  /// **'The person, the account or the transaction has changed since. Go back and look again.'**
  String get debtRefusedText;

  /// No description provided for @debtDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the record'**
  String get debtDelete;

  /// No description provided for @debtDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the record?'**
  String get debtDeleteTitle;

  /// No description provided for @debtDeleteReview.
  ///
  /// In en, this message translates to:
  /// **'The transaction stays and waits in “Review” again.'**
  String get debtDeleteReview;

  /// No description provided for @debtDeleteEveryday.
  ///
  /// In en, this message translates to:
  /// **'The transaction stays, as everyday spending.'**
  String get debtDeleteEveryday;

  /// No description provided for @debtDeleteIncome.
  ///
  /// In en, this message translates to:
  /// **'The transaction stays, as everyday income.'**
  String get debtDeleteIncome;

  /// No description provided for @debtDeleteCash.
  ///
  /// In en, this message translates to:
  /// **'It is linked to no transaction: no balance changes.'**
  String get debtDeleteCash;

  /// No description provided for @debtDeleted.
  ///
  /// In en, this message translates to:
  /// **'The record is deleted'**
  String get debtDeleted;

  /// No description provided for @personAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Who is it?'**
  String get personAddTitle;

  /// No description provided for @personName.
  ///
  /// In en, this message translates to:
  /// **'Name or nickname'**
  String get personName;

  /// No description provided for @personNameHint.
  ///
  /// In en, this message translates to:
  /// **'Only you see it.'**
  String get personNameHint;

  /// No description provided for @personNameMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get personNameMissing;

  /// No description provided for @personAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get personAdd;

  /// No description provided for @personUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'The person may have been added already. Try again to find out: nobody is added twice.'**
  String get personUnconfirmed;

  /// No description provided for @personLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The person may have been added already'**
  String get personLeaveWarning;

  /// No description provided for @personRename.
  ///
  /// In en, this message translates to:
  /// **'Change the name'**
  String get personRename;

  /// No description provided for @personArchiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive this person?'**
  String get personArchiveTitle;

  /// No description provided for @personArchiveBalance.
  ///
  /// In en, this message translates to:
  /// **'The debt of {amount} will no longer be counted'**
  String personArchiveBalance(String amount);

  /// No description provided for @personArchiveToMe.
  ///
  /// In en, this message translates to:
  /// **'It leaves the list, the sums and the forecast.'**
  String get personArchiveToMe;

  /// No description provided for @personArchiveByMe.
  ///
  /// In en, this message translates to:
  /// **'It leaves the list, the sums, “can spend” and the forecast.'**
  String get personArchiveByMe;

  /// No description provided for @personArchiveText.
  ///
  /// In en, this message translates to:
  /// **'The records stay. You can restore the person later.'**
  String get personArchiveText;

  /// No description provided for @personArchived.
  ///
  /// In en, this message translates to:
  /// **'The person is in the archive'**
  String get personArchived;

  /// No description provided for @personArchivedText.
  ///
  /// In en, this message translates to:
  /// **'The debt is in no calculation. Restore the person to record or change something.'**
  String get personArchivedText;

  /// No description provided for @personRestored.
  ///
  /// In en, this message translates to:
  /// **'The person is back'**
  String get personRestored;

  /// No description provided for @personOnlyArchive.
  ///
  /// In en, this message translates to:
  /// **'A person with records can only be archived: the history stays.'**
  String get personOnlyArchive;

  /// No description provided for @personDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this person?'**
  String get personDeleteTitle;

  /// No description provided for @personDeleteText.
  ///
  /// In en, this message translates to:
  /// **'There are no records of debts with this person.'**
  String get personDeleteText;

  /// No description provided for @personHasRecords.
  ///
  /// In en, this message translates to:
  /// **'There are records of debts'**
  String get personHasRecords;

  /// No description provided for @personHasRecordsText.
  ///
  /// In en, this message translates to:
  /// **'The history would be lost. Archive the person instead.'**
  String get personHasRecordsText;

  /// No description provided for @personDeleted.
  ///
  /// In en, this message translates to:
  /// **'The person is deleted'**
  String get personDeleted;

  /// No description provided for @personGone.
  ///
  /// In en, this message translates to:
  /// **'This person is not here any more'**
  String get personGone;

  /// No description provided for @peopleArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived people'**
  String get peopleArchived;

  /// No description provided for @peopleArchivedText.
  ///
  /// In en, this message translates to:
  /// **'Their debts are not part of any calculation. The debts of a restored person count again.'**
  String get peopleArchivedText;

  /// No description provided for @transactionDebt.
  ///
  /// In en, this message translates to:
  /// **'debt or loan'**
  String get transactionDebt;

  /// No description provided for @cancelledDebt.
  ///
  /// In en, this message translates to:
  /// **'The record of the debt is deleted.'**
  String get cancelledDebt;

  /// No description provided for @debtLinked.
  ///
  /// In en, this message translates to:
  /// **'{kind}: {name}'**
  String debtLinked(String kind, String name);

  /// No description provided for @debtLinkedAmount.
  ///
  /// In en, this message translates to:
  /// **'{debt}, {amount}'**
  String debtLinkedAmount(String debt, String amount);

  /// No description provided for @debtPersonInArchive.
  ///
  /// In en, this message translates to:
  /// **'{name} is in the archive: restore the person to change this debt'**
  String debtPersonInArchive(String name);

  /// No description provided for @debtPersonArchived.
  ///
  /// In en, this message translates to:
  /// **'{name} is in the archive now'**
  String debtPersonArchived(String name);

  /// No description provided for @debtPersonArchivedText.
  ///
  /// In en, this message translates to:
  /// **'Nothing can be recorded until the person is restored.'**
  String get debtPersonArchivedText;

  /// No description provided for @debtPersonDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} is not here any more'**
  String debtPersonDeleted(String name);

  /// No description provided for @debtPersonDeletedText.
  ///
  /// In en, this message translates to:
  /// **'The person was deleted. Nothing can be recorded here.'**
  String get debtPersonDeletedText;

  /// No description provided for @debtOtherAnswer.
  ///
  /// In en, this message translates to:
  /// **'If it was something else'**
  String get debtOtherAnswer;

  /// No description provided for @debtNamedAmount.
  ///
  /// In en, this message translates to:
  /// **'{named} {amount}'**
  String debtNamedAmount(String named, String amount);

  /// No description provided for @debtUndoDeletes.
  ///
  /// In en, this message translates to:
  /// **'Debt with {name}. “Undo” deletes the record.'**
  String debtUndoDeletes(String name);

  /// No description provided for @debtStays.
  ///
  /// In en, this message translates to:
  /// **'The record “{kind}” ({name}) stays.'**
  String debtStays(String kind, String name);

  /// No description provided for @debtStaysApart.
  ///
  /// In en, this message translates to:
  /// **'The record “{kind}” ({name}) stays, without a transaction.'**
  String debtStaysApart(String kind, String name);

  /// No description provided for @personRestoreFirst.
  ///
  /// In en, this message translates to:
  /// **'Restore the person first'**
  String get personRestoreFirst;

  /// No description provided for @debtEitherInArchive.
  ///
  /// In en, this message translates to:
  /// **'The account of this transaction or {name} is in the archive now'**
  String debtEitherInArchive(String name);

  /// No description provided for @effectDebtGone.
  ///
  /// In en, this message translates to:
  /// **'The record of the debt is deleted.'**
  String get effectDebtGone;

  /// No description provided for @breakdownDebts.
  ///
  /// In en, this message translates to:
  /// **'Your debts'**
  String get breakdownDebts;

  /// No description provided for @payoutDebtToMe.
  ///
  /// In en, this message translates to:
  /// **'{name} gives back, {day}'**
  String payoutDebtToMe(String name, String day);

  /// No description provided for @payoutDebtByMe.
  ///
  /// In en, this message translates to:
  /// **'You give back to {name}, {day}'**
  String payoutDebtByMe(String name, String day);

  /// No description provided for @modules.
  ///
  /// In en, this message translates to:
  /// **'Modules'**
  String get modules;

  /// No description provided for @modulesDebtsText.
  ///
  /// In en, this message translates to:
  /// **'Who owes whom, with people outside the app'**
  String get modulesDebtsText;

  /// No description provided for @modulesOffText.
  ///
  /// In en, this message translates to:
  /// **'A module that is off hides its data and does not delete it. Debts are not in “can spend” and the forecast then. The second currency is never in them, even when it is on.'**
  String get modulesOffText;

  /// No description provided for @moduleOff.
  ///
  /// In en, this message translates to:
  /// **'The module “{module}” is off'**
  String moduleOff(String module);

  /// No description provided for @moduleOffText.
  ///
  /// In en, this message translates to:
  /// **'It was turned off on another device. Nothing is deleted: turn it on in the settings to go on.'**
  String get moduleOffText;

  /// No description provided for @setupModules.
  ///
  /// In en, this message translates to:
  /// **'Add what you need'**
  String get setupModules;

  /// No description provided for @setupModulesText.
  ///
  /// In en, this message translates to:
  /// **'You can also turn it on later in settings.'**
  String get setupModulesText;

  /// No description provided for @secondCurrency.
  ///
  /// In en, this message translates to:
  /// **'Second currency'**
  String get secondCurrency;

  /// No description provided for @secondCurrencyMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the second currency.'**
  String get secondCurrencyMissing;

  /// No description provided for @secondCurrencyRefused.
  ///
  /// In en, this message translates to:
  /// **'An account or an active shared ledger is in the second currency, so it stays as it was.'**
  String get secondCurrencyRefused;

  /// No description provided for @secondCurrencyLocked.
  ///
  /// In en, this message translates to:
  /// **'It cannot be changed: there is already an account in it.'**
  String get secondCurrencyLocked;

  /// No description provided for @secondCurrencyHint.
  ///
  /// In en, this message translates to:
  /// **'Its accounts are kept apart and never converted. It cannot be changed after the first account in it.'**
  String get secondCurrencyHint;

  /// No description provided for @secondCurrencyFixed.
  ///
  /// In en, this message translates to:
  /// **'An account is in this currency'**
  String get secondCurrencyFixed;

  /// No description provided for @secondCurrencyLedger.
  ///
  /// In en, this message translates to:
  /// **'The ledger with {login} is in this currency. Break the link to change it.'**
  String secondCurrencyLedger(String login);

  /// No description provided for @secondThreshold.
  ///
  /// In en, this message translates to:
  /// **'Large in the second currency'**
  String get secondThreshold;

  /// No description provided for @modulesSecondCurrencyText.
  ///
  /// In en, this message translates to:
  /// **'Separate accounts and exchange'**
  String get modulesSecondCurrencyText;

  /// No description provided for @moduleOffRefusal.
  ///
  /// In en, this message translates to:
  /// **'This module is off'**
  String get moduleOffRefusal;

  /// No description provided for @exchange.
  ///
  /// In en, this message translates to:
  /// **'Exchange'**
  String get exchange;

  /// No description provided for @exchangeEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit the exchange'**
  String get exchangeEdit;

  /// No description provided for @exchangeGave.
  ///
  /// In en, this message translates to:
  /// **'I gave'**
  String get exchangeGave;

  /// No description provided for @exchangeReceived.
  ///
  /// In en, this message translates to:
  /// **'I received'**
  String get exchangeReceived;

  /// No description provided for @exchangeIsInto.
  ///
  /// In en, this message translates to:
  /// **'Into the second currency'**
  String get exchangeIsInto;

  /// No description provided for @exchangeIsFrom.
  ///
  /// In en, this message translates to:
  /// **'From the second currency'**
  String get exchangeIsFrom;

  /// No description provided for @exchangeReceivedOn.
  ///
  /// In en, this message translates to:
  /// **'Received on'**
  String get exchangeReceivedOn;

  /// No description provided for @exchangeAmountReceived.
  ///
  /// In en, this message translates to:
  /// **'Amount received'**
  String get exchangeAmountReceived;

  /// No description provided for @exchangeGivenFrom.
  ///
  /// In en, this message translates to:
  /// **'Given from'**
  String get exchangeGivenFrom;

  /// No description provided for @exchangeAmountGiven.
  ///
  /// In en, this message translates to:
  /// **'Amount given'**
  String get exchangeAmountGiven;

  /// No description provided for @exchangeNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded yet'**
  String get exchangeNotRecorded;

  /// No description provided for @exchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get exchangeRate;

  /// No description provided for @exchangeInto.
  ///
  /// In en, this message translates to:
  /// **'Exchange into the second currency'**
  String get exchangeInto;

  /// No description provided for @exchangeFrom.
  ///
  /// In en, this message translates to:
  /// **'Exchange from the second currency'**
  String get exchangeFrom;

  /// No description provided for @exchangeNeither.
  ///
  /// In en, this message translates to:
  /// **'Neither spending nor income.'**
  String get exchangeNeither;

  /// No description provided for @exchangeLineInto.
  ///
  /// In en, this message translates to:
  /// **'Exchange into the second currency: {amount}'**
  String exchangeLineInto(String amount);

  /// No description provided for @exchangeLineFrom.
  ///
  /// In en, this message translates to:
  /// **'Exchange from the second currency: {amount}'**
  String exchangeLineFrom(String amount);

  /// No description provided for @exchangeLineIntoText.
  ///
  /// In en, this message translates to:
  /// **'A separate line of the period, not everyday spending.'**
  String get exchangeLineIntoText;

  /// No description provided for @exchangeLineFromText.
  ///
  /// In en, this message translates to:
  /// **'A separate line of the period, not income.'**
  String get exchangeLineFromText;

  /// No description provided for @exchangeBothAmounts.
  ///
  /// In en, this message translates to:
  /// **'Both real amounts are needed.'**
  String get exchangeBothAmounts;

  /// No description provided for @exchangeCheck.
  ///
  /// In en, this message translates to:
  /// **'Check both amounts: the rate is counted from them again.'**
  String get exchangeCheck;

  /// No description provided for @exchangeSave.
  ///
  /// In en, this message translates to:
  /// **'Save the exchange'**
  String get exchangeSave;

  /// No description provided for @exchangeSaveBoth.
  ///
  /// In en, this message translates to:
  /// **'Both amounts are right, save'**
  String get exchangeSaveBoth;

  /// No description provided for @exchangeSaved.
  ///
  /// In en, this message translates to:
  /// **'The exchange is saved'**
  String get exchangeSaved;

  /// No description provided for @exchangeNoAccount.
  ///
  /// In en, this message translates to:
  /// **'An exchange needs an account in each currency'**
  String get exchangeNoAccount;

  /// No description provided for @exchangeNoSecondAccount.
  ///
  /// In en, this message translates to:
  /// **'Add one in the second currency first.'**
  String get exchangeNoSecondAccount;

  /// No description provided for @exchangeNoMainAccount.
  ///
  /// In en, this message translates to:
  /// **'Add one in the main currency first.'**
  String get exchangeNoMainAccount;

  /// No description provided for @exchangeGone.
  ///
  /// In en, this message translates to:
  /// **'This exchange is no longer there'**
  String get exchangeGone;

  /// No description provided for @exchangeGoneText.
  ///
  /// In en, this message translates to:
  /// **'It was deleted, or one of its transactions is something else now.'**
  String get exchangeGoneText;

  /// No description provided for @exchangeRefused.
  ///
  /// In en, this message translates to:
  /// **'The exchange could not be saved'**
  String get exchangeRefused;

  /// No description provided for @exchangeRefusedText.
  ///
  /// In en, this message translates to:
  /// **'An account or a transaction has changed since. Go back and look again.'**
  String get exchangeRefusedText;

  /// No description provided for @exchangeLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The exchange may have been saved already'**
  String get exchangeLeaveWarning;

  /// No description provided for @exchangeSideWaits.
  ///
  /// In en, this message translates to:
  /// **'One side may be recorded twice'**
  String get exchangeSideWaits;

  /// No description provided for @exchangeSideWaitsText.
  ///
  /// In en, this message translates to:
  /// **'Decide about it in “Review” first.'**
  String get exchangeSideWaitsText;

  /// No description provided for @accountCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get accountCurrency;

  /// No description provided for @accountCurrencyMain.
  ///
  /// In en, this message translates to:
  /// **'Main: {code}'**
  String accountCurrencyMain(String code);

  /// No description provided for @accountCurrencySecond.
  ///
  /// In en, this message translates to:
  /// **'Second: {code}'**
  String accountCurrencySecond(String code);

  /// No description provided for @transactionExchange.
  ///
  /// In en, this message translates to:
  /// **'exchange'**
  String get transactionExchange;

  /// No description provided for @transactionShared.
  ///
  /// In en, this message translates to:
  /// **'shared expense'**
  String get transactionShared;

  /// No description provided for @transactionSettlement.
  ///
  /// In en, this message translates to:
  /// **'settlement'**
  String get transactionSettlement;

  /// No description provided for @sharesMismatch.
  ///
  /// In en, this message translates to:
  /// **'The shares are not the whole amount'**
  String get sharesMismatch;

  /// No description provided for @pairBroken.
  ///
  /// In en, this message translates to:
  /// **'The link with this joint payer is broken'**
  String get pairBroken;

  /// No description provided for @pairBrokenText.
  ///
  /// In en, this message translates to:
  /// **'The shared ledger can only be read.'**
  String get pairBrokenText;

  /// No description provided for @exchangeTo.
  ///
  /// In en, this message translates to:
  /// **'Exchange to {account}'**
  String exchangeTo(String account);

  /// No description provided for @exchangeFromAccount.
  ///
  /// In en, this message translates to:
  /// **'Exchange from {account}'**
  String exchangeFromAccount(String account);

  /// No description provided for @exchangeModuleOff.
  ///
  /// In en, this message translates to:
  /// **'The module “Second currency” is off: turn it on in the settings to change this exchange'**
  String get exchangeModuleOff;

  /// No description provided for @exchangeInArchive.
  ///
  /// In en, this message translates to:
  /// **'One of its accounts is in the archive: restore it to make this something else'**
  String get exchangeInArchive;

  /// No description provided for @exchangeDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the exchange?'**
  String get exchangeDeleteTitle;

  /// No description provided for @exchangeUndoText.
  ///
  /// In en, this message translates to:
  /// **'The exchange is taken apart, both transactions stay. The other one waits in “Review”, and so does this one if it is large or was decided there.'**
  String get exchangeUndoText;

  /// No description provided for @cancelledExchange.
  ///
  /// In en, this message translates to:
  /// **'The exchange is taken apart, its other transaction waits in “Review”.'**
  String get cancelledExchange;

  /// No description provided for @exchangeRateChanged.
  ///
  /// In en, this message translates to:
  /// **'Rate changed'**
  String get exchangeRateChanged;

  /// No description provided for @exchangeOtherAnswerText.
  ///
  /// In en, this message translates to:
  /// **'The exchange is then taken apart, and its other transaction waits in “Review”.'**
  String get exchangeOtherAnswerText;

  /// No description provided for @feedSecondNote.
  ///
  /// In en, this message translates to:
  /// **'The balances of these accounts are not part of the forecast or “can spend”: they are in another currency, and nothing is converted.'**
  String get feedSecondNote;

  /// No description provided for @exchangeLastOn.
  ///
  /// In en, this message translates to:
  /// **'last on {day}'**
  String exchangeLastOn(String day);

  /// No description provided for @accountSecondNote.
  ///
  /// In en, this message translates to:
  /// **'in the second currency'**
  String get accountSecondNote;

  /// No description provided for @entryBetweenCurrencies.
  ///
  /// In en, this message translates to:
  /// **'Between two currencies it is an exchange: open “More”, then “Exchange”.'**
  String get entryBetweenCurrencies;

  /// No description provided for @sourceAccountHidden.
  ///
  /// In en, this message translates to:
  /// **'The account of this app is in the second currency, and that module is off. Its notifications are still recorded.'**
  String get sourceAccountHidden;

  /// No description provided for @duplicateExchangeApart.
  ///
  /// In en, this message translates to:
  /// **'The exchange of the second record is then taken apart, and its other transaction waits in “Review”.'**
  String get duplicateExchangeApart;

  /// No description provided for @rateUnit.
  ///
  /// In en, this message translates to:
  /// **'{many} per 1 {one}'**
  String rateUnit(String many, String one);

  /// No description provided for @staleHoldExchange.
  ///
  /// In en, this message translates to:
  /// **'It is one side of an exchange. If the bank has cancelled it, the exchange is taken apart, and the other transaction waits in “Review”.'**
  String get staleHoldExchange;

  /// No description provided for @staleHoldExchangeOff.
  ///
  /// In en, this message translates to:
  /// **'It is one side of an exchange. If the bank has cancelled it, turn the module “Second currency” on in the settings first.'**
  String get staleHoldExchangeOff;

  /// No description provided for @feedNoMainAccount.
  ///
  /// In en, this message translates to:
  /// **'Add an account in the main currency'**
  String get feedNoMainAccount;

  /// No description provided for @feedNoMainAccountText.
  ///
  /// In en, this message translates to:
  /// **'“Can spend” and the forecast are counted in the main currency only.'**
  String get feedNoMainAccountText;

  /// No description provided for @exchangeUndoSplits.
  ///
  /// In en, this message translates to:
  /// **'“Undo” takes the exchange apart: both transactions stay and wait in “Review”.'**
  String get exchangeUndoSplits;

  /// No description provided for @exchangeSideTaken.
  ///
  /// In en, this message translates to:
  /// **'The other side already has another purpose'**
  String get exchangeSideTaken;

  /// No description provided for @exchangeSideTakenText.
  ///
  /// In en, this message translates to:
  /// **'Another device was first. Choose another transaction or “Not recorded yet”.'**
  String get exchangeSideTakenText;

  /// No description provided for @exchangeSideTakenAlone.
  ///
  /// In en, this message translates to:
  /// **'Another device was first. If the right one is not here yet, choose “Not recorded yet”.'**
  String get exchangeSideTakenAlone;

  /// No description provided for @exchangeSideMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the other side or “Not recorded yet”.'**
  String get exchangeSideMissing;

  /// No description provided for @sharedExpenses.
  ///
  /// In en, this message translates to:
  /// **'Shared expenses'**
  String get sharedExpenses;

  /// No description provided for @modulesSharedText.
  ///
  /// In en, this message translates to:
  /// **'A common ledger with another user'**
  String get modulesSharedText;

  /// No description provided for @pairsText.
  ///
  /// In en, this message translates to:
  /// **'Joint payers on your server'**
  String get pairsText;

  /// No description provided for @pairsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No joint payers yet'**
  String get pairsEmpty;

  /// No description provided for @pairsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Both of you use the app on the same server. Only the shared ledger is visible to the other.'**
  String get pairsEmptyText;

  /// No description provided for @pairsInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get pairsInvite;

  /// No description provided for @pairsInviteLogin.
  ///
  /// In en, this message translates to:
  /// **'Login of the other person'**
  String get pairsInviteLogin;

  /// No description provided for @pairsInviteHint.
  ///
  /// In en, this message translates to:
  /// **'On the same server. Capital and small letters in the login are different. To answer, the other person turns on “Shared expenses” in the settings.'**
  String get pairsInviteHint;

  /// No description provided for @pairsInviteSend.
  ///
  /// In en, this message translates to:
  /// **'Send the invitation'**
  String get pairsInviteSend;

  /// No description provided for @pairsInviteSent.
  ///
  /// In en, this message translates to:
  /// **'The invitation is sent'**
  String get pairsInviteSent;

  /// No description provided for @pairsUserNotFound.
  ///
  /// In en, this message translates to:
  /// **'User not found'**
  String get pairsUserNotFound;

  /// No description provided for @pairsSelf.
  ///
  /// In en, this message translates to:
  /// **'This is your own login'**
  String get pairsSelf;

  /// No description provided for @pairsLinked.
  ///
  /// In en, this message translates to:
  /// **'You already keep shared expenses with {login}'**
  String pairsLinked(String login);

  /// No description provided for @pairsAlreadyInvited.
  ///
  /// In en, this message translates to:
  /// **'{login} has already invited you: go back and answer the invitation'**
  String pairsAlreadyInvited(String login);

  /// No description provided for @pairsOtherCurrency.
  ///
  /// In en, this message translates to:
  /// **'This person does not have {currency} in the app. Ask them to add it.'**
  String pairsOtherCurrency(String currency);

  /// No description provided for @pairsOtherCurrencyChoice.
  ///
  /// In en, this message translates to:
  /// **'This person does not have {currency} in the app. Choose another currency, or ask them to add it.'**
  String pairsOtherCurrencyChoice(String currency);

  /// No description provided for @pairsOwnCurrency.
  ///
  /// In en, this message translates to:
  /// **'You do not have {currency}, the currency of this ledger with {login}'**
  String pairsOwnCurrency(String currency, String login);

  /// No description provided for @pairsCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency of the ledger'**
  String get pairsCurrency;

  /// No description provided for @pairsLedgerIn.
  ///
  /// In en, this message translates to:
  /// **'The ledger will be in {currency}'**
  String pairsLedgerIn(String currency);

  /// No description provided for @pairsCurrencyFinal.
  ///
  /// In en, this message translates to:
  /// **'It cannot be changed later.'**
  String get pairsCurrencyFinal;

  /// No description provided for @pairsSecond.
  ///
  /// In en, this message translates to:
  /// **'It is your second currency: this ledger will not be part of your everyday spending, the forecast or “can spend”.'**
  String get pairsSecond;

  /// No description provided for @pairsAcceptOff.
  ///
  /// In en, this message translates to:
  /// **'To accept, turn on the module “Second currency”'**
  String get pairsAcceptOff;

  /// No description provided for @pairsInviterCurrency.
  ///
  /// In en, this message translates to:
  /// **'{login} cannot keep the ledger in this currency any more. You can decline the invitation.'**
  String pairsInviterCurrency(String login);

  /// No description provided for @pairsChanged.
  ///
  /// In en, this message translates to:
  /// **'The invitation has changed, look at it again'**
  String get pairsChanged;

  /// No description provided for @pairsReceived.
  ///
  /// In en, this message translates to:
  /// **'invites you to keep shared expenses'**
  String get pairsReceived;

  /// No description provided for @pairsReceivedText.
  ///
  /// In en, this message translates to:
  /// **'The other person will see only the shared ledger, nothing else.'**
  String get pairsReceivedText;

  /// No description provided for @pairsAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get pairsAccept;

  /// No description provided for @pairsDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get pairsDecline;

  /// No description provided for @pairsAccepted.
  ///
  /// In en, this message translates to:
  /// **'You keep shared expenses with {login} now'**
  String pairsAccepted(String login);

  /// No description provided for @pairsDeclined.
  ///
  /// In en, this message translates to:
  /// **'The invitation is declined. If you change your mind, invite this person yourself.'**
  String get pairsDeclined;

  /// No description provided for @pairsAnswered.
  ///
  /// In en, this message translates to:
  /// **'This invitation does not wait for an answer any more'**
  String get pairsAnswered;

  /// No description provided for @pairsActive.
  ///
  /// In en, this message translates to:
  /// **'you are linked'**
  String get pairsActive;

  /// No description provided for @pairsBroken.
  ///
  /// In en, this message translates to:
  /// **'the link is broken'**
  String get pairsBroken;

  /// No description provided for @pairsDeletedAccount.
  ///
  /// In en, this message translates to:
  /// **'Deleted account'**
  String get pairsDeletedAccount;

  /// No description provided for @pairsSentOn.
  ///
  /// In en, this message translates to:
  /// **'invitation sent on {day}'**
  String pairsSentOn(String day);

  /// No description provided for @pairsDeclinedMark.
  ///
  /// In en, this message translates to:
  /// **'declined'**
  String get pairsDeclinedMark;

  /// No description provided for @pairsInviteAgain.
  ///
  /// In en, this message translates to:
  /// **'Invite again'**
  String get pairsInviteAgain;

  /// No description provided for @pairsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 invitation waits for your answer} other{{count} invitations wait for your answer}}'**
  String pairsWaiting(int count);

  /// No description provided for @pairsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 joint payer} other{{count} joint payers}}'**
  String pairsCount(int count);

  /// No description provided for @pairsAlreadyInvitedHere.
  ///
  /// In en, this message translates to:
  /// **'{login} has already invited you: answer the invitation in this list'**
  String pairsAlreadyInvitedHere(String login);

  /// No description provided for @pairsOtherCurrencyText.
  ///
  /// In en, this message translates to:
  /// **'Add it as the second currency in the settings, or decline the invitation.'**
  String get pairsOtherCurrencyText;

  /// No description provided for @pairsAgainGone.
  ///
  /// In en, this message translates to:
  /// **'You do not have {currency} in the app any more.'**
  String pairsAgainGone(String currency);

  /// No description provided for @pairsInviteOther.
  ///
  /// In en, this message translates to:
  /// **'To invite in another currency, press “Invite” below.'**
  String get pairsInviteOther;

  /// No description provided for @pairsSecondFixed.
  ///
  /// In en, this message translates to:
  /// **'Your second currency is {currency}, and it cannot be changed: an account or a shared ledger is in it. You can decline the invitation.'**
  String pairsSecondFixed(String currency);

  /// No description provided for @pairsSentWaiting.
  ///
  /// In en, this message translates to:
  /// **'waiting for an answer, sent on {day}'**
  String pairsSentWaiting(String day);

  /// No description provided for @modulesOffShared.
  ///
  /// In en, this message translates to:
  /// **'Your joint payers keep the shared ledger.'**
  String get modulesOffShared;

  /// No description provided for @pairsInvitesYou.
  ///
  /// In en, this message translates to:
  /// **'{login} invites you'**
  String pairsInvitesYou(String login);

  /// No description provided for @pairsTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn it on to answer'**
  String get pairsTurnOn;

  /// No description provided for @pairsAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get pairsAnswer;

  /// No description provided for @pairsInvitationOff.
  ///
  /// In en, this message translates to:
  /// **'Invitation to shared expenses: turn the module on'**
  String get pairsInvitationOff;

  /// No description provided for @pairsInvitationsOff.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} invitation} other{{count} invitations}} to shared expenses: turn the module on'**
  String pairsInvitationsOff(int count);

  /// No description provided for @ledgerText.
  ///
  /// In en, this message translates to:
  /// **'Shared ledger'**
  String get ledgerText;

  /// No description provided for @ledgerNotInCanSpend.
  ///
  /// In en, this message translates to:
  /// **'Not part of “can spend”'**
  String get ledgerNotInCanSpend;

  /// No description provided for @ledgerSecond.
  ///
  /// In en, this message translates to:
  /// **'Not part of your everyday spending, the forecast or “can spend”.'**
  String get ledgerSecond;

  /// No description provided for @ledgerHidden.
  ///
  /// In en, this message translates to:
  /// **'This ledger is in your second currency: turn the module on to see it'**
  String get ledgerHidden;

  /// No description provided for @ledgerBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get ledgerBalance;

  /// No description provided for @ledgerEmpty.
  ///
  /// In en, this message translates to:
  /// **'No shared expenses yet'**
  String get ledgerEmpty;

  /// No description provided for @ledgerEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Record the first one: both of you will see it.'**
  String get ledgerEmptyText;

  /// No description provided for @ledgerRecords.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get ledgerRecords;

  /// No description provided for @ledgerEarlier.
  ///
  /// In en, this message translates to:
  /// **'Show earlier records'**
  String get ledgerEarlier;

  /// No description provided for @ledgerRecordExpense.
  ///
  /// In en, this message translates to:
  /// **'Record an expense'**
  String get ledgerRecordExpense;

  /// No description provided for @ledgerSettleUp.
  ///
  /// In en, this message translates to:
  /// **'Settle up'**
  String get ledgerSettleUp;

  /// No description provided for @ledgerSharesAndLink.
  ///
  /// In en, this message translates to:
  /// **'Shares and the link'**
  String get ledgerSharesAndLink;

  /// No description provided for @ledgerYouPaid.
  ///
  /// In en, this message translates to:
  /// **'You paid'**
  String get ledgerYouPaid;

  /// No description provided for @ledgerTheyPaid.
  ///
  /// In en, this message translates to:
  /// **'{name} paid'**
  String ledgerTheyPaid(String name);

  /// No description provided for @ledgerYouGave.
  ///
  /// In en, this message translates to:
  /// **'You gave {name}'**
  String ledgerYouGave(String name);

  /// No description provided for @ledgerTheyGave.
  ///
  /// In en, this message translates to:
  /// **'{name} gave you'**
  String ledgerTheyGave(String name);

  /// No description provided for @ledgerDeletedTitle.
  ///
  /// In en, this message translates to:
  /// **'{record}, deleted'**
  String ledgerDeletedTitle(String record);

  /// No description provided for @ledgerDeletedBy.
  ///
  /// In en, this message translates to:
  /// **'Deleted by {name}, {when}'**
  String ledgerDeletedBy(String name, String when);

  /// No description provided for @ledgerDeletedByYou.
  ///
  /// In en, this message translates to:
  /// **'You deleted it, {when}'**
  String ledgerDeletedByYou(String when);

  /// No description provided for @ledgerChangedBy.
  ///
  /// In en, this message translates to:
  /// **'Changed by {name}, {when}'**
  String ledgerChangedBy(String name, String when);

  /// No description provided for @ledgerChangedByYou.
  ///
  /// In en, this message translates to:
  /// **'You changed it, {when}'**
  String ledgerChangedByYou(String when);

  /// No description provided for @ledgerSharedEqually.
  ///
  /// In en, this message translates to:
  /// **'shared equally'**
  String get ledgerSharedEqually;

  /// No description provided for @ledgerSharedOwn.
  ///
  /// In en, this message translates to:
  /// **'your share {share}'**
  String ledgerSharedOwn(String share);

  /// No description provided for @ledgerBalanceBecame.
  ///
  /// In en, this message translates to:
  /// **'The balance became {amount}'**
  String ledgerBalanceBecame(String amount);

  /// No description provided for @ledgerWith.
  ///
  /// In en, this message translates to:
  /// **'With {name}'**
  String ledgerWith(String name);

  /// No description provided for @ledgerSharedWith.
  ///
  /// In en, this message translates to:
  /// **'Shared with {name}'**
  String ledgerSharedWith(String name);

  /// No description provided for @ledgerOfIt.
  ///
  /// In en, this message translates to:
  /// **'{owes} of it'**
  String ledgerOfIt(String owes);

  /// No description provided for @ledgerYourShare.
  ///
  /// In en, this message translates to:
  /// **'Your share'**
  String get ledgerYourShare;

  /// No description provided for @ledgerShareOf.
  ///
  /// In en, this message translates to:
  /// **'{name}’s share'**
  String ledgerShareOf(String name);

  /// No description provided for @ledgerYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get ledgerYou;

  /// No description provided for @ledgerExpense.
  ///
  /// In en, this message translates to:
  /// **'Shared expense'**
  String get ledgerExpense;

  /// No description provided for @ledgerSettlement.
  ///
  /// In en, this message translates to:
  /// **'Settlement'**
  String get ledgerSettlement;

  /// No description provided for @ledgerWhatFor.
  ///
  /// In en, this message translates to:
  /// **'What for, if you like'**
  String get ledgerWhatFor;

  /// No description provided for @ledgerWhatForLong.
  ///
  /// In en, this message translates to:
  /// **'This text is too long.'**
  String get ledgerWhatForLong;

  /// No description provided for @ledgerWhoPaid.
  ///
  /// In en, this message translates to:
  /// **'Who paid'**
  String get ledgerWhoPaid;

  /// No description provided for @ledgerWhoGave.
  ///
  /// In en, this message translates to:
  /// **'Who gave the money'**
  String get ledgerWhoGave;

  /// No description provided for @ledgerShares.
  ///
  /// In en, this message translates to:
  /// **'Shares'**
  String get ledgerShares;

  /// No description provided for @ledgerEqual.
  ///
  /// In en, this message translates to:
  /// **'Equal'**
  String get ledgerEqual;

  /// No description provided for @ledgerPercent.
  ///
  /// In en, this message translates to:
  /// **'Percent'**
  String get ledgerPercent;

  /// No description provided for @ledgerAmounts.
  ///
  /// In en, this message translates to:
  /// **'Amounts'**
  String get ledgerAmounts;

  /// No description provided for @ledgerPercentOf.
  ///
  /// In en, this message translates to:
  /// **'{name}, %'**
  String ledgerPercentOf(String name);

  /// No description provided for @ledgerPercentText.
  ///
  /// In en, this message translates to:
  /// **'{name}: {percent}%'**
  String ledgerPercentText(String name, String percent);

  /// No description provided for @ledgerMismatch.
  ///
  /// In en, this message translates to:
  /// **'The shares are {shares}, the expense is {amount}'**
  String ledgerMismatch(String shares, String amount);

  /// No description provided for @ledgerShareOutMore.
  ///
  /// In en, this message translates to:
  /// **'Share out {amount} more.'**
  String ledgerShareOutMore(String amount);

  /// No description provided for @ledgerShareOutLess.
  ///
  /// In en, this message translates to:
  /// **'Make the shares {amount} smaller.'**
  String ledgerShareOutLess(String amount);

  /// No description provided for @ledgerPercentMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole percent from 0 to 100.'**
  String get ledgerPercentMissing;

  /// No description provided for @ledgerSharesMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter both shares.'**
  String get ledgerSharesMissing;

  /// No description provided for @ledgerPartnerSees.
  ///
  /// In en, this message translates to:
  /// **'{name} will see the change'**
  String ledgerPartnerSees(String name);

  /// No description provided for @ledgerHistoryKeeps.
  ///
  /// In en, this message translates to:
  /// **'The history keeps who changed what and when.'**
  String get ledgerHistoryKeeps;

  /// No description provided for @ledgerWas.
  ///
  /// In en, this message translates to:
  /// **'was {amount}'**
  String ledgerWas(String amount);

  /// No description provided for @ledgerTransactionStays.
  ///
  /// In en, this message translates to:
  /// **'Your transaction stays as it is: {amount}.'**
  String ledgerTransactionStays(String amount);

  /// No description provided for @ledgerPayerDetaches.
  ///
  /// In en, this message translates to:
  /// **'Your transaction will not belong to this record any more.'**
  String get ledgerPayerDetaches;

  /// No description provided for @ledgerChangedMeanwhile.
  ///
  /// In en, this message translates to:
  /// **'The record was changed while it was open here'**
  String get ledgerChangedMeanwhile;

  /// No description provided for @ledgerChangedMeanwhileText.
  ///
  /// In en, this message translates to:
  /// **'Only what you change here is saved. The rest stays as it is in the ledger, not as it is on this screen.'**
  String get ledgerChangedMeanwhileText;

  /// No description provided for @ledgerRecordDeleted.
  ///
  /// In en, this message translates to:
  /// **'This record is deleted'**
  String get ledgerRecordDeleted;

  /// No description provided for @ledgerRecordDeletedText.
  ///
  /// In en, this message translates to:
  /// **'It stays in the history and is not counted.'**
  String get ledgerRecordDeletedText;

  /// No description provided for @ledgerRecordGone.
  ///
  /// In en, this message translates to:
  /// **'This record is not here any more'**
  String get ledgerRecordGone;

  /// No description provided for @ledgerGone.
  ///
  /// In en, this message translates to:
  /// **'This ledger is not here any more'**
  String get ledgerGone;

  /// No description provided for @ledgerUsualShares.
  ///
  /// In en, this message translates to:
  /// **'Usual shares'**
  String get ledgerUsualShares;

  /// No description provided for @ledgerUsualSharesNote.
  ///
  /// In en, this message translates to:
  /// **'For new records. The old ones do not change.'**
  String get ledgerUsualSharesNote;

  /// No description provided for @ledgerUsualSharesSaved.
  ///
  /// In en, this message translates to:
  /// **'The usual shares are saved'**
  String get ledgerUsualSharesSaved;

  /// No description provided for @ledgerBreak.
  ///
  /// In en, this message translates to:
  /// **'Break the link'**
  String get ledgerBreak;

  /// No description provided for @ledgerBreakTitle.
  ///
  /// In en, this message translates to:
  /// **'Break the link with {name}?'**
  String ledgerBreakTitle(String name);

  /// No description provided for @ledgerBreakText.
  ///
  /// In en, this message translates to:
  /// **'New records will not be possible. The history and the final balance stay visible to both of you.'**
  String get ledgerBreakText;

  /// No description provided for @ledgerBreakFinal.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone: a new invitation begins a new ledger.'**
  String get ledgerBreakFinal;

  /// No description provided for @ledgerBroken.
  ///
  /// In en, this message translates to:
  /// **'The link is broken'**
  String get ledgerBroken;

  /// No description provided for @ledgerBrokenText.
  ///
  /// In en, this message translates to:
  /// **'The history stays for both of you, new records are not possible.'**
  String get ledgerBrokenText;

  /// No description provided for @ledgerAccountDeletedText.
  ///
  /// In en, this message translates to:
  /// **'This account was deleted. The history stays with you, new records are not possible.'**
  String get ledgerAccountDeletedText;

  /// No description provided for @ledgerReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get ledgerReadOnly;

  /// No description provided for @ledgerFinalBalance.
  ///
  /// In en, this message translates to:
  /// **'The final balance'**
  String get ledgerFinalBalance;

  /// No description provided for @ledgerSettlementNote.
  ///
  /// In en, this message translates to:
  /// **'Not income and not an expense'**
  String get ledgerSettlementNote;

  /// No description provided for @ledgerSettlementNoteText.
  ///
  /// In en, this message translates to:
  /// **'It only settles the shared balance.'**
  String get ledgerSettlementNoteText;

  /// No description provided for @ledgerRecordSettlement.
  ///
  /// In en, this message translates to:
  /// **'Record the settlement'**
  String get ledgerRecordSettlement;

  /// No description provided for @ledgerYourTransaction.
  ///
  /// In en, this message translates to:
  /// **'Your transaction'**
  String get ledgerYourTransaction;

  /// No description provided for @ledgerDeleteSeen.
  ///
  /// In en, this message translates to:
  /// **'{name} will see in the history that you deleted it.'**
  String ledgerDeleteSeen(String name);

  /// No description provided for @ledgerDeleteNoTransaction.
  ///
  /// In en, this message translates to:
  /// **'None of your transactions belongs to it: your balances do not change.'**
  String get ledgerDeleteNoTransaction;

  /// No description provided for @ledgerRefused.
  ///
  /// In en, this message translates to:
  /// **'The record could not be saved'**
  String get ledgerRefused;

  /// No description provided for @ledgerRefusedText.
  ///
  /// In en, this message translates to:
  /// **'The record, the account or the transaction has changed since. Go back and look again.'**
  String get ledgerRefusedText;

  /// No description provided for @ledgerLeaveText.
  ///
  /// In en, this message translates to:
  /// **'Check the shared ledger when there is a connection.'**
  String get ledgerLeaveText;

  /// No description provided for @ledgerExpenseOption.
  ///
  /// In en, this message translates to:
  /// **'Paid for both of you'**
  String get ledgerExpenseOption;

  /// No description provided for @ledgerSettlementOption.
  ///
  /// In en, this message translates to:
  /// **'With a joint payer'**
  String get ledgerSettlementOption;

  /// No description provided for @ledgerWithWhom.
  ///
  /// In en, this message translates to:
  /// **'With whom'**
  String get ledgerWithWhom;

  /// No description provided for @ledgerWhomMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose a joint payer.'**
  String get ledgerWhomMissing;

  /// No description provided for @ledgerWhomGone.
  ///
  /// In en, this message translates to:
  /// **'The link with this joint payer is broken.'**
  String get ledgerWhomGone;

  /// No description provided for @ledgerThere.
  ///
  /// In en, this message translates to:
  /// **'Already in the ledger'**
  String get ledgerThere;

  /// No description provided for @ledgerThereNote.
  ///
  /// In en, this message translates to:
  /// **'Recorded by {name}, {when}'**
  String ledgerThereNote(String name, String when);

  /// No description provided for @ledgerThereGone.
  ///
  /// In en, this message translates to:
  /// **'Choose again: the record you chose cannot be used any more.'**
  String get ledgerThereGone;

  /// No description provided for @ledgerDiffer.
  ///
  /// In en, this message translates to:
  /// **'The amounts differ: your transaction is {transaction}, the record is {record}'**
  String ledgerDiffer(String transaction, String record);

  /// No description provided for @ledgerDifferText.
  ///
  /// In en, this message translates to:
  /// **'Both stay as they are.'**
  String get ledgerDifferText;

  /// No description provided for @ledgerLink.
  ///
  /// In en, this message translates to:
  /// **'Link to the record'**
  String get ledgerLink;

  /// No description provided for @ledgerEffectGone.
  ///
  /// In en, this message translates to:
  /// **'The record is deleted from the shared ledger too.'**
  String get ledgerEffectGone;

  /// No description provided for @ledgerEffectStays.
  ///
  /// In en, this message translates to:
  /// **'The record in the shared ledger stays as it is.'**
  String get ledgerEffectStays;

  /// No description provided for @ledgerMayFollow.
  ///
  /// In en, this message translates to:
  /// **'The record in the shared ledger changes with this transaction only if it was made from it.'**
  String get ledgerMayFollow;

  /// No description provided for @ledgerEffectBelow.
  ///
  /// In en, this message translates to:
  /// **'{name}’s share is {amount}: the shared expense cannot be smaller. Change the shares in the ledger first.'**
  String ledgerEffectBelow(String name, String amount);

  /// No description provided for @ledgerOffDeleted.
  ///
  /// In en, this message translates to:
  /// **'Its record in the module “Shared expenses” is deleted too.'**
  String get ledgerOffDeleted;

  /// No description provided for @ledgerOffFollows.
  ///
  /// In en, this message translates to:
  /// **'Its record in the module “Shared expenses” changes too.'**
  String get ledgerOffFollows;

  /// No description provided for @ledgerModuleOff.
  ///
  /// In en, this message translates to:
  /// **'The module “Shared expenses” is off: turn it on in the settings to change what this was'**
  String get ledgerModuleOff;

  /// No description provided for @ledgerBrokenPurpose.
  ///
  /// In en, this message translates to:
  /// **'The link with {name} is broken: what this was cannot be changed'**
  String ledgerBrokenPurpose(String name);

  /// No description provided for @ledgerCancelledGone.
  ///
  /// In en, this message translates to:
  /// **'The record is deleted from the shared ledger.'**
  String get ledgerCancelledGone;

  /// No description provided for @ledgerCancelledStays.
  ///
  /// In en, this message translates to:
  /// **'The record stays in the shared ledger, without this transaction.'**
  String get ledgerCancelledStays;

  /// No description provided for @ledgerUndoDeletes.
  ///
  /// In en, this message translates to:
  /// **'Shared ledger with {name}. “Undo” deletes the record.'**
  String ledgerUndoDeletes(String name);

  /// No description provided for @ledgerUndoKeeps.
  ///
  /// In en, this message translates to:
  /// **'Shared ledger with {name}. “Undo” keeps the record.'**
  String ledgerUndoKeeps(String name);

  /// No description provided for @ledgerStaleHold.
  ///
  /// In en, this message translates to:
  /// **'If the bank has cancelled it, its record in the shared ledger is deleted too.'**
  String get ledgerStaleHold;

  /// No description provided for @ledgerStaleHoldStays.
  ///
  /// In en, this message translates to:
  /// **'If the bank has cancelled it, the record in the shared ledger stays as it is.'**
  String get ledgerStaleHoldStays;

  /// No description provided for @ledgerStaleHoldOff.
  ///
  /// In en, this message translates to:
  /// **'If the bank has cancelled it, its record in the module “Shared expenses” is deleted too.'**
  String get ledgerStaleHoldOff;

  /// No description provided for @ledgerStaysApart.
  ///
  /// In en, this message translates to:
  /// **'The record of the second one stays in the shared ledger, without it.'**
  String get ledgerStaysApart;

  /// No description provided for @ledgerOneGoes.
  ///
  /// In en, this message translates to:
  /// **'Both are in one shared ledger: the record of the second one is deleted.'**
  String get ledgerOneGoes;

  /// No description provided for @ledgerOwesYou.
  ///
  /// In en, this message translates to:
  /// **'owes you'**
  String get ledgerOwesYou;

  /// No description provided for @ledgerYouOwe.
  ///
  /// In en, this message translates to:
  /// **'you owe'**
  String get ledgerYouOwe;

  /// No description provided for @ledgerSettled.
  ///
  /// In en, this message translates to:
  /// **'settled'**
  String get ledgerSettled;

  /// No description provided for @ledgerSharesChanged.
  ///
  /// In en, this message translates to:
  /// **'Shares changed'**
  String get ledgerSharesChanged;

  /// No description provided for @ledgerPayerChanged.
  ///
  /// In en, this message translates to:
  /// **'Who paid changed'**
  String get ledgerPayerChanged;

  /// No description provided for @ledgerDayChanged.
  ///
  /// In en, this message translates to:
  /// **'Day changed'**
  String get ledgerDayChanged;

  /// No description provided for @ledgerWhatForChanged.
  ///
  /// In en, this message translates to:
  /// **'What for changed'**
  String get ledgerWhatForChanged;

  /// No description provided for @ledgerNothingSaid.
  ///
  /// In en, this message translates to:
  /// **'not said'**
  String get ledgerNothingSaid;

  /// No description provided for @ledgerMade.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get ledgerMade;

  /// No description provided for @ledgerWhoGaveMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose who gave the money.'**
  String get ledgerWhoGaveMissing;

  /// No description provided for @ledgerThereMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose a record or “New record”.'**
  String get ledgerThereMissing;

  /// No description provided for @ledgerNoTransaction.
  ///
  /// In en, this message translates to:
  /// **'No transaction of yours is here'**
  String get ledgerNoTransaction;

  /// No description provided for @ledgerPartnerSeesNot.
  ///
  /// In en, this message translates to:
  /// **'The transaction and the account stay yours only.'**
  String get ledgerPartnerSeesNot;

  /// No description provided for @ledgerUsualSharesNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The usual shares are not saved'**
  String get ledgerUsualSharesNotSaved;

  /// No description provided for @ledgerUsualSharesNotSavedText.
  ///
  /// In en, this message translates to:
  /// **'What you have chosen will be lost.'**
  String get ledgerUsualSharesNotSavedText;

  /// No description provided for @ledgerDeletedPurpose.
  ///
  /// In en, this message translates to:
  /// **'The account of the joint payer is deleted: what this was cannot be changed'**
  String get ledgerDeletedPurpose;

  /// No description provided for @ledgerThereMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get ledgerThereMore;

  /// No description provided for @ledgerThereChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a record of the ledger'**
  String get ledgerThereChoose;

  /// No description provided for @ledgerNow.
  ///
  /// In en, this message translates to:
  /// **'Now: {values}'**
  String ledgerNow(String values);

  /// No description provided for @ledgerNowNoWhatFor.
  ///
  /// In en, this message translates to:
  /// **'no “What for”'**
  String get ledgerNowNoWhatFor;

  /// No description provided for @ledgerNoAccountShare.
  ///
  /// In en, this message translates to:
  /// **'No balance changes, your everyday spending becomes smaller by {name}’s share'**
  String ledgerNoAccountShare(String name);

  /// No description provided for @ledgerNoAccountShareOf.
  ///
  /// In en, this message translates to:
  /// **'No balance changes, your everyday spending becomes smaller by {amount} ({name}’s share)'**
  String ledgerNoAccountShareOf(String amount, String name);

  /// No description provided for @ledgerNoAccountGave.
  ///
  /// In en, this message translates to:
  /// **'No balance changes, your everyday spending becomes smaller by this amount'**
  String get ledgerNoAccountGave;

  /// No description provided for @ledgerNoAccountGaveOf.
  ///
  /// In en, this message translates to:
  /// **'No balance changes, your everyday spending becomes smaller by {amount}'**
  String ledgerNoAccountGaveOf(String amount);

  /// No description provided for @ledgerNoAccountGot.
  ///
  /// In en, this message translates to:
  /// **'No balance changes, your everyday spending becomes larger by this amount'**
  String get ledgerNoAccountGot;

  /// No description provided for @ledgerNoAccountGotOf.
  ///
  /// In en, this message translates to:
  /// **'No balance changes, your everyday spending becomes larger by {amount}'**
  String ledgerNoAccountGotOf(String amount);

  /// No description provided for @ledgerFromOtherAccount.
  ///
  /// In en, this message translates to:
  /// **'From an account in another currency'**
  String get ledgerFromOtherAccount;

  /// No description provided for @ledgerToOtherAccount.
  ///
  /// In en, this message translates to:
  /// **'To an account in another currency'**
  String get ledgerToOtherAccount;

  /// No description provided for @ledgerOtherNotLeft.
  ///
  /// In en, this message translates to:
  /// **'Your everyday spending does not change: the money did not leave your accounts in {currency}. The balance of that account does not change either: record the payment there separately.'**
  String ledgerOtherNotLeft(String currency);

  /// No description provided for @ledgerOtherNotCome.
  ///
  /// In en, this message translates to:
  /// **'Your everyday spending does not change: the money did not come to your accounts in {currency}. The balance of that account does not change either: record the money that came there separately.'**
  String ledgerOtherNotCome(String currency);

  /// No description provided for @ledgerOtherRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'The balance of that account does not change: record the payment there separately.'**
  String get ledgerOtherRecordPayment;

  /// No description provided for @ledgerOtherRecordMoney.
  ///
  /// In en, this message translates to:
  /// **'The balance of that account does not change: record the money that came there separately.'**
  String get ledgerOtherRecordMoney;

  /// No description provided for @ledgerOnlyYou.
  ///
  /// In en, this message translates to:
  /// **'Only you see this.'**
  String get ledgerOnlyYou;

  /// No description provided for @ledgerPartnerSeesExpense.
  ///
  /// In en, this message translates to:
  /// **'{name} will see the amount, the day, the shares and “What for”'**
  String ledgerPartnerSeesExpense(String name);

  /// No description provided for @ledgerPartnerSeesSettlement.
  ///
  /// In en, this message translates to:
  /// **'{name} will see the amount and the day, but not the transaction or the account.'**
  String ledgerPartnerSeesSettlement(String name);

  /// No description provided for @ledgerThereNoteOwn.
  ///
  /// In en, this message translates to:
  /// **'Recorded by you, with {name}, {when}'**
  String ledgerThereNoteOwn(String name, String when);

  /// No description provided for @ledgerLinkHow.
  ///
  /// In en, this message translates to:
  /// **'If you have one of this money, open it in the review or in the history, choose “{option}”, then this record.'**
  String ledgerLinkHow(String option);

  /// No description provided for @ledgerUndoneDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted the record of this transaction in the shared ledger.'**
  String ledgerUndoneDeleted(String name);

  /// No description provided for @ledgerUndonePayer.
  ///
  /// In en, this message translates to:
  /// **'{name} corrected who paid in the shared record of this transaction.'**
  String ledgerUndonePayer(String name);

  /// No description provided for @ledgerEffectAmount.
  ///
  /// In en, this message translates to:
  /// **'The record in the shared ledger becomes {amount}, {name} will see the change.'**
  String ledgerEffectAmount(String amount, String name);

  /// No description provided for @ledgerEffectDay.
  ///
  /// In en, this message translates to:
  /// **'The day of the record in the shared ledger becomes {day}, {name} will see the change.'**
  String ledgerEffectDay(String day, String name);

  /// No description provided for @ledgerEffectAmountDay.
  ///
  /// In en, this message translates to:
  /// **'The record in the shared ledger becomes {amount}, {day}: {name} will see the change.'**
  String ledgerEffectAmountDay(String amount, String day, String name);

  /// No description provided for @scenarios.
  ///
  /// In en, this message translates to:
  /// **'Scenarios'**
  String get scenarios;

  /// No description provided for @modulesScenariosText.
  ///
  /// In en, this message translates to:
  /// **'See the future with another income or expense'**
  String get modulesScenariosText;

  /// No description provided for @scenariosText.
  ///
  /// In en, this message translates to:
  /// **'Scenarios do not change the plan'**
  String get scenariosText;

  /// No description provided for @scenariosOn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 scenario is on} other{{count} scenarios are on}}'**
  String scenariosOn(int count);

  /// No description provided for @scenariosFull.
  ///
  /// In en, this message translates to:
  /// **'There are too many scenarios'**
  String get scenariosFull;

  /// No description provided for @scenariosFullText.
  ///
  /// In en, this message translates to:
  /// **'Delete one to add another.'**
  String get scenariosFullText;

  /// No description provided for @scenarioEmpty.
  ///
  /// In en, this message translates to:
  /// **'What happens if you work less?'**
  String get scenarioEmpty;

  /// No description provided for @scenarioEmptyExample.
  ///
  /// In en, this message translates to:
  /// **'For example: an expected income of {income} instead of {was} from {date}.'**
  String scenarioEmptyExample(String income, String was, String date);

  /// No description provided for @scenarioEmptyText.
  ///
  /// In en, this message translates to:
  /// **'You will see it over your forecast, and the plan stays as it is.'**
  String get scenarioEmptyText;

  /// No description provided for @scenarioTry.
  ///
  /// In en, this message translates to:
  /// **'Try this example'**
  String get scenarioTry;

  /// No description provided for @scenarioExample.
  ///
  /// In en, this message translates to:
  /// **'Working less'**
  String get scenarioExample;

  /// No description provided for @scenarioNew.
  ///
  /// In en, this message translates to:
  /// **'New scenario'**
  String get scenarioNew;

  /// No description provided for @scenario.
  ///
  /// In en, this message translates to:
  /// **'Scenario'**
  String get scenario;

  /// No description provided for @scenarioLine.
  ///
  /// In en, this message translates to:
  /// **'{what}: {content}, from {date}'**
  String scenarioLine(String what, String content, String date);

  /// No description provided for @scenarioLineOnce.
  ///
  /// In en, this message translates to:
  /// **'{what}: {content}, {date}'**
  String scenarioLineOnce(String what, String content, String date);

  /// No description provided for @scenarioLinesMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more change} other{{count} more changes}}'**
  String scenarioLinesMore(int count);

  /// No description provided for @scenarioFrom.
  ///
  /// In en, this message translates to:
  /// **'{what}, from {date}'**
  String scenarioFrom(String what, String date);

  /// No description provided for @scenarioShort.
  ///
  /// In en, this message translates to:
  /// **'{name}: short by {amount} on {date}'**
  String scenarioShort(String name, String amount, String date);

  /// No description provided for @scenarioShortUsual.
  ///
  /// In en, this message translates to:
  /// **'Even with usual income.'**
  String get scenarioShortUsual;

  /// No description provided for @scenarioShortCautious.
  ///
  /// In en, this message translates to:
  /// **'If income is cautious.'**
  String get scenarioShortCautious;

  /// No description provided for @scenarioOnlyShown.
  ///
  /// In en, this message translates to:
  /// **'Your plan and “can spend” do not change.'**
  String get scenarioOnlyShown;

  /// No description provided for @scenarioShowFeed.
  ///
  /// In en, this message translates to:
  /// **'Show in the feed'**
  String get scenarioShowFeed;

  /// No description provided for @scenarioShown.
  ///
  /// In en, this message translates to:
  /// **'Shown in the feed'**
  String get scenarioShown;

  /// No description provided for @scenarioShownOf.
  ///
  /// In en, this message translates to:
  /// **'Shown in the feed: “{name}”'**
  String scenarioShownOf(String name);

  /// No description provided for @scenarioTooLarge.
  ///
  /// In en, this message translates to:
  /// **'{name}: the amounts are too large to count'**
  String scenarioTooLarge(String name);

  /// No description provided for @scenarioChanges.
  ///
  /// In en, this message translates to:
  /// **'Changes'**
  String get scenarioChanges;

  /// No description provided for @scenarioAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a change'**
  String get scenarioAdd;

  /// No description provided for @scenarioAddIt.
  ///
  /// In en, this message translates to:
  /// **'Add the change'**
  String get scenarioAddIt;

  /// No description provided for @scenarioChangesMissing.
  ///
  /// In en, this message translates to:
  /// **'Add a change.'**
  String get scenarioChangesMissing;

  /// No description provided for @scenarioChangesFull.
  ///
  /// In en, this message translates to:
  /// **'A scenario has at most {count} changes.'**
  String scenarioChangesFull(int count);

  /// No description provided for @scenarioDeleteChange.
  ///
  /// In en, this message translates to:
  /// **'Delete the change'**
  String get scenarioDeleteChange;

  /// No description provided for @scenarioSaveShow.
  ///
  /// In en, this message translates to:
  /// **'Save and show in the feed'**
  String get scenarioSaveShow;

  /// No description provided for @scenarioSaved.
  ///
  /// In en, this message translates to:
  /// **'The scenario is saved'**
  String get scenarioSaved;

  /// No description provided for @scenarioLeaveWarning.
  ///
  /// In en, this message translates to:
  /// **'The scenario may have been added already'**
  String get scenarioLeaveWarning;

  /// No description provided for @scenarioGone.
  ///
  /// In en, this message translates to:
  /// **'The scenario is not there any more'**
  String get scenarioGone;

  /// No description provided for @scenarioGoneText.
  ///
  /// In en, this message translates to:
  /// **'It was deleted on another device, or something in it was.'**
  String get scenarioGoneText;

  /// No description provided for @scenarioSaveFirst.
  ///
  /// In en, this message translates to:
  /// **'Save your changes first.'**
  String get scenarioSaveFirst;

  /// No description provided for @scenarioTurnOnFirst.
  ///
  /// In en, this message translates to:
  /// **'Turn the scenario on first.'**
  String get scenarioTurnOnFirst;

  /// No description provided for @scenarioChangesLost.
  ///
  /// In en, this message translates to:
  /// **'Your changes will not be saved'**
  String get scenarioChangesLost;

  /// No description provided for @scenarioChangesLostText.
  ///
  /// In en, this message translates to:
  /// **'The scenario stays as it was.'**
  String get scenarioChangesLostText;

  /// No description provided for @scenarioNotAdded.
  ///
  /// In en, this message translates to:
  /// **'The scenario is not added yet.'**
  String get scenarioNotAdded;

  /// No description provided for @scenarioNotApplicable.
  ///
  /// In en, this message translates to:
  /// **'not applicable'**
  String get scenarioNotApplicable;

  /// No description provided for @scenarioItemGone.
  ///
  /// In en, this message translates to:
  /// **'deleted from the plan'**
  String get scenarioItemGone;

  /// No description provided for @scenarioIgnored.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One change is ignored} other{{count} changes are ignored}}'**
  String scenarioIgnored(int count);

  /// No description provided for @scenarioIgnoredText.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It is not counted in the feed and will not get into the plan.} other{They are not counted in the feed and will not get into the plan.}}'**
  String scenarioIgnoredText(int count);

  /// No description provided for @scenarioDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the scenario'**
  String get scenarioDelete;

  /// No description provided for @scenarioDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the scenario?'**
  String get scenarioDeleteTitle;

  /// No description provided for @scenarioDeleteText.
  ///
  /// In en, this message translates to:
  /// **'The plan stays as it is'**
  String get scenarioDeleteText;

  /// No description provided for @scenarioDeleted.
  ///
  /// In en, this message translates to:
  /// **'The scenario is deleted'**
  String get scenarioDeleted;

  /// No description provided for @scenarioKind.
  ///
  /// In en, this message translates to:
  /// **'What changes?'**
  String get scenarioKind;

  /// No description provided for @scenarioIncomeText.
  ///
  /// In en, this message translates to:
  /// **'Another amount, rate or hours, or 0'**
  String get scenarioIncomeText;

  /// No description provided for @scenarioNoIncome.
  ///
  /// In en, this message translates to:
  /// **'No income'**
  String get scenarioNoIncome;

  /// No description provided for @scenarioExpense.
  ///
  /// In en, this message translates to:
  /// **'Extra expense'**
  String get scenarioExpense;

  /// No description provided for @scenarioExpenseText.
  ///
  /// In en, this message translates to:
  /// **'Once or in every period'**
  String get scenarioExpenseText;

  /// No description provided for @scenarioContribution.
  ///
  /// In en, this message translates to:
  /// **'Contribution'**
  String get scenarioContribution;

  /// No description provided for @scenarioContributionText.
  ///
  /// In en, this message translates to:
  /// **'To a savings pot or the cushion'**
  String get scenarioContributionText;

  /// No description provided for @scenarioItem.
  ///
  /// In en, this message translates to:
  /// **'Something in the plan'**
  String get scenarioItem;

  /// No description provided for @scenarioItemText.
  ///
  /// In en, this message translates to:
  /// **'A payment, an event, everyday spending'**
  String get scenarioItemText;

  /// No description provided for @scenarioInPlan.
  ///
  /// In en, this message translates to:
  /// **'{amount} in the plan'**
  String scenarioInPlan(String amount);

  /// No description provided for @scenarioNoPots.
  ///
  /// In en, this message translates to:
  /// **'There is no cushion in the plan, and no savings pot without a date.'**
  String get scenarioNoPots;

  /// No description provided for @scenarioNoItems.
  ///
  /// In en, this message translates to:
  /// **'There are no payments, events or everyday spending in the plan.'**
  String get scenarioNoItems;

  /// No description provided for @scenarioWhat.
  ///
  /// In en, this message translates to:
  /// **'What'**
  String get scenarioWhat;

  /// No description provided for @scenarioWhatMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose what changes.'**
  String get scenarioWhatMissing;

  /// No description provided for @scenarioBecomes.
  ///
  /// In en, this message translates to:
  /// **'Becomes'**
  String get scenarioBecomes;

  /// No description provided for @scenarioZero.
  ///
  /// In en, this message translates to:
  /// **'0 means without it.'**
  String get scenarioZero;

  /// No description provided for @scenarioApply.
  ///
  /// In en, this message translates to:
  /// **'Apply scenario'**
  String get scenarioApply;

  /// No description provided for @scenarioApplyTitle.
  ///
  /// In en, this message translates to:
  /// **'Apply scenario?'**
  String get scenarioApplyTitle;

  /// No description provided for @scenarioApplyText.
  ///
  /// In en, this message translates to:
  /// **'The plan will change'**
  String get scenarioApplyText;

  /// No description provided for @scenarioApplyNothing.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to apply.'**
  String get scenarioApplyNothing;

  /// No description provided for @scenarioChanged.
  ///
  /// In en, this message translates to:
  /// **'The scenario has changed, check the list'**
  String get scenarioChanged;

  /// No description provided for @scenarioCheckFirst.
  ///
  /// In en, this message translates to:
  /// **'Check the list first.'**
  String get scenarioCheckFirst;

  /// No description provided for @scenarioChecked.
  ///
  /// In en, this message translates to:
  /// **'The list is right'**
  String get scenarioChecked;

  /// No description provided for @scenarioClosed.
  ///
  /// In en, this message translates to:
  /// **'“{what}” begins in a closed period. Change or delete it in the scenario.'**
  String scenarioClosed(String what);

  /// No description provided for @scenarioOpenChange.
  ///
  /// In en, this message translates to:
  /// **'Open the change'**
  String get scenarioOpenChange;

  /// No description provided for @scenarioClosedFirst.
  ///
  /// In en, this message translates to:
  /// **'Change the scenario first.'**
  String get scenarioClosedFirst;

  /// No description provided for @scenarioApplying.
  ///
  /// In en, this message translates to:
  /// **'Applying'**
  String get scenarioApplying;

  /// No description provided for @scenarioApplied.
  ///
  /// In en, this message translates to:
  /// **'The plan is changed, the scenario is off'**
  String get scenarioApplied;

  /// No description provided for @scenarioKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep it as a scenario'**
  String get scenarioKeep;

  /// No description provided for @scenarioIsOff.
  ///
  /// In en, this message translates to:
  /// **'The scenario is off'**
  String get scenarioIsOff;

  /// No description provided for @scenarioIsOffText.
  ///
  /// In en, this message translates to:
  /// **'It was applied or turned off on another device.'**
  String get scenarioIsOffText;

  /// No description provided for @scenarioWith.
  ///
  /// In en, this message translates to:
  /// **'with the scenario'**
  String get scenarioWith;

  /// No description provided for @scenarioTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get scenarioTurnOff;

  /// No description provided for @scenarioTurnOffOf.
  ///
  /// In en, this message translates to:
  /// **'Turn off “{name}”'**
  String scenarioTurnOffOf(String name);

  /// No description provided for @scenarioChart.
  ///
  /// In en, this message translates to:
  /// **'{name}: usual {usual}, cautious {cautious} on {date}.'**
  String scenarioChart(String name, String usual, String cautious, String date);

  /// No description provided for @scenarioGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals with the scenario'**
  String get scenarioGoals;

  /// No description provided for @scenarioSame.
  ///
  /// In en, this message translates to:
  /// **'no change: {dates}'**
  String scenarioSame(String dates);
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
      <String>['en', 'ru', 'uk'].contains(locale.languageCode);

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
    case 'uk':
      return AppLocalizationsUk();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
