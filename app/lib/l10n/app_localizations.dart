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

  /// No description provided for @mainCurrency.
  ///
  /// In en, this message translates to:
  /// **'Main currency'**
  String get mainCurrency;

  /// No description provided for @mainCurrencyHint.
  ///
  /// In en, this message translates to:
  /// **'The plan and the forecast are counted in it. It cannot be changed after the first account.'**
  String get mainCurrencyHint;

  /// No description provided for @mainCurrencyFixed.
  ///
  /// In en, this message translates to:
  /// **'there is already an account'**
  String get mainCurrencyFixed;

  /// No description provided for @mainCurrencyRefused.
  ///
  /// In en, this message translates to:
  /// **'There is already an account, so the main currency stays as it was.'**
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

  /// No description provided for @setupIncomeNote.
  ///
  /// In en, this message translates to:
  /// **'Payouts can wait'**
  String get setupIncomeNote;

  /// No description provided for @setupIncomeNoteText.
  ///
  /// In en, this message translates to:
  /// **'There is no forecast without them.'**
  String get setupIncomeNoteText;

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
  /// **'It cannot be deleted: its history would be lost.'**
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
  /// **'No forecast yet'**
  String get feedNoIncome;

  /// No description provided for @feedNoIncomeText.
  ///
  /// In en, this message translates to:
  /// **'You will enter the payout day and the income you expect in the Plan section. It is not ready yet.'**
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

  /// No description provided for @feedRefused.
  ///
  /// In en, this message translates to:
  /// **'Not sent: {reason}'**
  String feedRefused(String reason);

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

  /// No description provided for @reviewSoon.
  ///
  /// In en, this message translates to:
  /// **'The review will be here soon'**
  String get reviewSoon;

  /// No description provided for @reviewSoonText.
  ///
  /// In en, this message translates to:
  /// **'Large expenses and other transactions that need your decision.'**
  String get reviewSoonText;

  /// No description provided for @reviewSoonWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry is saved and waits} other{{count} entries are saved and wait}} for your decision. You will see them here.'**
  String reviewSoonWaiting(int count);

  /// No description provided for @planSoon.
  ///
  /// In en, this message translates to:
  /// **'The plan will be here soon'**
  String get planSoon;

  /// No description provided for @planSoonText.
  ///
  /// In en, this message translates to:
  /// **'Income, mandatory payments, everyday spending and events of the year.'**
  String get planSoonText;

  /// No description provided for @savingsSoon.
  ///
  /// In en, this message translates to:
  /// **'The savings will be here soon'**
  String get savingsSoon;

  /// No description provided for @savingsSoonText.
  ///
  /// In en, this message translates to:
  /// **'Goals, the emergency cushion and what goes into them.'**
  String get savingsSoonText;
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
