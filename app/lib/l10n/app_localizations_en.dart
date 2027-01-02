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

  @override
  String get startErrorSignOut => 'Sign out and delete the data';

  @override
  String get tryAgain => 'Try again';

  @override
  String tryAgainOther(String action) {
    return 'It sends “$action” again.';
  }

  @override
  String get back => 'Back';

  @override
  String get signInSubtitle => 'The road from payout to payout';

  @override
  String get signInAddress => 'Server address';

  @override
  String get signInLogin => 'Login';

  @override
  String get signInPassword => 'Password';

  @override
  String get addressMissing => 'Enter the server address.';

  @override
  String get loginMissing => 'Enter the login.';

  @override
  String get signInAction => 'Sign in';

  @override
  String get signInRunning => 'Signing in';

  @override
  String get signInNoSignUp =>
      'There is no sign-up here: the account is created by the administrator of the server.';

  @override
  String get signInWrong => 'Wrong login or password';

  @override
  String signInSuspended(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Sign-in is suspended until $timeString';
  }

  @override
  String get signInSuspendedText => 'There were 5 failed attempts in a row.';

  @override
  String get signInTemporaryExpired =>
      'Temporary password expired, ask the administrator';

  @override
  String get addressInvalid => 'This is not a server address.';

  @override
  String get addressNotHttps => 'The address must start with https://';

  @override
  String get addressNotOnlyServer =>
      'Only the server is needed, without a path or a login.';

  @override
  String get passwordEmpty => 'Enter the password.';

  @override
  String get serverUnavailable => 'Server unavailable';

  @override
  String get serverUnavailableText => 'Check the address and the connection.';

  @override
  String get serverUnavailableShort => 'Check the connection.';

  @override
  String get serverBusy => 'Server busy, try again later';

  @override
  String get serverBusyText => 'This attempt was not counted.';

  @override
  String get connectionNeeded => 'Server connection needed';

  @override
  String get requestRefused => 'The server has refused the request';

  @override
  String get newPasswordForcedTitle => 'Set your own password';

  @override
  String get newPasswordForcedSubtitle => 'You signed in with a temporary one';

  @override
  String get newPasswordTitle => 'Change the password';

  @override
  String get newPasswordTemporary => 'Temporary password';

  @override
  String get newPasswordCurrent => 'Current password';

  @override
  String get newPasswordNew => 'New password';

  @override
  String get newPasswordRepeat => 'Repeat it';

  @override
  String get newPasswordForcedHint =>
      'At least 10 characters, not the login and not the temporary password.';

  @override
  String get newPasswordHint =>
      'At least 10 characters, not the same as the login.';

  @override
  String get newPasswordFirst => 'Change the password first';

  @override
  String get newPasswordFirstText => 'Everything else opens after that.';

  @override
  String get newPasswordForcedAction => 'Save and continue';

  @override
  String get newPasswordRunning => 'Saving';

  @override
  String newPasswordTooShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters',
      one: '1 character',
    );
    return 'Too short: $_temp0, at least 10 are needed.';
  }

  @override
  String get newPasswordTooLong => 'Too long: at most 1,000 characters.';

  @override
  String get newPasswordSameAsLogin =>
      'The password cannot be the same as the login.';

  @override
  String get newPasswordSameAsTemporary =>
      'This is the temporary password. Choose another one.';

  @override
  String get newPasswordNotRepeated => 'The passwords are not the same.';

  @override
  String get newPasswordWrong =>
      'Wrong password. The password was not changed.';

  @override
  String get newPasswordDone => 'The password is changed';

  @override
  String newPasswordSuspended(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Not possible until $timeString';
  }

  @override
  String get newPasswordSuspendedText =>
      'There were 5 wrong passwords in a row.';

  @override
  String get feed => 'Feed';

  @override
  String get review => 'Review';

  @override
  String get plan => 'Plan';

  @override
  String get savings => 'Savings';

  @override
  String get more => 'More';

  @override
  String get devices => 'Devices';

  @override
  String devicesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count devices',
      one: '1 device',
    );
    return '$_temp0';
  }

  @override
  String get devicesSubtitle => 'Where you are signed in';

  @override
  String get devicesThis => 'this device';

  @override
  String get devicesNow => 'now';

  @override
  String get devicesLoading => 'Loading your data';

  @override
  String devicesLastSeen(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMd(localeName);
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return '$dateString, $timeString';
  }

  @override
  String devicesLastSeenYear(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return '$dateString, $timeString';
  }

  @override
  String get devicesEnd => 'End';

  @override
  String get endDeviceTitle => 'End the session?';

  @override
  String get endDeviceText =>
      'This device will have to sign in again. Its unsent records will be deleted.';

  @override
  String get endDeviceAction => 'End the session';

  @override
  String get endDeviceRunning => 'Ending the session';

  @override
  String get endDeviceKeep => 'Keep';

  @override
  String get endDevicePartly => 'Not every session of this device has ended';

  @override
  String endDevicePartlyText(int ended, int count) {
    return '$ended of $count have ended. The device may still be signed in.';
  }

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutText => 'the data will be deleted from this device';

  @override
  String get signOutTitle => 'Sign out?';

  @override
  String signOutUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unsent records will be lost',
      one: '1 unsent record will be lost',
    );
    return '$_temp0';
  }

  @override
  String get signOutUnsentText =>
      'They are not on the server yet. Open the feed: it shows what happens with them.';

  @override
  String get signOutUnknown => 'Unsent records will be lost';

  @override
  String get signOutUnknownText =>
      'The data on this device could not be opened, so it is not known how many there are.';

  @override
  String get signOutAction => 'Sign out and lose them';

  @override
  String get signOutStay => 'Stay signed in';

  @override
  String get signOutRunning => 'Signing out';

  @override
  String get signOutRunningText => 'This can take up to a minute.';

  @override
  String get wipeErrorTitle => 'The data is still on this device';

  @override
  String get wipeErrorText =>
      'It could not be deleted. Try again. If that does not help, start Vektor again.';

  @override
  String get deviceAndroid => 'Android phone';

  @override
  String get deviceIos => 'iPhone or iPad';

  @override
  String get deviceMac => 'Mac';

  @override
  String get deviceLinux => 'Linux computer';

  @override
  String get deviceWindows => 'Windows computer';

  @override
  String deviceWeb(String device) {
    return '$device, web';
  }

  @override
  String get saving => 'Saving';

  @override
  String get save => 'Save';

  @override
  String get continueAction => 'Continue';

  @override
  String get choose => 'Choose';

  @override
  String get search => 'Search';

  @override
  String get searchNothing => 'Nothing found';

  @override
  String stepOf(int step, int count) {
    return 'Step $step of $count';
  }

  @override
  String get setupBasics => 'Start with the basics';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get themeNote => 'only on this device';

  @override
  String get themeMode => 'Mode';

  @override
  String get themeSystem => 'Same as the system';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get palette => 'Palette';

  @override
  String get paletteWarmRoad => 'Warm road';

  @override
  String get paletteSea => 'Sea';

  @override
  String get paletteForest => 'Forest';

  @override
  String get paletteGraphite => 'Graphite';

  @override
  String get iconFollowsTheme => 'Icon follows the theme';

  @override
  String get iconFollowsThemeAndroid =>
      'The icon changes when you leave the app or lock the screen. The app closes then: what you have not saved is lost. Its shortcut on the home screen may disappear or move.';

  @override
  String get iconFollowsThemeWeb => 'The icon of the tab changes.';

  @override
  String get mainCurrency => 'Main currency';

  @override
  String get mainCurrencyHint =>
      'The plan and the forecast are counted in it. It can be changed only while there is nothing in the app yet.';

  @override
  String get mainCurrencyFixed => 'there is already an account';

  @override
  String get mainCurrencyRefused =>
      'The main currency can be changed only while there is nothing in the app yet, so it stays as it was.';

  @override
  String get mainCurrencyLocked =>
      'It cannot be changed: there is already an account.';

  @override
  String get mainCurrencyMissing => 'Choose the main currency.';

  @override
  String get timeZone => 'Time zone';

  @override
  String get timeZoneOfDevice => 'Same as on this device';

  @override
  String get timeZoneNote => 'dates of closed periods do not change';

  @override
  String get timeZoneRefused =>
      'The server does not know this time zone. Choose another one.';

  @override
  String get timeZoneMissing => 'Choose the time zone.';

  @override
  String get timeZoneSearchHint => 'In English, for example Europe/Warsaw.';

  @override
  String get setupResumed => 'You stopped here last time';

  @override
  String get setupResumedText => 'What you entered is saved.';

  @override
  String get setupAccounts => 'Your accounts';

  @override
  String get setupAccountsText => 'With what is on them right now.';

  @override
  String get setupThreshold => 'What is a large expense for you?';

  @override
  String get setupThresholdNote =>
      'Only large ones will ask for your attention';

  @override
  String get setupThresholdNoteText =>
      'Everything smaller is counted as everyday spending.';

  @override
  String get setupIncome => 'When and how much?';

  @override
  String get setupIncomeLater => 'Later';

  @override
  String get threshold => 'Large expense from';

  @override
  String get thresholdFrom => 'From this amount';

  @override
  String get thresholdMissing => 'Enter an amount above zero.';

  @override
  String get amountRefused => 'The server has not accepted this amount.';

  @override
  String get settings => 'Settings';

  @override
  String get accounts => 'Accounts';

  @override
  String get accountsNone => 'No accounts yet';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String get addAccount => 'Add an account';

  @override
  String get addAccountLater => 'Add later';

  @override
  String get accountNew => 'New account';

  @override
  String get accountBalance => 'On it right now';

  @override
  String get accountBalanceMissing => 'Enter what is on it, 0 is fine.';

  @override
  String get accountName => 'Name';

  @override
  String get accountNameRefused => 'A name has at most 200 characters.';

  @override
  String get accountNameMissing => 'Enter a name.';

  @override
  String get accountType => 'Type';

  @override
  String get accountEveryday => 'Everyday';

  @override
  String get accountSavings => 'Savings';

  @override
  String get accountsEveryday => 'Everyday';

  @override
  String get accountsSavings => 'Savings';

  @override
  String get accountEverydayNote => 'everyday';

  @override
  String get accountSavingsNote => 'savings';

  @override
  String get accountAdd => 'Add the account';

  @override
  String get accountAdding => 'Adding';

  @override
  String get accountUnconfirmed =>
      'The account may have been added already. Try again to find out: it will not be added twice.';

  @override
  String get accountLeaveTitle => 'Leave the form?';

  @override
  String get accountLeaveWarning => 'The account may have been added already';

  @override
  String get accountLeaveWarningText =>
      'Check the list when there is a connection.';

  @override
  String get accountLeave => 'Leave';

  @override
  String get accountLeaveStay => 'Stay';

  @override
  String deleteAccountNamed(String name) {
    return 'Delete $name';
  }

  @override
  String get deleteAccountTitle => 'Delete the account?';

  @override
  String get deleteAccountText =>
      'Only an account without transactions can be deleted. Nothing is left after it.';

  @override
  String get deleteAction => 'Delete';

  @override
  String get deleteRunning => 'Deleting';

  @override
  String get accountHasTransactions => 'This account has transactions';

  @override
  String get accountHasTransactionsText =>
      'It cannot be deleted: its history would be lost. In the archive it is out of all calculations, and the history stays.';

  @override
  String get feedEmpty => 'Your feed';

  @override
  String get feedNoAccounts => 'Add an account and the current balance';

  @override
  String get feedNoAccountsText => 'The feed starts from what you have now.';

  @override
  String todayAt(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'today $timeString';
  }

  @override
  String get balanceNotification => 'notification';

  @override
  String get balanceStatement => 'statement';

  @override
  String get balanceManual => 'by hand';

  @override
  String balanceHold(String amount) {
    return 'hold $amount';
  }

  @override
  String balancePosted(String amount) {
    return 'posted $amount';
  }

  @override
  String balanceOld(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'updated $_temp0 ago';
  }

  @override
  String get feedOffline => 'offline';

  @override
  String feedDataAsOf(String moment) {
    return 'Data as of $moment';
  }

  @override
  String get feedCanSpend => 'You can spend';

  @override
  String feedPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String feedInitialPeriod(String from) {
    return 'From $from to the first payout';
  }

  @override
  String feedBalanceAsOf(String date) {
    return 'By the balance as of $date';
  }

  @override
  String feedPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left',
      one: '1 day left',
    );
    return 'per day,\n$_temp0';
  }

  @override
  String get feedUntilPayout => 'until payout';

  @override
  String feedAmountUntilPayout(String amount) {
    return '$amount until payout';
  }

  @override
  String feedUntilPayoutPerDay(String amount) {
    return 'until payout, $amount per day';
  }

  @override
  String get feedInAccounts => 'In everyday accounts';

  @override
  String get feedAfterPayments =>
      'In everyday accounts, less the payments of the month ahead';

  @override
  String get feedMadeOf => 'What it is made of';

  @override
  String get feedDelayed => 'Payout delayed';

  @override
  String feedDelayedText(String date, String today) {
    return 'Expected on $date, today is $today';
  }

  @override
  String get feedPayoutToday => 'The payout is expected today';

  @override
  String get feedInitialNote => 'The first payout starts the plan';

  @override
  String get feedInitialNoteText => 'Until then there is nothing to set aside.';

  @override
  String feedReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things to review',
      one: '1 thing to review',
    );
    return '$_temp0';
  }

  @override
  String get feedNoIncome => 'Set up payouts to see the forecast';

  @override
  String get feedNoIncomeText =>
      'A payout day and the income you expect: usual and cautious.';

  @override
  String get feedNotCounted => 'The numbers cannot be calculated';

  @override
  String get feedNotCountedText =>
      'The total is too large: one of the accounts probably has extra digits. Enter the right balance of that account.';

  @override
  String get feedOpenAccounts => 'Open the accounts';

  @override
  String get feedUnreadable => 'Update the app';

  @override
  String get feedUnreadableText =>
      'The feed comes from a newer version, this one cannot read it.';

  @override
  String get feedAdd => 'Add an expense or income';

  @override
  String get feedProvisional => 'Provisional: not everything is sent yet';

  @override
  String get feedUnsent =>
      'What you entered is saved on this device, sent later';

  @override
  String get feedUnsentText => 'Then the numbers are calculated again.';

  @override
  String feedSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records sent',
      one: '1 record sent',
    );
    return '$_temp0';
  }

  @override
  String feedRefused(String reason) {
    return 'Not sent: $reason';
  }

  @override
  String feedRefusedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Not sent: $count records',
      one: 'Not sent: 1 record',
    );
    return '$_temp0';
  }

  @override
  String get feedRefusedShow => 'Show the records';

  @override
  String get feedRefusedHide => 'Hide the records';

  @override
  String get feedRefusedAccount => 'the account was deleted or archived';

  @override
  String get feedRefusedAccountText =>
      'Enter the record again with another account.';

  @override
  String get feedRefusedFuture => 'its time has not come yet';

  @override
  String get feedRefusedFutureText =>
      'Check the clock of this device and enter the record again.';

  @override
  String get feedReviewedElsewhere => 'Already reviewed on another device';

  @override
  String get feedReviewedElsewhereText => 'You do not need to enter it again.';

  @override
  String get feedRefusedOther => 'the server has not accepted it';

  @override
  String get feedRefusedOtherText => 'Enter the record again.';

  @override
  String feedRefusedBalance(String amount) {
    return 'Balance $amount';
  }

  @override
  String get feedDiscard => 'Discard';

  @override
  String get feedDiscardTitle => 'Discard the record?';

  @override
  String get feedDiscardWarning => 'It is only on this device';

  @override
  String get feedDiscardWarningText =>
      'After this it cannot be brought back. If you need it, enter it again first.';

  @override
  String get feedDiscardKeep => 'Keep it';

  @override
  String feedDiscardOf(String record) {
    return 'Discard the record $record';
  }

  @override
  String get feedEnterBalance => 'Enter balance';

  @override
  String feedEnterBalanceOf(String name) {
    return 'Enter the balance of $name';
  }

  @override
  String get entryTitle => 'Add';

  @override
  String get entryTransaction => 'Transaction';

  @override
  String get entryExpense => 'Expense';

  @override
  String get entryIncome => 'Income';

  @override
  String get entryAmount => 'Amount';

  @override
  String get entryAccount => 'Account';

  @override
  String get entryWhen => 'When';

  @override
  String entryToday(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Today, $timeString';
  }

  @override
  String get entryFuture =>
      'This time has not come yet. For the future there is the plan.';

  @override
  String get entryFutureMissing => 'Choose the present time or an earlier one.';

  @override
  String get entryEarlierMissing => 'Choose an earlier day.';

  @override
  String get entryKind => 'What it is';

  @override
  String get entryEveryday => 'Everyday';

  @override
  String get entryReview => 'Review later';

  @override
  String get entryClosed => 'Period closed';

  @override
  String get entryClosedText =>
      'Only its fact will change, the plan does not change.';

  @override
  String get entryClosedReserve =>
      'The plan of the closed period does not change. The contingency reserve is corrected now.';

  @override
  String get entrySaveClosed => 'Save to the closed period';

  @override
  String get entryOffline => 'Saved on this device, sent later';

  @override
  String get entryBalanceInstead => 'Enter a balance instead';

  @override
  String get balanceTitle => 'Enter a balance';

  @override
  String get balanceNow => 'In the account now';

  @override
  String balanceCounted(String amount) {
    return 'The app counts $amount';
  }

  @override
  String get balanceKind => 'Which balance';

  @override
  String get balanceKindAvailable => 'Available';

  @override
  String get balanceKindPosted => 'Posted';

  @override
  String balanceSmallOut(String amount) {
    return '$amount goes to everyday spending';
  }

  @override
  String balanceSmallIn(String amount) {
    return '$amount makes everyday spending smaller';
  }

  @override
  String get balanceSmallText => 'Nothing to review.';

  @override
  String get balanceSaveReview => 'Save and review';

  @override
  String get balanceSaveLater => 'Save, review later';

  @override
  String balanceLargeOut(String amount) {
    return '$amount is not accounted for';
  }

  @override
  String balanceLargeOutText(String threshold) {
    return 'It is at or above your threshold of $threshold. After saving it waits in the review queue.';
  }

  @override
  String balanceLargeIn(String amount) {
    return '$amount came from somewhere';
  }

  @override
  String balanceLargeInText(String threshold) {
    return 'It is at or above your threshold of $threshold. After saving it waits in the review queue as an inflow.';
  }

  @override
  String get breakdownUntilPayout => 'Until payout';

  @override
  String breakdownPerDay(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left',
      one: '1 day left',
    );
    return '$amount per day, $_temp0';
  }

  @override
  String breakdownPerDayInitial(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$amount per day, first payout in $_temp0';
  }

  @override
  String breakdownDelayed(String date) {
    return 'Payout delayed, expected on $date';
  }

  @override
  String get breakdownAccounts => 'Everyday accounts';

  @override
  String get breakdownReserve => 'Contingency reserve';

  @override
  String get breakdownContributions => 'Contributions not set aside';

  @override
  String get breakdownPayments => 'Unpaid payments';

  @override
  String breakdownPayment(String date) {
    return 'Payment on $date';
  }

  @override
  String get breakdownNotCounted => 'Not counted here';

  @override
  String get breakdownNotCountedText =>
      'The next payout and money that others owe you.';

  @override
  String get breakdownNotCountedPayout => 'The next payout.';

  @override
  String get breakdownNotCountedNoIncome => 'Money that others owe you.';

  @override
  String breakdownNextPeriod(String date) {
    return 'Payments from $date on belong to the next period';
  }

  @override
  String get breakdownNextPeriodText => 'They are not subtracted here.';

  @override
  String get reviewEmpty => 'Nothing to review';

  @override
  String get reviewEmptyText =>
      'Large and unclear transactions will appear here.';

  @override
  String get reviewNote =>
      'They are in your balances already. Say what they were.';

  @override
  String get reviewOfflineText =>
      'You can look. You can choose and undo when the connection is back.';

  @override
  String get reviewUnsentText =>
      'If something in it has to be reviewed, it appears here when it is sent.';

  @override
  String get reviewEveryday => 'Mark as everyday';

  @override
  String get reviewKeepLarge => 'Other large';

  @override
  String get reviewKeepIncome => 'Other income';

  @override
  String get reviewBalanceLower => 'The balance is lower than the app counted.';

  @override
  String get reviewBalanceHigher =>
      'The balance is higher than the app counted.';

  @override
  String reviewThreshold(String threshold) {
    return 'At or above your threshold of $threshold.';
  }

  @override
  String reviewBelowThreshold(String threshold) {
    return 'It is below your threshold of $threshold, but it still waits for you.';
  }

  @override
  String get reviewWaits => 'Waits for review';

  @override
  String get reviewWaitsText => 'Say what it was in \"Review\".';

  @override
  String get backToReview => 'Back to review';

  @override
  String get reviewExpenseNow =>
      'It is in your everyday spending now, until you say that it was something else.';

  @override
  String get reviewIncomeNow =>
      'It lowers your everyday spending now, like a refund. \"Other income\" stops that.';

  @override
  String get reviewSavingsAccount =>
      'It is a savings account: your everyday spending does not change.';

  @override
  String get reviewForgotExpense =>
      'Forgot an expense since the balance before this one? Add it to this account with the time you paid, not \"now\": the difference gets smaller.';

  @override
  String get reviewForgotIncome =>
      'Forgot an income since the balance before this one? Add it to this account with the time it came, not \"now\": the difference gets smaller.';

  @override
  String get reviewAgain => 'It waits for review again.';

  @override
  String reviewDoneEveryday(String amount) {
    return '$amount: marked as everyday';
  }

  @override
  String reviewDoneLarge(String amount) {
    return '$amount: other large';
  }

  @override
  String reviewDoneIncome(String amount) {
    return '$amount: other income';
  }

  @override
  String reviewDoneBefore(String amount) {
    return '$amount: already reviewed';
  }

  @override
  String get duplicateTitle => 'Looks like the same transaction';

  @override
  String get duplicateHold => 'Looks like a hold and its posting';

  @override
  String get duplicateWhyHold =>
      'First the bank held the money, then it posted it.';

  @override
  String get duplicateWhyUnknown =>
      'The first one is a difference in the balance that you have already sorted. The second one can be what was missing.';

  @override
  String get duplicateWhyPhones => 'Two of your phones have caught it.';

  @override
  String get duplicateWhyStatements =>
      'The bank has written it differently in another statement.';

  @override
  String get duplicateWhySources =>
      'The account, the amount and the day are the same or close.';

  @override
  String get duplicateCounted => 'counted';

  @override
  String get duplicateNotCounted => 'not counted yet';

  @override
  String get duplicateMerge => 'Merge';

  @override
  String get duplicateDifferent => 'These are different';

  @override
  String get duplicateMergeSame =>
      '“Merge”: it is one transaction and counts once, as now.';

  @override
  String duplicateMergeKeeps(String amount) {
    return '“Merge”: it is one transaction and counts once. The amounts differ: $amount stays.';
  }

  @override
  String duplicateMergeAmount(String amount) {
    return '“Merge”: it is one transaction and counts once. The amounts differ: it becomes $amount.';
  }

  @override
  String duplicatePurposeStays(String purpose) {
    return 'What it was for stays: $purpose.';
  }

  @override
  String get duplicateDifferentText =>
      '“These are different”: the second one counts too. This cannot be undone.';

  @override
  String duplicateMerged(String amount) {
    return '$amount: one transaction';
  }

  @override
  String get duplicateMergedText =>
      'It counts once. If this is a mistake, take it apart here now, or later on the page of the transaction. Then both count, each for what it was before, or the second one waits in the review. You will not be asked again.';

  @override
  String get duplicateSeparate => 'Take apart';

  @override
  String duplicateKept(String amount) {
    return '$amount: two transactions';
  }

  @override
  String duplicateKeptText(String name, String date) {
    return 'Both count. The second one: $name ($date).';
  }

  @override
  String get duplicateKeptWaits => 'Both count. Say what the second one was.';

  @override
  String duplicateMoved(String amount) {
    return 'The first one, $amount, has already moved money in your savings or between your accounts, with this amount. Open it and choose “Change what it was”, then merge. Or say that these are different.';
  }

  @override
  String duplicateMovedApart(String amount) {
    return 'It has already moved money in your savings or between your accounts, with the amount $amount. Choose “Change what it was” on its page, then take it apart.';
  }

  @override
  String duplicatesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions look like repeats',
      one: '1 transaction looks like a repeat',
    );
    return '$_temp0';
  }

  @override
  String get duplicatesWaitingText =>
      'Until you decide, only the first of the two is counted and shown.';

  @override
  String get duplicatesOpen => 'Open the review';

  @override
  String reviewLateExpense(String amount) {
    return 'After you sorted the difference of $amount, expenses from before that balance were added. If you entered one of them by hand and it is already a part of the $amount, delete it. Else say where the money came from.';
  }

  @override
  String reviewLateIncome(String amount) {
    return 'After you sorted the difference of $amount, incomes from before that balance were added. If you entered one of them by hand and it is already a part of the $amount, delete it. Else say what the money was spent on.';
  }

  @override
  String get staleHold => 'not posted for a long time';

  @override
  String staleHoldSince(String date) {
    return 'hold since $date';
  }

  @override
  String get staleHoldText =>
      '“Cancelled by the bank”: the money is yours again, this cannot be undone. “Keep”: nothing changes and you will not be asked again.';

  @override
  String get staleHoldCancel => 'Cancelled by the bank';

  @override
  String get staleHoldKeep => 'Keep';

  @override
  String staleHoldCancelled(String amount) {
    return '$amount: cancelled by the bank';
  }

  @override
  String staleHoldKept(String amount) {
    return '$amount: the hold stays';
  }

  @override
  String get staleHoldUsed =>
      'Something else is counted from it: a payout or savings. Open it and change that first, or keep the hold.';

  @override
  String get staleHoldClosed =>
      'It has paid for something in a closed period. You can only keep it.';

  @override
  String get duplicateMergeLater =>
      'You can take it apart later on the page of the transaction.';

  @override
  String get duplicateMergeAnswers =>
      '“Merge” also answers what it was: the first one becomes everyday, as you have entered it.';

  @override
  String get duplicateOpenFirst => 'Open the first one';

  @override
  String get duplicateOpenSecond => 'Open the second one';

  @override
  String duplicateSecondWaits(String name, String date) {
    return 'The second one waits for your answer in the review: $name ($date).';
  }

  @override
  String get joinedTitle => 'What it is made of';

  @override
  String get joinedText =>
      'It counts once. If you take it apart, both count, each for what it was before. If that is not possible any more, the second one waits in the review. They cannot be merged again.';

  @override
  String get joinedClosed =>
      'A closed period is counted with it, so it cannot be taken apart.';

  @override
  String joinedSources(String first, String last) {
    return '$first and $last';
  }

  @override
  String reviewLateExpenseOne(String sorted, String amount, String date) {
    return 'After you sorted the difference of $sorted, an expense of $amount on $date was added.';
  }

  @override
  String reviewLateIncomeOne(String sorted, String amount, String date) {
    return 'After you sorted the difference of $sorted, an income of $amount on $date was added.';
  }

  @override
  String reviewLateExpenseDelete(String amount) {
    return 'If it is already a part of the $amount, delete it. Else say where the money came from.';
  }

  @override
  String reviewLateIncomeDelete(String amount) {
    return 'If it is already a part of the $amount, delete it. Else say what the money was spent on.';
  }

  @override
  String get reviewLateExpenseBank =>
      'Together they are more than was missing. Say where the rest of the money came from.';

  @override
  String get reviewLateIncomeBank =>
      'Together they are more than was found. Say what the rest of the money was spent on.';

  @override
  String get reviewLateExpenseOpen => 'Open the expense';

  @override
  String get reviewLateIncomeOpen => 'Open the income';

  @override
  String get reviewLateHistoryOpen => 'Open the history of the account';

  @override
  String get staleHoldTitle => 'What became of this hold?';

  @override
  String get staleHoldPaid =>
      'If the bank has cancelled it, the payment that it paid becomes unpaid again.';

  @override
  String staleHoldDebt(String kind, String name) {
    return 'If the bank has cancelled it, the record “$kind” ($name) is deleted too.';
  }

  @override
  String get staleHoldDebtOff =>
      'If the bank has cancelled it, its debt in the module “Debts” is deleted too.';

  @override
  String get staleHoldTransfer =>
      'It is one side of a transfer. If the bank has cancelled it, only this side goes, the other one stays in your transactions.';

  @override
  String get paymentAdd => 'Add a payment';

  @override
  String get paymentNew => 'New payment';

  @override
  String get paymentKind => 'Mandatory payment';

  @override
  String get paymentAddIt => 'Add the payment';

  @override
  String get paymentNoAccount =>
      'Add an account first: payments are taken from it.';

  @override
  String get paymentHowOften => 'How often';

  @override
  String get paymentEveryPeriod => 'Every period';

  @override
  String get paymentEveryPeriods => 'Once every few periods';

  @override
  String get paymentOnceAYear => 'Once a year';

  @override
  String get paymentOnDates => 'On certain dates';

  @override
  String get paymentPeriodIs => 'A period goes from payout to payout.';

  @override
  String get paymentEvery => 'Every';

  @override
  String paymentPeriods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count periods',
      one: '1 period',
    );
    return '$_temp0';
  }

  @override
  String get paymentMonth => 'Month';

  @override
  String get paymentMonthMissing => 'Choose the month of the payment.';

  @override
  String get paymentDay => 'Day';

  @override
  String get paymentDayMissing => 'Choose the day of the payment.';

  @override
  String get paymentStart => 'Starting on';

  @override
  String paymentFirst(String date) {
    return 'The first payment is on $date.';
  }

  @override
  String paymentMissed(String date) {
    return '$date has already passed';
  }

  @override
  String get paymentMissedText =>
      'That payment is not subtracted from “can spend”.';

  @override
  String get paymentMissedCount => 'Count it too';

  @override
  String get paymentUntil => 'Until';

  @override
  String get paymentNoEnd => 'No end date';

  @override
  String get paymentNoEndSet => 'Remove the end date';

  @override
  String paymentEndEarly(String date) {
    return 'Choose $date or a later day.';
  }

  @override
  String get paymentDateAdd => 'Add a date';

  @override
  String paymentDateDelete(String date) {
    return 'Delete $date';
  }

  @override
  String get paymentDatesMissing => 'Add a date.';

  @override
  String paymentDateEarly(String date) {
    return '$date is before the change. Choose an earlier day in “From”.';
  }

  @override
  String get paymentFromHint => 'Payments before this day stay as they are.';

  @override
  String paymentEveryPeriodOn(String day) {
    return 'every period, on $day';
  }

  @override
  String paymentEveryPeriodsOn(int count, String day) {
    return 'once every $count periods, on $day';
  }

  @override
  String paymentOnceAYearOn(String date) {
    return 'once a year, on $date';
  }

  @override
  String paymentDatesOn(String dates) {
    return 'on $dates';
  }

  @override
  String paymentUntilOn(String date) {
    return 'until $date';
  }

  @override
  String get paymentsNow => 'Payments of this period';

  @override
  String get paymentsMonth => 'Payments of the month ahead';

  @override
  String get paymentUnpaid => 'Not paid yet';

  @override
  String get paymentUnpaidAhead => 'Next period, not paid yet';

  @override
  String get paymentPaid => 'Paid';

  @override
  String get paymentPaidAhead => 'Paid in advance';

  @override
  String get paymentSkipped => 'Skipped in this period';

  @override
  String get paymentOutside => 'Paid with other money';

  @override
  String paymentLine(String date, String state) {
    return '$date · $state';
  }

  @override
  String paymentOn(String date) {
    return 'Mandatory payment, $date';
  }

  @override
  String get paymentWhich => 'Which transaction paid it?';

  @override
  String paymentExpenseOn(String account) {
    return 'Expense on $account';
  }

  @override
  String get paymentLooksRight => 'looks right';

  @override
  String get paymentChoose => 'Choose a transaction';

  @override
  String get paymentChooseOther => 'Choose another transaction';

  @override
  String get paymentPaidWith => 'Paid with this transaction';

  @override
  String get paymentPaidWithout => 'Paid, without a transaction';

  @override
  String get paymentMarkPaid => 'Mark as paid';

  @override
  String get paymentMarkPaidAhead => 'Mark as paid in advance';

  @override
  String get paymentMarkUnpaid => 'Mark as not paid';

  @override
  String get paymentSkip => 'Skip it in this period';

  @override
  String get paymentBringBack => 'Bring it back';

  @override
  String get paymentNotCounted => 'Not counted in this period';

  @override
  String paymentNext(String date) {
    return 'The next one is on $date, the plan does not change.';
  }

  @override
  String get paymentPlanSame => 'The plan does not change.';

  @override
  String get paymentNextPeriod => 'It belongs to the next period';

  @override
  String get paymentNextPeriodText =>
      'The payout is delayed. If you mark it now, it is already paid when the period opens.';

  @override
  String get paymentSettled => 'It is not subtracted from “can spend”';

  @override
  String get paymentLinked => 'A transaction is linked to it.';

  @override
  String get paymentGone =>
      'This payment is not in the current period any more';

  @override
  String get paymentChanged => 'This payment has changed';

  @override
  String get paymentChangedText => 'Go back and open it again.';

  @override
  String paymentIsThis(String name) {
    return 'Is this the $name payment?';
  }

  @override
  String paymentPlanHas(String amount, String date) {
    return 'The plan has $amount on $date.';
  }

  @override
  String get paymentYes => 'Yes, paid';

  @override
  String get paymentOpen => 'Open the payment';

  @override
  String paymentConfirmed(String name) {
    return 'The $name payment is marked as paid';
  }

  @override
  String get undo => 'Undo';

  @override
  String get alreadyReviewed => 'This transaction is already sorted';

  @override
  String get alreadyReviewedText =>
      'It has another purpose. If the payment is paid, mark it without a transaction.';

  @override
  String planWas(String amount) {
    return 'was $amount';
  }

  @override
  String get planFromHint => 'Closed periods keep the old plan.';

  @override
  String get everydayNotSet => 'not set';

  @override
  String get everydayWhat => 'food, transport and other small things';

  @override
  String get everydayEach => 'For each period';

  @override
  String get everydayEachText =>
      'for each period: food, transport and other small things';

  @override
  String get everydayMissing => 'Enter an amount, 0 is fine.';

  @override
  String everydaySpentSince(String date) {
    return 'Spent since $date';
  }

  @override
  String everydayOver(String amount) {
    return 'It is $amount more than planned.';
  }

  @override
  String get everydayBack => 'More came back than was spent.';

  @override
  String everydayUsually(String amount) {
    return 'Usually you spend $amount';
  }

  @override
  String everydayAverage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The average of $count closed periods.',
      one: 'The average of 1 closed period.',
    );
    return '$_temp0';
  }

  @override
  String get everydayUse => 'Use it as the new amount';

  @override
  String get everydayNoData => 'Not enough data';

  @override
  String get everydayNoDataText => 'At least 1 closed period needed.';

  @override
  String get incomeExpected => 'Expected income';

  @override
  String get incomeRate => 'Rate × hours';

  @override
  String get incomeUsual => 'Usual income';

  @override
  String get incomeCautious => 'Cautious income';

  @override
  String get incomeCautiousHint => 'What comes even in a bad month.';

  @override
  String get incomeUsualTitle => 'Usual';

  @override
  String get incomeCautiousTitle => 'Cautious';

  @override
  String get incomeRateOne => 'Rate';

  @override
  String get incomeHours => 'Hours';

  @override
  String get incomeEach => 'Each payout';

  @override
  String get incomeMissing => 'Enter the usual and the cautious income.';

  @override
  String get incomeRateMissing => 'Enter the rates and the hours.';

  @override
  String get incomeCautiousAbove =>
      'Cautious income cannot be greater than usual.';

  @override
  String get incomeCautiousAboveMissing => 'Lower the cautious income.';

  @override
  String get incomeTooLarge => 'This amount is too large.';

  @override
  String get incomeTooLargeMissing => 'Enter a smaller income.';

  @override
  String get payoutsSetUp => 'Set up payouts';

  @override
  String get payoutsAreSetUp =>
      'The payouts are set up already. Change them in the plan.';

  @override
  String get payoutsNeedAccount => 'Add an account first';

  @override
  String get payoutsNeedAccountText => 'Payouts come to one of your accounts.';

  @override
  String get payoutDay => 'Payout day';

  @override
  String payoutDayOf(String day) {
    String _temp0 = intl.Intl.selectLogic(day, {
      '1': 'the 1st',
      '2': 'the 2nd',
      '3': 'the 3rd',
      '21': 'the 21st',
      '22': 'the 22nd',
      '23': 'the 23rd',
      '31': 'the 31st',
      'other': 'the ${day}th',
    });
    return '$_temp0';
  }

  @override
  String dayOfMonth(String day) {
    String _temp0 = intl.Intl.selectLogic(day, {
      '1': '1st',
      '2': '2nd',
      '3': '3rd',
      '21': '21st',
      '22': '22nd',
      '23': '23rd',
      '31': '31st',
      'other': '${day}th',
    });
    return '$_temp0';
  }

  @override
  String get payoutDayMissing => 'Choose the payout day.';

  @override
  String get payoutDayShort => 'In a shorter month, its last day.';

  @override
  String get payoutAccount => 'Comes to the account';

  @override
  String payoutDayStays(String date) {
    return '$date stays';
  }

  @override
  String payoutDayStaysThen(String date, String next) {
    return '$date stays, then $next';
  }

  @override
  String get payoutDayStaysText =>
      'The new day works from the payout after the next one.';

  @override
  String get planChange => 'Change of the plan';

  @override
  String get planChangeSave => 'Save the change';

  @override
  String get planFrom => 'From';

  @override
  String get planReason => 'Reason';

  @override
  String get planReasonMissing => 'Write the reason.';

  @override
  String get planReasonRefused => 'A reason has at most 1,000 characters.';

  @override
  String get planUnchanged => 'Nothing has changed yet.';

  @override
  String get planClosed => 'Closed periods are not rewritten';

  @override
  String get planClosedText =>
      'Choose a day of the current period or a later one.';

  @override
  String planIncomeOf(String usual, String cautious) {
    return 'usual $usual, cautious $cautious';
  }

  @override
  String planLater(String date, String content) {
    return 'from $date: $content';
  }

  @override
  String get planStart => 'Start with your income';

  @override
  String get planSchedule => 'payout schedule';

  @override
  String get planReserve => 'contingency reserve';

  @override
  String get planCushion => 'emergency cushion';

  @override
  String get roadTitle => 'The road ahead';

  @override
  String roadText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Free money after each of $count payouts',
      one: 'Free money after the next payout',
    );
    return '$_temp0';
  }

  @override
  String get roadUsual => 'usual';

  @override
  String get roadCautious => 'cautious';

  @override
  String roadUsualOf(String amount) {
    return 'usual $amount';
  }

  @override
  String roadCautiousOf(String amount) {
    return 'cautious $amount';
  }

  @override
  String roadChart(
    String usualFrom,
    String from,
    String usualTo,
    String to,
    String cautiousFrom,
    String cautiousTo,
  ) {
    return 'Chart. With usual income from $usualFrom on $from to $usualTo on $to. With cautious income from $cautiousFrom to $cautiousTo.';
  }

  @override
  String roadShort(String amount, String date) {
    return 'Short by $amount on $date if income is cautious';
  }

  @override
  String roadShortUsual(String amount, String date) {
    return 'Short by $amount on $date even with usual income';
  }

  @override
  String roadRunsOut(String date) {
    return 'The money runs out on $date';
  }

  @override
  String roadIncomeZeroFrom(String date) {
    return 'Income is 0 from $date.';
  }

  @override
  String roadFirstShort(String date) {
    return 'If income is cautious, the first shortfall is on $date.';
  }

  @override
  String get roadOverstated =>
      'Forecast without a contingency reserve, most likely overstated';

  @override
  String get roadUnsent =>
      'The forecast does not have the records that are not sent yet.';

  @override
  String get payouts => 'Payouts';

  @override
  String get payoutsFree => 'Free after the payout';

  @override
  String payoutsShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String get payoutsShowFewer => 'Show fewer';

  @override
  String payoutFreeOf(String day) {
    return '$day, free after the payout';
  }

  @override
  String get payoutDelayed => 'delayed';

  @override
  String payoutShort(String amount) {
    return 'Short by $amount';
  }

  @override
  String get payoutIncomeZero => 'Income 0';

  @override
  String payoutCorridor(String from, String to) {
    return '$from to $to';
  }

  @override
  String get payoutPayments => 'Mandatory payments';

  @override
  String get payoutEveryday => 'Everyday spending';

  @override
  String get payoutEvents => 'Yearly events';

  @override
  String get payoutLine => 'For people and the unexpected';

  @override
  String get payoutContributions =>
      'Contributions to savings pots and the cushion';

  @override
  String payoutOn(String date) {
    return 'Payout on $date';
  }

  @override
  String payoutUntil(String date) {
    return 'Until $date';
  }

  @override
  String payoutShortCautious(String amount) {
    return 'Short by $amount if income is cautious';
  }

  @override
  String payoutShortUsual(String amount) {
    return 'Short by $amount even with usual income';
  }

  @override
  String get payoutDelayedTitle => 'Delayed';

  @override
  String payoutDelayedText(String date) {
    return 'Expected on $date, not confirmed yet.';
  }

  @override
  String get payoutFreeBefore => 'Free before';

  @override
  String get payoutFreeAfter => 'Free after';

  @override
  String get payoutCanSpend => 'You can spend before it';

  @override
  String get payoutEverydayLeft => 'Everyday spending before it';

  @override
  String get payoutGoesOut => 'Goes out';

  @override
  String get payoutNothingOut =>
      'No payments or everyday spending are planned yet.';

  @override
  String get payoutGone => 'This payout is not in the forecast any more';

  @override
  String get accountInUse => 'This account is used in the plan';

  @override
  String accountInUseText(String items) {
    return 'First choose another account in \"Plan\" for: $items.';
  }

  @override
  String get planStartText =>
      'A payout day, the usual and the cautious amount.';

  @override
  String get today => 'Today';

  @override
  String get historyEmpty => 'No transactions yet';

  @override
  String get historyEmptyText => 'Add the first one by hand.';

  @override
  String get historyAdd => 'Add a transaction';

  @override
  String get historyUnsent => 'Not everything is sent yet';

  @override
  String get historyUnsentText =>
      'What you entered without a connection appears here when it is sent.';

  @override
  String get historyAccountGone => 'This account is not here any more';

  @override
  String get historyAccountGoneText => 'It was deleted.';

  @override
  String get transactionUnknown => 'Not accounted for';

  @override
  String get transactionEveryday => 'everyday';

  @override
  String get transactionOther => 'other large';

  @override
  String get transactionOtherIncome => 'other income';

  @override
  String get transactionTransfer => 'transfer between your accounts';

  @override
  String get reviewKeepTransfer => 'Keep as a transfer';

  @override
  String get reviewTransfer =>
      'It is a transfer between your own accounts: it is neither spending nor income.';

  @override
  String reviewDoneTransfer(String amount) {
    return '$amount: a transfer between your accounts';
  }

  @override
  String get transactionPurposeChanged => 'Purpose changed';

  @override
  String get transactionToReview => 'to review';

  @override
  String get transactionHold => 'hold';

  @override
  String get transactionSource => 'Source';

  @override
  String get transactionHistory => 'History';

  @override
  String get transactionRecorded => 'Recorded';

  @override
  String get transactionAmountChanged => 'Amount corrected';

  @override
  String get transactionAccountChanged => 'Account changed';

  @override
  String get transactionMomentChanged => 'Time changed';

  @override
  String get transactionNoAccount => 'an account that is gone';

  @override
  String transactionBecameSpoken(String was, String became) {
    return 'was $was, now $became';
  }

  @override
  String get transactionLocked => 'It cannot be edited or deleted';

  @override
  String get entryAccountGone => 'This account was deleted or archived.';

  @override
  String get entryAccountMissing => 'Choose another account.';

  @override
  String get historyNotLoaded => 'The transactions are not loaded yet';

  @override
  String get historyNotLoadedText =>
      'They appear as soon as there is a connection.';

  @override
  String get transactionLockedPayout =>
      'It is a payout: the plan is counted from it.';

  @override
  String get transactionLockedPayoutClosed =>
      'It is the payout of a closed period: it cannot be corrected any more.';

  @override
  String get correctLockedHold =>
      'The bank has not posted it yet, so its amount and day can still change. If the bank has cancelled it, delete it.';

  @override
  String get correctLockedHoldSide =>
      'The bank has not posted it or its other side yet, so its amount and day can still change. If the bank has cancelled it, delete it.';

  @override
  String get correctLockedUnknown =>
      'It is the difference between a balance and what the app has counted: its amount and day are those of the balance.';

  @override
  String get payoutLockedTitle => 'It cannot be deleted: it is a payout';

  @override
  String get payoutLockedText =>
      'The amount can be corrected, the transaction can be replaced.';

  @override
  String get transactionCovered => 'Covered';

  @override
  String transactionSavedIn(String name) {
    return 'Set aside in “$name”';
  }

  @override
  String correctBothSides(String account) {
    return 'The amount and the day change on both sides of the transfer, the account only on this one: $account.';
  }

  @override
  String correctDayBothSides(String account) {
    return 'The day changes on both sides of the transfer, the account only on this one: $account.';
  }

  @override
  String get correctAccountFixed =>
      'The account stays: the savings of this transaction are on it.';

  @override
  String get correctSplitFixed =>
      'The amount is shared out between several savings pots. To correct it, cancel the assignment first, then share it out again.';

  @override
  String get correctCancelled =>
      'The assignment is cancelled. Correct the amount, then share it out again.';

  @override
  String get correctUnknownFixed =>
      'The day and the account stay: they are those of the balance.';

  @override
  String get correctPayoutNote =>
      'The payout gets the same amount, and the plan is counted from it. The day and the account stay.';

  @override
  String get correctPayoutClosed =>
      'The period of this payout is closed. The amount stays as it is.';

  @override
  String get correctPayoutClosedNote => 'The period of this payout is closed.';

  @override
  String get correctAllRecords =>
      'It is made of several records, all of them change. To correct only one, take them apart first.';

  @override
  String get correctCheck =>
      'Check what will change and press the button again.';

  @override
  String effectSpent(String name) {
    return '$name: spent';
  }

  @override
  String get effectPayout => 'Payout';

  @override
  String get effectLineLeft => 'People, unexpected: left';

  @override
  String effectUnpaid(String name) {
    return '$name: the payment will be unpaid again.';
  }

  @override
  String effectStaysPaid(String name) {
    return '$name: the payment stays paid, its period is closed.';
  }

  @override
  String effectEveryday(String amount) {
    return '$amount will count as everyday spending.';
  }

  @override
  String get deleteHold => 'It will count as cancelled by the bank.';

  @override
  String get deleteHoldSide =>
      'Only this side is deleted, as cancelled by the bank. The other one stays and waits in \"Review\".';

  @override
  String get deletePostedSide =>
      'Only this side is deleted. The other one, which the bank has not posted yet, stays. If the amount is large, it waits in \"Review\".';

  @override
  String get cancelFirst => 'First cancel the assignment.';

  @override
  String get giveBackFirst => 'First put the money back into the savings.';

  @override
  String get deleteSavedTitle => 'This transfer has changed your savings';

  @override
  String get deleteThenOneSide =>
      'Then only this side is deleted, the other one stays.';

  @override
  String get deleteUnknown =>
      'It counts as everyday then, and you are not asked about it again.';

  @override
  String deleteJoined(int count) {
    return 'It is merged from $count records';
  }

  @override
  String get deleteJoinedText =>
      'If the merge was a mistake, take it apart: every transaction stays, and the same ones are not merged again. “Delete” deletes all the records.';

  @override
  String get deleteIf => 'If you delete it';

  @override
  String get deleteAllText => 'The records cannot be brought back.';

  @override
  String duplicateSeparateOf(String record) {
    return 'Take apart: $record';
  }

  @override
  String get assignCancelled => 'The assignment is cancelled';

  @override
  String get assignCancelTitle => 'Cancel the assignment?';

  @override
  String get assignCancelStays =>
      'The transaction stays. It counts as everyday, or waits in “Review” if it is large or was decided there.';

  @override
  String get assignCancelTransfer =>
      'The transfer between your accounts stays. If you decided about it in “Review”, it waits there again.';

  @override
  String get assignCancelChanged => 'It is something else now';

  @override
  String get assignCancelChangedText =>
      'What it was for has been changed. Look at the page of the transaction.';

  @override
  String cancelledSaved(String amount, String name) {
    return '$amount is taken out of “$name”.';
  }

  @override
  String cancelledPayment(String name) {
    return '“$name” is unpaid again.';
  }

  @override
  String cancelledEvent(String name) {
    return 'It does not count as spent for “$name” any more.';
  }

  @override
  String get cancelledPeople =>
      'It does not use the line for people and the reserve any more.';

  @override
  String historyTied(String amount) {
    return '$amount is tied to this account.';
  }

  @override
  String get historyArchived => 'Not part of any calculation';

  @override
  String get historyArchivedText =>
      'The account is in the archive. The history stays.';

  @override
  String get transactionWrongExpense =>
      'An expense instead of an income? Delete the record and enter it again.';

  @override
  String get transactionWrongIncome =>
      'An income instead of an expense? Delete the record and enter it again.';

  @override
  String get transactionGone => 'This transaction is not here any more';

  @override
  String get transactionGoneText => 'It was deleted on another device.';

  @override
  String get transactionEdit => 'Edit';

  @override
  String transactionWas(String amount) {
    return 'was $amount';
  }

  @override
  String get transactionUnconfirmed =>
      'The change may have been saved already. Try again to find out.';

  @override
  String get transactionNotSaved => 'Not saved';

  @override
  String get transactionNotSavedText =>
      'The transaction or the account was deleted on another device.';

  @override
  String get transferLocked => 'It cannot be edited';

  @override
  String get transferName => 'Transfer';

  @override
  String transferTo(String account) {
    return 'Transfer to $account';
  }

  @override
  String transferFrom(String account) {
    return 'Transfer from $account';
  }

  @override
  String transferRoute(String from, String to) {
    return 'from $from to $to';
  }

  @override
  String get transferOtherSide => 'Other side';

  @override
  String transferJoined(String amount) {
    return 'Joined into a transfer: $amount';
  }

  @override
  String transferJoinedText(String from, String to) {
    return 'From $from to $to. The app has found the other side by itself.';
  }

  @override
  String get transferOpen => 'Open';

  @override
  String get transferHide => 'Hide';

  @override
  String get transferChanged => 'The transfer was changed on another device';

  @override
  String get transferChangedText =>
      'Check what will be deleted, then press the button again.';

  @override
  String get reviewSeparate => 'They are different transactions';

  @override
  String transactionIncludedBoth(
    String first,
    String firstMoment,
    String second,
    String secondMoment,
  ) {
    return 'The balance of $first is from $firstMoment, that of $second from $secondMoment. Transactions before that time are in them already and do not change them.';
  }

  @override
  String savingsUsedSpent(String items) {
    return '$items: the money has been spent already. First cancel that spending: it is in the history of the savings pot.';
  }

  @override
  String savingsUsedGone(String items) {
    return '$items: not in the plan any more, so its money cannot be changed. This transaction stays as it is.';
  }

  @override
  String savingsUsedOpen(String name) {
    return 'Open “$name”';
  }

  @override
  String get savingsUsedFirst => 'First cancel the spending of this money.';

  @override
  String get transferDeleteTitle => 'Delete the transfer?';

  @override
  String get transferDeleteBoth =>
      'Both records will be deleted, they cannot be brought back.';

  @override
  String get transferDeleteApart =>
      'If they were two different transactions, add each of them again with the same amount and date: they will stay separate.';

  @override
  String get transferDeleteSaved =>
      'What has been saved in the goal or the cushion it was for will change too.';

  @override
  String get savingsUsed => 'These savings cannot be changed any more';

  @override
  String get transactionDeleteTitle => 'Delete the transaction?';

  @override
  String get transactionDeleted => 'The transaction is deleted';

  @override
  String get transactionDeleteText => 'It cannot be brought back.';

  @override
  String get transactionEffect => 'What will change';

  @override
  String transactionStays(String account, String amount) {
    return '$account stays $amount';
  }

  @override
  String transactionIncluded(String account, String moment) {
    return 'The balance of $account is from $moment. Transactions before that time are in it already and do not change it.';
  }

  @override
  String get planNote => 'Changes here do not rewrite closed periods.';

  @override
  String get planSaved => 'The plan is saved';

  @override
  String get planUnconfirmed =>
      'It may have been added already. Try again to find out: it will not be added twice.';

  @override
  String get planGone => 'It is not in the plan any more';

  @override
  String get planGoneText => 'It or its account was deleted on another device.';

  @override
  String get planDelete => 'Delete from the plan';

  @override
  String get planDeleteTitle => 'Delete from the plan?';

  @override
  String get planDeleteHint => 'Closed periods keep it.';

  @override
  String get planDeleted => 'It is deleted from the plan';

  @override
  String planDeletedFrom(String date) {
    return 'Deleted from $date';
  }

  @override
  String get planDeletedFromText => 'Until then it can still be changed.';

  @override
  String planDeletedMissing(String date) {
    return 'Choose a day before $date in “From”.';
  }

  @override
  String planDeletedLater(String date) {
    return 'from $date: deleted from the plan';
  }

  @override
  String get planHistory => 'Plan history';

  @override
  String planLastChange(String date) {
    return 'Last change on $date';
  }

  @override
  String planChangedFrom(String day, String date) {
    return '$day, from $date';
  }

  @override
  String planHistoryAdded(String name) {
    return '$name added';
  }

  @override
  String planHistoryDeleted(String name) {
    return '$name deleted';
  }

  @override
  String planHistoryUndone(String name) {
    return '$name, undone';
  }

  @override
  String planReasonSaid(String reason) {
    return '“$reason”';
  }

  @override
  String get planUndoNote => 'Undo is available until the next period begins.';

  @override
  String planUndoOf(String name) {
    return 'Undo: $name';
  }

  @override
  String get planUndoTitle => 'Undo the change?';

  @override
  String get planUndoText => 'The change and its undo stay in the history.';

  @override
  String planUndoAdded(String date) {
    return 'Added from $date on. Undo takes it out of the plan.';
  }

  @override
  String planUndoLater(String date) {
    return 'After the undo it is in the plan from $date on.';
  }

  @override
  String planUndoReserve(String isPayouts, String account) {
    String _temp0 = intl.Intl.selectLogic(isPayouts, {
      'true': 'the payout account',
      'other': 'the account',
    });
    return 'The reserve stays: it will be on $_temp0 $account.';
  }

  @override
  String get planUndoIncome =>
      'Without it the payouts and the forecast are not counted';

  @override
  String get planUndoIncomeText => 'You can set it again in the Plan section.';

  @override
  String get planUndoDeleted => 'It will be in the plan again.';

  @override
  String get planUndoRunning => 'Undoing';

  @override
  String get planUndone => 'The change is undone';

  @override
  String get planUndoGone => 'This change cannot be undone any more';

  @override
  String get planUndoGoneText =>
      'The plan has changed on another device, or a new period has begun.';

  @override
  String planEffectMore(String amount) {
    return '$amount more with each payout';
  }

  @override
  String planEffectLess(String amount) {
    return '$amount less with each payout';
  }

  @override
  String planEffectShort(String date, String now, String was) {
    return 'If income is cautious, on $date you are short by $now instead of $was.';
  }

  @override
  String planEffectMoves(String from, String to) {
    return 'If income is cautious, the first shortfall moves from $from to $to.';
  }

  @override
  String get planEffectNone =>
      'There is no shortfall any more, even if income is cautious.';

  @override
  String planEffectNew(String amount, String date) {
    return 'If income is cautious, you will be short by $amount on $date.';
  }

  @override
  String get lineWhat => 'medicine, repairs, help to others';

  @override
  String get lineEachText => 'for each period, the rest goes to the reserve';

  @override
  String get lineOverstatedText =>
      'Set an amount for people and the unexpected.';

  @override
  String get lineSetAmount => 'Set the amount';

  @override
  String get lineAccount => 'Keep the reserve on';

  @override
  String get lineAccountText =>
      'What is left of the line at the end of a period stays there as a reserve.';

  @override
  String get lineNoAccount =>
      'Add an everyday account first: the reserve is kept on it.';

  @override
  String get lineNoDataText =>
      'At least 1 closed period with labelled expenses needed.';

  @override
  String get eventsNone =>
      'A holiday, insurance, gifts: what comes once a year.';

  @override
  String get eventAdd => 'Add an event';

  @override
  String get eventNew => 'New event';

  @override
  String get eventKind => 'Yearly event';

  @override
  String get eventAddIt => 'Add the event';

  @override
  String get eventAmount => 'Expected amount';

  @override
  String get eventOnDate => 'A date';

  @override
  String get eventInMonth => 'A month';

  @override
  String get eventDate => 'Date';

  @override
  String get eventDateMissing => 'Choose the date of the event.';

  @override
  String get eventMonthMissing => 'Choose the month of the event.';

  @override
  String get eventMonthHint =>
      'It is counted in the period that has the 1st of that month.';

  @override
  String get eventThisPeriod =>
      'It is subtracted in this period, before the next payout.';

  @override
  String eventFromPayout(String date) {
    return 'It is subtracted from the payout on $date.';
  }

  @override
  String get eventRepeat => 'Repeat';

  @override
  String get eventEveryYear => 'Every year';

  @override
  String get eventOnce => 'Only once';

  @override
  String eventEachYear(String date) {
    return '$date, every year';
  }

  @override
  String eventCountsFrom(String date) {
    return 'It counts from the event on $date.';
  }

  @override
  String get feedAfterPlan =>
      'In everyday accounts, less the plan and the reserve';

  @override
  String breakdownOn(String account) {
    return 'On $account';
  }

  @override
  String breakdownSpentOf(String day, String spent, String planned) {
    return '$day, spent $spent of $planned';
  }

  @override
  String breakdownSetAside(String done, String planned) {
    return 'set aside $done of $planned';
  }

  @override
  String breakdownLine(String planned, String spent) {
    return '$planned for the period, spent $spent';
  }

  @override
  String get reserveIn => 'In the reserve';

  @override
  String reserveOn(String account) {
    return 'On $account, not part of “can spend”';
  }

  @override
  String get reserveLine => 'Line for each period';

  @override
  String get reserveLeft => 'Left in this period';

  @override
  String get reserveLineLater => 'It counts from the next payout on.';

  @override
  String get reserveExpenses => 'Expenses of this period';

  @override
  String reserveByLine(String amount) {
    return 'from the line $amount';
  }

  @override
  String reserveByReserve(String amount) {
    return 'from the reserve $amount';
  }

  @override
  String reserveUncovered(String amount) {
    return 'not covered $amount';
  }

  @override
  String get reserveEmpty => 'It fills by itself';

  @override
  String get reserveEmptyText =>
      'When a period closes, the unspent part of “for people and the unexpected” comes here.';

  @override
  String get reserveChange => 'Change the account';

  @override
  String reserveReplenish(String from, String to) {
    return 'Rest of $from – $to';
  }

  @override
  String get reserveReplenishOther => 'Rest of a closed period';

  @override
  String get reserveConsume => 'Not covered by the line';

  @override
  String get reserveCorrection => 'Correction of a closed period';

  @override
  String planUndoFrom(String date) {
    return 'From $date';
  }

  @override
  String get savingsNoAccount =>
      'Savings pots and the cushion need a savings account';

  @override
  String get savingsNoAccountText =>
      'The money for them is kept there, apart from what you spend every day.';

  @override
  String get savingsCreateAccount => 'Create a savings account';

  @override
  String get savingsNoPots => 'No savings pots yet';

  @override
  String get savingsNoPotsText =>
      'Save for something by a date or as early as possible. The cushion is for what cannot be planned.';

  @override
  String get savingsAdd => 'Add a savings pot';

  @override
  String get savingsCushionSetUp => 'Set up the emergency cushion';

  @override
  String get savingsCushion => 'Emergency cushion';

  @override
  String get savingsTotal => 'Set aside';

  @override
  String savingsTotalOn(String amount, String account) {
    return '$amount on $account';
  }

  @override
  String savingsOf(String size) {
    return 'of $size';
  }

  @override
  String get savingsBuilding => 'building';

  @override
  String get savingsNotOnTrack => 'not on track';

  @override
  String get savingsReached => 'reached';

  @override
  String get savingsDeadline => 'deadline passed';

  @override
  String get savingsFull => 'full';

  @override
  String get savingsRecovering => 'recovering';

  @override
  String savingsThisPeriod(String amount) {
    return '$amount this period';
  }

  @override
  String get savingsNotYet => 'not set aside yet';

  @override
  String get savingsDone => 'set aside';

  @override
  String savingsLeft(String amount) {
    return '$amount left to set aside';
  }

  @override
  String savingsNeededBy(String date) {
    return 'Needed by $date';
  }

  @override
  String savingsReachedOn(String dates) {
    return 'Expected: $dates';
  }

  @override
  String savingsFullOn(String dates) {
    return 'Expected full: $dates';
  }

  @override
  String savingsDateBoth(String date) {
    return '$date, also if income is cautious';
  }

  @override
  String savingsDatesApart(String usual, String cautious) {
    return '$usual, if income is cautious $cautious';
  }

  @override
  String get savingsFar => 'not earlier than in 12 payouts';

  @override
  String get savingsOffline => 'Savings can be changed only with a connection.';

  @override
  String potByDate(String date) {
    return 'By $date';
  }

  @override
  String get potAsap => 'As early as possible';

  @override
  String get potAccumulated => 'Accumulated';

  @override
  String potOnTrack(String date) {
    return 'On track for $date';
  }

  @override
  String potNotOnTrack(String date) {
    return 'Not on track for $date';
  }

  @override
  String potShortfall(String left, String date, String amount) {
    return 'If income is cautious, $left of the $date payout is left for this pot, and it needs $amount.';
  }

  @override
  String get potNoPayout => 'No payout comes before this date.';

  @override
  String get potMoveDate => 'Move the date';

  @override
  String get potReduce => 'Reduce the amount';

  @override
  String get potReached => 'The savings pot is full';

  @override
  String get potReachedText =>
      'Contributions have stopped. The money waits for the purchase.';

  @override
  String potDeadline(String amount, String size) {
    return 'Deadline passed, $amount of $size reached';
  }

  @override
  String get potDeadlineText =>
      'Contributions are 0 until you choose what to do next.';

  @override
  String get potNewDate => 'Set a new date';

  @override
  String get potGoOn => 'Continue as early as possible';

  @override
  String get cushionFull => 'The cushion is full';

  @override
  String get cushionFullText =>
      'Contributions continue, it grows without a limit.';

  @override
  String get potPeriod => 'This period';

  @override
  String potPeriodState(String amount, String state) {
    return '$amount, $state';
  }

  @override
  String get potStartsLater => 'from the next payout on';

  @override
  String get potPayoutsLeft => 'Payouts left';

  @override
  String get potReachedOn => 'Expected';

  @override
  String get cushionFullOn => 'Expected full';

  @override
  String get potRecord => 'Record the transfer';

  @override
  String get potRecordHint =>
      'First move the money in your bank, then record it here.';

  @override
  String get potEdit => 'Edit';

  @override
  String get potGone => 'This savings pot is not in the plan any more';

  @override
  String get potHistoryEmpty => 'Nothing has been set aside yet.';

  @override
  String potTransferFrom(String account) {
    return 'Transfer from $account';
  }

  @override
  String get potTransfer => 'Transfer';

  @override
  String get potOpeningAmount => 'Opening amount';

  @override
  String get potChangeSplit => 'Change where it goes';

  @override
  String potChangeSplitOf(String date) {
    return 'Change where it goes, $date';
  }

  @override
  String get potNew => 'New savings pot';

  @override
  String get potEditTitle => 'Edit the savings pot';

  @override
  String get cushionEditTitle => 'Edit the cushion';

  @override
  String get potAmount => 'How much you need';

  @override
  String get potKind => 'Kind';

  @override
  String get potKindDate => 'By a date';

  @override
  String get potDate => 'Needed by';

  @override
  String get potDateMissing => 'Choose the date.';

  @override
  String get potDatePassed =>
      'This date has passed. Choose a date in the future.';

  @override
  String get potEach => 'With each payout';

  @override
  String get potEachMissing => 'Enter what to set aside with each payout.';

  @override
  String get potOpening => 'Set aside already';

  @override
  String get potOpeningHint =>
      'What is on this account for it now. It does not change “can spend”. To correct it, delete and add again: that is possible until there is a change, a transfer or a new period.';

  @override
  String get potOpeningRefused =>
      'There is not that much free money on this account.';

  @override
  String get potAddIt => 'Add the savings pot';

  @override
  String get cushionWhat => 'For what cannot be planned';

  @override
  String get cushionSize => 'Size';

  @override
  String get cushionSave => 'Save the cushion';

  @override
  String cushionHint(String amount) {
    return 'Three periods of your plan are $amount';
  }

  @override
  String get cushionHintText =>
      'Mandatory payments, everyday spending, people and the unexpected.';

  @override
  String get cushionUse => 'Use it as the size';

  @override
  String get cushionEachHint => 'It continues after the cushion is full.';

  @override
  String potEffect(String amount) {
    return '$amount with each payout';
  }

  @override
  String potEffectWas(String amount, String was) {
    return '$amount with each payout instead of $was';
  }

  @override
  String get potEffectNow =>
      'The first contribution is subtracted from “can spend” now.';

  @override
  String get potEffectLater =>
      'The first contribution comes from the next payout.';

  @override
  String potEffectReached(String date) {
    return 'Expected: $date';
  }

  @override
  String cushionEffectFull(String date) {
    return 'Expected full: $date';
  }

  @override
  String get potEffectIf => 'If every payout has enough for it.';

  @override
  String get splitTitle => 'Where does it go?';

  @override
  String splitTo(String account) {
    return 'Transfer to $account';
  }

  @override
  String splitToAlone(String account) {
    return 'To $account';
  }

  @override
  String get splitMoved => 'Moved to savings';

  @override
  String get splitAside => 'Set aside';

  @override
  String splitFrom(String account, String date) {
    return 'From $account, $date';
  }

  @override
  String splitNotYet(String amount) {
    return '$amount not set aside yet';
  }

  @override
  String get splitLeft => 'Left to share out';

  @override
  String splitMissing(String amount) {
    return 'Share out $amount more.';
  }

  @override
  String splitOver(String amount) {
    return 'It is $amount more than there is.';
  }

  @override
  String get splitPlain => 'Just a transfer, not for savings';

  @override
  String get splitSaved => 'The transfer is saved';

  @override
  String get splitSavedAlone => 'Saved';

  @override
  String get splitUnconfirmed =>
      'It may have been saved already. Try again to find out: it will not be saved twice.';

  @override
  String get entryTransfer => 'Transfer';

  @override
  String get entryFrom => 'From account';

  @override
  String get entryTo => 'To account';

  @override
  String get entryTransferSave => 'Save the transfer';

  @override
  String get entrySameAccount => 'Choose two different accounts.';

  @override
  String get entryOneAccount =>
      'Add another account first: a transfer needs two.';

  @override
  String get entryTransferNote =>
      'Vektor does not move money: record what you have moved in your bank.';

  @override
  String get entryTransferOnline => 'A transfer needs a connection.';

  @override
  String feedNotYet(String name) {
    return '$name: not set aside yet';
  }

  @override
  String feedNotOnTrack(String name) {
    return '$name: not on track';
  }

  @override
  String get feedOpenPot => 'Open the savings pot';

  @override
  String feedAboveBalance(String amount) {
    return 'Set aside more than is in the account: $amount';
  }

  @override
  String feedAboveBalanceText(String account) {
    return '$account: enter its balance, or record a transfer to it. If the money was spent from a savings pot, record the purchase in that pot.';
  }

  @override
  String payoutGoalReached(String name) {
    return '$name: reached';
  }

  @override
  String get payoutCushionFull => 'Cushion full';

  @override
  String payoutAccumulated(String amount) {
    return '$amount after this payout';
  }

  @override
  String get transactionToSavings => 'set aside';

  @override
  String get planUndoHasMoney =>
      'The plan has changed on another device, a new period has begun, or there is money in it already.';

  @override
  String get savingsUnnamed => 'Savings pot';

  @override
  String get originAsk => 'Where is the money from?';

  @override
  String get originOwn => 'A transfer from my own account';

  @override
  String get originOwnHint => 'It counts as a contribution of this period.';

  @override
  String get originOutside => 'Money from outside';

  @override
  String get originOutsideHint =>
      'It does not replace the contribution from the payout: that one stays until the goal is reached.';

  @override
  String get originMissing => 'Say where the money is from.';

  @override
  String get originRow => 'Money from';

  @override
  String get originUnsaid => 'not said';

  @override
  String get originRowOwn => 'my own account';

  @override
  String get originRowOutside => 'outside';

  @override
  String get originSay => 'Say it';

  @override
  String get originChange => 'Change the source';

  @override
  String reviewDoneSetAside(String amount, String name) {
    return '$amount: set aside, $name';
  }

  @override
  String get transactionOutside => 'money from outside';

  @override
  String get transactionToSavingsOwn => 'set aside, from my own account';

  @override
  String get transactionToSavingsOutside => 'set aside, money from outside';

  @override
  String get splitOpen => 'Open the transaction';

  @override
  String planPotBy(String date) {
    return 'by $date';
  }

  @override
  String planPotAsap(String amount) {
    return 'as early as possible, $amount with each payout';
  }

  @override
  String get potReachedNew => 'No contributions are needed.';

  @override
  String get potDelete => 'Delete the savings pot';

  @override
  String get cushionDelete => 'Delete the cushion';

  @override
  String get potOpeningFix =>
      'To correct the opening amount, delete this and add it again. That is possible until there is a change, a transfer or a new period.';

  @override
  String get potLeaveWarning => 'It may have been added already';

  @override
  String get transferLeaveWarning => 'The transfer may have been saved already';

  @override
  String get transferLeaveWarningText =>
      'Check the history of the account when there is a connection.';

  @override
  String get potDeleteTitle => 'Delete the savings pot?';

  @override
  String get cushionDeleteTitle => 'Delete the cushion?';

  @override
  String get potDeleteText =>
      'It goes from the plan. This stays in the plan history.';

  @override
  String potDeleteMoney(String amount) {
    return '$amount stays on the account and is not set aside any more.';
  }

  @override
  String get potDeleted => 'The savings pot is deleted';

  @override
  String get cushionDeleted => 'The cushion is deleted';

  @override
  String get potDeleteChanged =>
      'To delete this, first undo its changes in the plan history.';

  @override
  String get rules => 'Transfer rules';

  @override
  String rulesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rules',
      one: '1 rule',
      zero: 'No rules yet',
    );
    return '$_temp0';
  }

  @override
  String get rulesNote =>
      'A new transfer with exactly this amount is set aside without questions.';

  @override
  String get rulesEmptyText =>
      'If you always move the same amount to savings, a rule sets it aside without a review.';

  @override
  String get ruleAdd => 'Add a rule';

  @override
  String ruleSpoken(String amount, String name) {
    return '$amount for $name';
  }

  @override
  String ruleRoute(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String ruleRouteAny(String to) {
    return 'From any account to $to';
  }

  @override
  String get ruleNew => 'New rule';

  @override
  String get ruleTitle => 'Rule';

  @override
  String get ruleAmount => 'Exact amount';

  @override
  String get ruleAmountMissing => 'Enter the amount.';

  @override
  String get ruleFrom => 'From account, if you like';

  @override
  String get ruleAnyAccount => 'Any account';

  @override
  String get ruleFor => 'Set aside for';

  @override
  String get ruleTargetMissing => 'Choose what to set it aside for.';

  @override
  String get ruleNoPots => 'There is nothing to save for on this account yet.';

  @override
  String get ruleOnlyNew =>
      'The rule works only for new transactions. What is recorded already does not change.';

  @override
  String ruleTaken(String name) {
    return 'There is a rule with this amount and these accounts already, for $name.';
  }

  @override
  String get ruleSimilar => 'There is a similar rule';

  @override
  String ruleSimilarText(String route, String name) {
    return '$route, for $name. When both fit, the rule that names the account the money leaves works.';
  }

  @override
  String get ruleSaved => 'The rule is saved';

  @override
  String get ruleLeaveWarning => 'The rule may have been added already';

  @override
  String get ruleIdle => 'This rule does nothing';

  @override
  String get ruleIdleTarget =>
      'What it sets aside for was deleted or is on another account now.';

  @override
  String get ruleIdleAccount => 'Its account was deleted or is in the archive.';

  @override
  String get ruleChange => 'Change';

  @override
  String get ruleDelete => 'Delete the rule';

  @override
  String get ruleDeleteTitle => 'Delete the rule?';

  @override
  String get ruleDeleteText =>
      'What it has set aside stays. New transfers will not be set aside by it.';

  @override
  String get ruleDeleted => 'The rule is deleted';

  @override
  String get ruleGone => 'The rule cannot be saved';

  @override
  String get ruleGoneText =>
      'The rule, its account or what it sets aside for was deleted on another device.';

  @override
  String get byRule => 'Set aside by rule';

  @override
  String get byRuleUndo => 'Cancel assignment';

  @override
  String byRuleUndoOf(String rule) {
    return 'Cancel assignment: $rule';
  }

  @override
  String byRuleUndone(String amount) {
    return '$amount is not set aside any more';
  }

  @override
  String get byRuleNowReview => 'Say in \"Review\" what it was.';

  @override
  String get byRuleNowTransfer =>
      'It is just a transfer between your accounts now, nothing is spent.';

  @override
  String get byRuleNowSpent => 'It counts as an everyday expense now.';

  @override
  String get byRuleNowCame => 'It counts as everyday income now.';

  @override
  String get transferDeleteRule => 'A transfer rule fits this amount';

  @override
  String get transferDeleteRuleText =>
      'When you add them again, leave the expense as \"Everyday\". Otherwise the rule joins them again.';

  @override
  String get transferDeleteRuleOpen => 'Open the rules';

  @override
  String accountInUseRules(String rules) {
    return 'First delete these transfer rules in \"Savings\": $rules.';
  }

  @override
  String accountInUseRule(String amount, String name) {
    return '$amount for $name';
  }

  @override
  String get priorities => 'Order of priorities';

  @override
  String get prioritiesText => 'What is cut last when a payout is short';

  @override
  String get prioritiesNote => 'Drag a line or use the arrows.';

  @override
  String priorityUp(String name) {
    return 'Move $name up';
  }

  @override
  String priorityDown(String name) {
    return 'Move $name down';
  }

  @override
  String priorityPlace(String name, int place, int count) {
    return '$name: place $place of $count';
  }

  @override
  String get priorityByDate => 'by date';

  @override
  String get prioritiesSave => 'Save the order';

  @override
  String get prioritiesSaved => 'The order is saved';

  @override
  String get prioritiesChanged => 'The order was changed on another device';

  @override
  String get prioritiesTheirs => 'Take that order';

  @override
  String get prioritiesMine => 'Keep mine';

  @override
  String get prioritiesChoose => 'First choose which order stays.';

  @override
  String get prioritiesRace =>
      'Another device has just saved an order. It will be here in a moment.';

  @override
  String get ruleAmountTaken =>
      'Another rule has this amount and these accounts already.';

  @override
  String get payoutConfirm => 'Confirm the payout';

  @override
  String get payoutReceived => 'Received';

  @override
  String payoutExpected(String amount) {
    return 'Expected $amount';
  }

  @override
  String get payoutInflow => 'Which transaction it is';

  @override
  String get payoutInflowNone =>
      'No income that fits is recorded yet. You can confirm without it. The balance changes only when the income itself is recorded.';

  @override
  String get payoutInflowNotChosen =>
      'Choose the transaction if it is already in the records. You can confirm without it too.';

  @override
  String get payoutInflowDiffers =>
      'The amount of this transaction is different. The balance follows the transaction.';

  @override
  String get payoutInflowRemove => 'It is not this one';

  @override
  String get payoutArrived => 'Arrived on';

  @override
  String get payoutArrivedHint => 'The new period begins on this day.';

  @override
  String get payoutArrivedFuture => 'This day has not come yet.';

  @override
  String get payoutArrivedMissing => 'Choose today or an earlier day.';

  @override
  String get payoutNone => 'There will be no payout';

  @override
  String get payoutNoneTitle => 'The payout is recorded as 0';

  @override
  String payoutNoneText(String date) {
    return 'This period closes, and the new one begins on $date. If the money comes later, the app asks whether it is this payout.';
  }

  @override
  String get payoutNoneContinue => 'Continue without a payout';

  @override
  String get payoutNoneBack => 'The money has come';

  @override
  String payoutDays(String from, String to) {
    return '$from – $to';
  }

  @override
  String get payoutClose => 'Close the period';

  @override
  String get payoutCloseNote =>
      'What you leave without an answer stays “not marked” and is not carried over.';

  @override
  String get payoutMarkOutside => 'Paid outside the records';

  @override
  String get payoutMarkHappened => 'Happened outside the records';

  @override
  String get payoutMarkSkipped => 'Skipped';

  @override
  String get payoutMarkCarried => 'Carry over to the new period';

  @override
  String get payoutTransferDone => 'The transfer happened: enter it';

  @override
  String payoutTransferHint(String date) {
    return 'The transfer is recorded with a day before $date.';
  }

  @override
  String get payoutCatchUp => 'The next contributions catch up by themselves.';

  @override
  String get payoutNotSet => 'Not set aside';

  @override
  String payoutNotSetBy(String date) {
    return 'Not set aside, by $date';
  }

  @override
  String payoutToReserve(String amount) {
    return '$amount will go to the reserve';
  }

  @override
  String get payoutToReserveText =>
      'The unspent part of “for people and the unexpected”.';

  @override
  String get payoutAllMarked => 'Everything is marked';

  @override
  String get payoutAllMarkedText =>
      'There is nothing to decide about this period.';

  @override
  String get payoutListChanged => 'The list has changed';

  @override
  String get payoutListChangedText =>
      'Something was marked meanwhile, nothing is confirmed yet. Your other answers are kept: check them and continue.';

  @override
  String get payoutShareOut => 'Share out the payout';

  @override
  String payoutPeriodFrom(String date) {
    return 'Period from $date';
  }

  @override
  String get payoutYouReceived => 'You received';

  @override
  String get payoutFits => 'Everything fits';

  @override
  String get payoutFitsText =>
      'The payout covers the whole plan of the period.';

  @override
  String payoutPlanNeeds(String amount) {
    return 'The plan needs $amount.';
  }

  @override
  String get payoutCutText =>
      'Some amounts can be less this time, from the end of your priorities. The plan itself does not change.';

  @override
  String get payoutNoCutText =>
      'There is nothing here to cut. The app does not cut payments: you can change their amounts under “Mandatory payments”.';

  @override
  String payoutStillShort(String amount) {
    return 'Even with these, $amount is missing. The app does not cut payments: you can change their amounts under “Mandatory payments”.';
  }

  @override
  String payoutOffered(String amount) {
    return 'can be $amount';
  }

  @override
  String payoutLeft(String amount) {
    return '$amount not allocated';
  }

  @override
  String get payoutLeftText =>
      'It is part of “can spend”. You can also set it aside, for this period only.';

  @override
  String get payoutPart => 'Set aside only a part';

  @override
  String get payoutWhole => 'Set aside all of it';

  @override
  String get payoutPartAmount => 'How much to set aside';

  @override
  String payoutPartHint(String amount) {
    return 'At most $amount.';
  }

  @override
  String get payoutPartMissing => 'Enter how much to set aside.';

  @override
  String payoutAddConfirm(String amount, String name) {
    return 'Add $amount to “$name” and confirm';
  }

  @override
  String get payoutLeaveConfirm => 'Leave it to spend and confirm';

  @override
  String get payoutCutConfirm => 'Accept the cuts and confirm';

  @override
  String get payoutNoCuts => 'Confirm without cuts';

  @override
  String get payoutEditHint =>
      'Tap an amount to change it for this period only.';

  @override
  String get payoutItemOnly => 'Only for this period, the plan does not change';

  @override
  String get payoutItemUse => 'Use this amount';

  @override
  String get payoutItemMissing => 'Enter an amount, 0 is fine.';

  @override
  String payoutItemPlanned(String amount) {
    return 'As in the plan: $amount';
  }

  @override
  String payoutItemPlannedHint(String amount) {
    return '$amount in the plan';
  }

  @override
  String get payoutNoForecast => 'The new plan is counted after you confirm';

  @override
  String get payoutNoForecastText =>
      'Without your expected income the app cannot compare the payout with the plan in advance.';

  @override
  String get payoutConfirmed => 'The payout is confirmed';

  @override
  String payoutUnconfirmed(String action) {
    return 'It may have been confirmed already. “Try again” sends the same again, “$action”, and it will not be confirmed twice.';
  }

  @override
  String get payoutLeaveWarning => 'The payout may have been confirmed already';

  @override
  String get payoutLeaveWarningText =>
      'Look at the feed when there is a connection.';

  @override
  String get payoutAnswersLost => 'Your answers will not be saved';

  @override
  String get payoutAnswersLostText =>
      'The payout is not confirmed yet. You can start again from the feed.';

  @override
  String get payoutElsewhere =>
      'Another device has confirmed this payout first';

  @override
  String get payoutNoneElsewhere =>
      'Another device has recorded that there was no payout';

  @override
  String payoutElsewhereNone(String date) {
    return 'The payout is 0, the period begins on $date.';
  }

  @override
  String payoutElsewhereAmount(String amount, String date) {
    return 'It is $amount, the period begins on $date.';
  }

  @override
  String get payoutElsewhereText =>
      'What you have chosen here is not saved. You can correct the amount on the page of the payout.';

  @override
  String get payoutOpen => 'Open the payout';

  @override
  String get payoutOffline =>
      'You can fill everything in now. To confirm it, you need a connection.';

  @override
  String get payoutRefused => 'This payout has changed meanwhile';

  @override
  String get payoutRefusedText =>
      'Nothing is confirmed. Go back and check the amount and the day, or open the payout from the feed again.';

  @override
  String get payoutMoved => 'This payout does not wait any more';

  @override
  String get payoutMovedText =>
      'The payout day was changed. The feed shows the next payout.';

  @override
  String get payoutInflowUsed => 'This transaction cannot be the payout';

  @override
  String get payoutInflowUsedText =>
      'It was changed or used for something else meanwhile. Choose another one or go on without it.';

  @override
  String get payoutSurplusChanged => 'There is less left over now';

  @override
  String get payoutSurplusChangedText =>
      'Nothing is confirmed. Set aside a smaller part or leave it to spend.';

  @override
  String get payoutWaits => 'Payout awaiting confirmation';

  @override
  String get payoutIsThis => 'Is this the payout?';

  @override
  String get payoutWaitsToday => 'Today is the payday.';

  @override
  String payoutWaitsSince(String date) {
    return 'Expected on $date.';
  }

  @override
  String payoutWaitsOn(String date) {
    return 'The payout is expected on $date.';
  }

  @override
  String get payoutWaitsText => 'Confirm it when the money is there.';

  @override
  String get payoutThis => 'Payout of this period';

  @override
  String get payoutThisNone => 'This period has no payout yet';

  @override
  String get payoutThisNoneText => 'It appears here when you confirm it.';

  @override
  String get payoutWasNone => 'There was no payout';

  @override
  String get payoutCorrections => 'What was corrected';

  @override
  String get payoutCorrect => 'Correct the amount';

  @override
  String get payoutReplace => 'Replace the transaction';

  @override
  String get payoutLink => 'Link a transaction';

  @override
  String get payoutLinkAction => 'Link this transaction';

  @override
  String get payoutNoInflow =>
      'No transaction is linked. The balance changes only when the income is recorded.';

  @override
  String get payoutInflowMissing =>
      'This device does not have the transaction yet.';

  @override
  String get payoutCutAccept => 'Accept the cuts';

  @override
  String payoutAdd(String amount, String name) {
    return 'Add $amount to “$name”';
  }

  @override
  String get payoutCutSaved => 'The cuts are saved, only for this period';

  @override
  String payoutAdded(String amount, String name) {
    return 'Transfer $amount to “$name”';
  }

  @override
  String get payoutCutsUndone => 'The cuts are taken back';

  @override
  String get payoutChangeLeave => 'The change may have been saved already';

  @override
  String get payoutSameMissing => 'Enter another amount.';

  @override
  String payoutWas(String amount) {
    return 'It was $amount';
  }

  @override
  String payoutAfterShort(String amount) {
    return 'Short by $amount after this';
  }

  @override
  String payoutAfterLeft(String amount) {
    return '$amount not allocated after this';
  }

  @override
  String get payoutAfterText =>
      'The shares do not change by themselves: you decide on the page of the payout.';

  @override
  String get payoutCorrectNote =>
      'Only the amount of the payout changes, the plan is counted from it. The transaction and the balance stay as they are.';

  @override
  String get payoutCutsBack =>
      'If you cut amounts because there was no payout, they are put back. What you changed later stays.';

  @override
  String get payoutCorrected => 'The payout is corrected';

  @override
  String get payoutReplaced => 'The transaction is linked';

  @override
  String get payoutNoOther => 'There is no other income to choose';

  @override
  String get payoutNoOtherText =>
      'Record the income first, then choose it here.';

  @override
  String get payoutChooseMissing => 'Choose a transaction.';

  @override
  String get payoutLinked => 'linked now';

  @override
  String get payoutAmountDiffers => 'The amount is different';

  @override
  String payoutAmountDiffersText(String became, String was) {
    return 'The payout becomes $became instead of $was. Say why.';
  }

  @override
  String get payoutDelayedAsk => 'Is this the delayed payout?';

  @override
  String get payoutDelayedAnswer => 'Answer';

  @override
  String get payoutDelayedYes => 'Yes, the delayed payout';

  @override
  String payoutDelayedYesText(String amount) {
    return 'The payout of this period becomes $amount instead of 0.';
  }

  @override
  String get payoutDelayedNo => 'No, other income';

  @override
  String get payoutDelayedNoText =>
      'The payout stays 0. The money is part of “can spend”.';

  @override
  String get payoutDelayedOther => 'It is other income now';

  @override
  String get closedPeriods => 'Closed periods';

  @override
  String get closedPeriodsText => 'What was expected and what came';

  @override
  String get closedNone => 'No closed periods yet';

  @override
  String get closedNoneText =>
      'A period closes when you confirm the next payout.';

  @override
  String get closedInitial => 'Initial period, no forecast';

  @override
  String get closedNoForecast => 'First payout, no forecast';

  @override
  String closedForecast(String amount) {
    return 'Forecast $amount';
  }

  @override
  String closedUntil(String date) {
    return 'Closed period, until $date';
  }

  @override
  String get closedHow => 'How it went';

  @override
  String get closedPaid => 'paid';

  @override
  String get closedOutside => 'paid outside the records';

  @override
  String get closedHappened => 'happened outside the records';

  @override
  String get closedSkipped => 'skipped';

  @override
  String get closedCarried => 'carried over to the next period';

  @override
  String get closedNotMarked => 'not marked';

  @override
  String closedSpent(String amount) {
    return 'spent $amount';
  }

  @override
  String get closedSet => 'set aside';

  @override
  String closedSetPart(String amount) {
    return 'set aside $amount';
  }

  @override
  String get closedNotSet => 'not set aside';

  @override
  String closedOf(String spent, String planned) {
    return '$spent of $planned';
  }

  @override
  String get closedToReserve => 'Went to the reserve';

  @override
  String get closedFromReserve => 'Taken from the reserve';

  @override
  String get closedSpentNote =>
      'Spending is counted from the recorded transactions.';

  @override
  String get closedFinal => 'A closed period cannot be corrected.';

  @override
  String get closedNote => 'Later changes of the plan do not change this page.';

  @override
  String get scopeWhat => 'What to change?';

  @override
  String get inPlan => 'In the plan';

  @override
  String scopeOnly(String date) {
    return 'Only $date';
  }

  @override
  String get scopeShow => 'Show it';

  @override
  String eventMovedNow(String date) {
    return 'This time it is moved to $date';
  }

  @override
  String get eventSkippedNow => 'This time it is skipped';

  @override
  String oneOffBackToPlan(String amount) {
    return 'Back to the plan: $amount';
  }

  @override
  String get potSkipped => 'skipped';

  @override
  String get breakdownNotSubtracted => 'Not subtracted in this period';

  @override
  String get oneOffPeriodOnly => 'Only for this period';

  @override
  String get oneOffTimeOnly => 'Only this time';

  @override
  String oneOffFor(String from, String to) {
    return 'Only for $from – $to';
  }

  @override
  String get oneOffUntilPayout => 'Only until the next payout comes';

  @override
  String get oneOffPeriod => 'This period';

  @override
  String get oneOffTime => 'This time';

  @override
  String get oneOffMove => 'Move';

  @override
  String get oneOffSkip => 'Skip';

  @override
  String get oneOffAmount => 'Another amount';

  @override
  String get oneOffNewDay => 'New date';

  @override
  String get oneOffReason => 'Reason, if you like';

  @override
  String get oneOffMoveEvent => 'Move the event';

  @override
  String get oneOffSkipPot => 'Skip this contribution';

  @override
  String get oneOffSkipThis => 'Skip it this time';

  @override
  String oneOffMovesTo(String date) {
    return 'It moves to the period from $date';
  }

  @override
  String get oneOffMovesLater => 'It moves to a later period';

  @override
  String get oneOffStays => 'It stays in this period';

  @override
  String get oneOffYears => 'The plan for the next years does not change.';

  @override
  String get oneOffPlan => 'The plan does not change';

  @override
  String get oneOffNothing => 'Nothing is kept for it in this period';

  @override
  String oneOffAgainFrom(String date, String amount) {
    return 'From $date it is as in the plan: $amount.';
  }

  @override
  String oneOffAgain(String amount) {
    return 'After the next payout it is as in the plan: $amount.';
  }

  @override
  String get oneOffNextPayments =>
      'The next payments stay as they are in the plan.';

  @override
  String get oneOffNextContributions =>
      'The next contributions stay as they are in the plan.';

  @override
  String get oneOffGoalLater => 'The goal may be reached later.';

  @override
  String get oneOffCatchUp =>
      'The next contributions get larger, to be in time.';

  @override
  String get oneOffLighter => 'The next contributions get smaller.';

  @override
  String oneOffDeposited(String amount) {
    return '$amount is set aside already, it stays there.';
  }

  @override
  String oneOffTooMuch(String amount) {
    return '$amount more than is left of the payout';
  }

  @override
  String get oneOffTooMuchText => 'Then there is less to spend.';

  @override
  String get oneOffNowSkipped => 'It is skipped in this period';

  @override
  String oneOffNowAmount(String amount, String planned) {
    return 'Now $amount, in the plan $planned';
  }

  @override
  String oneOffMoved(String from, String to) {
    return 'Moved from $from to $to';
  }

  @override
  String oneOffBackTo(String date) {
    return 'Move it back to $date';
  }

  @override
  String get oneOffSaved => 'Saved, only for this period';

  @override
  String get oneOffGone => 'It cannot be changed in this period now';

  @override
  String get oneOffGoneText =>
      'It is paid or skipped already, or a new period has begun. Go back and look again.';

  @override
  String get oneOffRowSkipped => 'skipped in this period';

  @override
  String oneOffRowAmount(String amount) {
    return 'in this period $amount';
  }

  @override
  String oneOffRowMoved(String date) {
    return 'moved to $date';
  }

  @override
  String ruleAnyHint(String to) {
    return 'It works when the money is seen on $to. Choose an account only if $to sends no notifications.';
  }

  @override
  String ruleFromAll(String from) {
    return 'Every expense of exactly this amount from $from will be set aside, even a purchase';
  }

  @override
  String ruleFromWhen(String from, String to) {
    return 'It works as soon as the money leaves $from. Choose it only if $to sends no notifications.';
  }

  @override
  String rulesIdle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count do nothing',
      one: '1 does nothing',
    );
    return '$_temp0';
  }

  @override
  String byRuleFrom(String moment, String account) {
    return '$moment, from $account';
  }

  @override
  String byRuleTo(String moment, String account) {
    return '$moment, to $account';
  }

  @override
  String get prioritiesCalm =>
      'While there is enough money, the order changes nothing';

  @override
  String get prioritiesCut =>
      'When a payout is short, you will be offered to cut amounts from the end of the list, such as contributions to savings pots. Mandatory payments are not cut.';

  @override
  String prioritiesThere(String order) {
    return 'There: $order';
  }

  @override
  String get spendTitle => 'Where did the money come from?';

  @override
  String spendAccumulated(String amount) {
    return '$amount accumulated';
  }

  @override
  String get spendTargetMissing => 'Choose where the money comes from.';

  @override
  String get spendReasonMissing => 'Write why you take money from the cushion.';

  @override
  String spendWithdraw(String amount) {
    return 'Withdraw $amount';
  }

  @override
  String get spendStatus => 'Status';

  @override
  String get spendFullLater =>
      'After saving you will see when it is full again.';

  @override
  String spendAbove(String amount) {
    return 'The savings pot will go to 0, $amount will become a large expense';
  }

  @override
  String spendAboveCushion(String amount) {
    return 'The cushion will go to 0, $amount will become a large expense';
  }

  @override
  String spendLate(String date, String taken, String amount) {
    return 'On $date only $taken was there to take, $amount will become a large expense';
  }

  @override
  String get spendLeaveWarning => 'The spending may have been saved already';

  @override
  String get spendSaved => 'The spending is saved';

  @override
  String get withdrawalCancel => 'Cancel the withdrawal';

  @override
  String get withdrawalCancelTitle => 'Cancel the withdrawal?';

  @override
  String get withdrawalCancelText =>
      'The transaction goes back to review. The cancellation stays in the history.';

  @override
  String get withdrawalCancelled => 'The withdrawal is cancelled';

  @override
  String get withdrawalLeave => 'Leave as it is';

  @override
  String get spendUndo => 'Put the money back';

  @override
  String get spendUndoTitle => 'Put the money back?';

  @override
  String get spendUndone => 'The money is back in the savings pot';

  @override
  String potSpent(String amount) {
    return 'Spent as intended, $amount';
  }

  @override
  String get potSpentText => 'Contributions go on for the same goal.';

  @override
  String get potSpentEvent => 'Spent as intended';

  @override
  String get potWithdrawal => 'Withdrawal';

  @override
  String get potBack => 'The money is back';

  @override
  String potRecovery(String date) {
    return 'Full again: $date, as counted on that day';
  }

  @override
  String potRest(String amount) {
    return '$amount more was a large expense';
  }

  @override
  String get potPurchase => 'Record the purchase';

  @override
  String get potTakeOut => 'Take money out';

  @override
  String get transactionFromPot => 'from a savings pot';

  @override
  String get transactionFromCushion => 'from the cushion';

  @override
  String get spentFrom => 'From';

  @override
  String get spentTaken => 'Taken from there';

  @override
  String get spentRest => 'Large expense';

  @override
  String get spentReason => 'Reason';

  @override
  String get spentFull => 'Full again, as counted then';

  @override
  String get spentChange => 'Change where it came from';

  @override
  String get reviewSavedFor =>
      'Saved up for it? Choose \"Other large\", then take the money from the savings pot.';

  @override
  String get reviewTakeSaved => 'Take from savings';

  @override
  String reviewDoneSaved(String amount, String name) {
    return '$amount: from savings, $name';
  }

  @override
  String get entryFromPot => 'From a savings pot or the cushion';

  @override
  String get entryNotFromPot => 'Just a transfer, not from a savings pot';

  @override
  String get entryPaidElsewhere => 'Paid with another account?';

  @override
  String entryPaidElsewhereText(String account) {
    return 'Choose \"Transfer\": the money goes from $account to the account you paid with.';
  }

  @override
  String spendTransferNote(String account) {
    return 'After this you can record the purchase itself on $account.';
  }

  @override
  String get paidWithTitle => 'Which account did you pay with?';

  @override
  String paidWithSavings(String account) {
    return 'With $account, where the savings are';
  }

  @override
  String get paidWithSavingsNote => 'The money left it directly.';

  @override
  String paidWithOther(String account) {
    return 'With another one, for example $account';
  }

  @override
  String paidWithOtherNote(String account) {
    return 'First move the money from $account in your bank.';
  }

  @override
  String get spendMoveFirst => 'First move the money in your bank';

  @override
  String get spendMoveFirstText =>
      'Vektor does not move it. When the money is on the account you paid with, record the transfer here.';

  @override
  String purchaseNextText(String account) {
    return 'Now record the purchase itself on $account.';
  }

  @override
  String get purchaseSkip => 'Skip, it is there already';

  @override
  String get entryLarge => 'Large';

  @override
  String spendSavedFull(String date) {
    return 'The spending is saved. The cushion is full again: $date';
  }

  @override
  String get spentClosed => 'This savings pot is not in the plan any more';

  @override
  String get potClose => 'Archive the savings pot';

  @override
  String get potCloseTitle => 'Archive the savings pot?';

  @override
  String get potCloseText =>
      'Contributions stop and are not subtracted from “can spend” any more.';

  @override
  String get potCloseHistory =>
      'Its transactions stay in the history of the account. While it is in the archive, they cannot be cancelled, edited or deleted. After it is restored, a transfer to it can be cancelled only when there is enough money in it.';

  @override
  String get potCloseRules =>
      'Transfer rules for it do nothing while it is in the archive.';

  @override
  String get potCloseLater =>
      'It can be restored later, from the archive in “Savings”.';

  @override
  String get potCloseKeep => 'Keep saving';

  @override
  String get potClosed => 'The savings pot is in the archive';

  @override
  String potCloseSpent(String name) {
    return '$name is empty now.';
  }

  @override
  String get potSpentEmptyText =>
      'Contributions go on for the same goal. If you do not need it any more, archive the savings pot.';

  @override
  String withdrawalTransferStays(String account) {
    return 'The transfer to $account stays';
  }

  @override
  String get withdrawalTransferStaysText =>
      'The money is still there. If you move it back in your bank, record that transfer too.';

  @override
  String get purchaseNotSaved =>
      'The transfer is saved, the purchase is not recorded';

  @override
  String get purchaseLeave => 'The purchase is not recorded';

  @override
  String purchaseLeaveText(String account, String amount) {
    return 'Only the transfer is saved: $account has $amount more than in the bank.';
  }

  @override
  String get purchaseSkipNote => 'Then choose \"Other large\" in Review.';

  @override
  String cushionFullAgain(String date) {
    return 'The cushion is full again: $date.';
  }

  @override
  String get spentClosedText =>
      'Nothing can be put back into it, so this transaction cannot be edited or deleted. If the pot is in the archive, restore it in “Savings” first.';

  @override
  String get potCloseGone =>
      'This savings pot is in the archive already, or it was deleted';

  @override
  String get templates => 'Templates';

  @override
  String get templatesText => 'How the notifications of your bank are read';

  @override
  String get templatesSame => 'The same on all your devices';

  @override
  String get templatesNone => 'No templates yet';

  @override
  String get templatesNoneText =>
      'A template tells the app where the amount, the shop and the balance are in the notifications of your bank. Paste one of them, and Vektor makes a template from it.';

  @override
  String get templatesOffline =>
      'Templates can be changed only with a connection.';

  @override
  String get templateNoAccount =>
      'The account is chosen in “Bank notifications”';

  @override
  String get templateNew => 'New template';

  @override
  String get templateImport => 'Import from a file';

  @override
  String get sampleTitle => 'Paste a notification';

  @override
  String get sampleText =>
      'Copy the text of a notification about a purchase and paste it here. Vektor shows what it understands before anything is saved.';

  @override
  String get sampleAnother => 'Another sample';

  @override
  String get sampleAnotherText =>
      'Paste a cash withdrawal, an income or a refund: one template reads all notifications of the bank.';

  @override
  String get sampleField => 'Text of the notification';

  @override
  String get samplePrivate => 'The text stays on this device';

  @override
  String get samplePrivateText =>
      'It goes neither to the server nor into a file. Only the rules made from it are saved.';

  @override
  String get sampleUse => 'Use this text';

  @override
  String get sampleReading => 'Reading';

  @override
  String get sampleMissing => 'Paste a text.';

  @override
  String get sampleTooLong =>
      'This is longer than a notification. Paste only its text.';

  @override
  String get sampleThere => 'This text is there already.';

  @override
  String get sampleRemove => 'Remove this sample';

  @override
  String get templateOf => 'Template for notifications';

  @override
  String get templateForm => 'Form';

  @override
  String get templateText => 'Text';

  @override
  String get templateRecognized => 'What is recognized';

  @override
  String get templateShop => 'Shop';

  @override
  String get templateBalance => 'Balance';

  @override
  String get templateNotFound => 'not found';

  @override
  String templateAvailable(String amount) {
    return '$amount, available';
  }

  @override
  String templatePosted(String amount) {
    return '$amount, posted';
  }

  @override
  String get templateIsHold => 'On hold: the bank has not posted it yet';

  @override
  String get unreadTitle => 'Not recognized';

  @override
  String get unreadSkipped =>
      'The text has a word from “Skip if the text has”, so it is not a transaction.';

  @override
  String get unreadTooLong =>
      'The text is longer than a notification. Paste only its text.';

  @override
  String unreadNotDone(String word) {
    return '“$word” says that no money has moved. Such a notification is not recorded as a transaction.';
  }

  @override
  String get unreadNoAmount =>
      'There is no clear amount. Look below at what stands right before and right after it, or paste another notification.';

  @override
  String get unreadWords =>
      'Vektor does not know these words and does not guess. Tap a word and say what it means.';

  @override
  String get unreadNumbers =>
      'There is one more number, and it is not clear what it means. You will enter such a transaction by hand.';

  @override
  String unreadCurrency(String currency) {
    return 'The amount is not in $currency, the currency of your accounts.';
  }

  @override
  String get unreadSign =>
      'It is not clear whether money was spent or came in. If a word says it, tap this word.';

  @override
  String get unreadSignNone =>
      'It is not clear whether money was spent or came in. You will enter such a transaction by hand.';

  @override
  String get unreadUnclear =>
      'Not everything is clear, and a wrong amount is worse than none. You will enter such a transaction by hand.';

  @override
  String get unreadSlow => 'A rule takes too long. Make it simpler in “Text”.';

  @override
  String unreadShop(String name) {
    return '“$name” is the name of a shop';
  }

  @override
  String wordTitle(String word) {
    return 'What does “$word” mean?';
  }

  @override
  String get wordNotName => 'Not for names';

  @override
  String get wordNotNameText =>
      'For the name of a person, a shop or a street choose the first answer: the word is then not saved. With any other answer it is saved on the server with the template.';

  @override
  String get wordAlways =>
      'Choose only what it means in every notification of this bank.';

  @override
  String get wordExpense => 'Money was spent';

  @override
  String get wordIncome => 'Money came in';

  @override
  String get wordNothing => 'Nothing about the money';

  @override
  String get wordsOwn => 'Your words';

  @override
  String get wordsOwnText =>
      'They are saved on the server with the template, and are not in its file.';

  @override
  String wordRemove(String word) {
    return 'Remove “$word”';
  }

  @override
  String get shopMarkTitle => 'Is it the name of a shop?';

  @override
  String get shopMarkText =>
      'Vektor will read any name in this place, also one that is not in capitals. The name itself is not saved in the template.';

  @override
  String get shopMarkWarning => 'A refusal can be taken for a purchase';

  @override
  String get shopMarkWarningText =>
      'If the bank writes in this place that a payment has failed, in words that Vektor does not know, it will be recorded as a purchase.';

  @override
  String get shopMarkUse => 'Read it as a shop';

  @override
  String get shopMarkCancel => 'Do not read';

  @override
  String get shopAny => 'Any name is read as a shop';

  @override
  String get shopAnyText =>
      'Also one that is not in capitals. A refusal that Vektor does not know can be taken for a purchase.';

  @override
  String get shopAnyUndo => 'Read only clear names';

  @override
  String get templateApp => 'App';

  @override
  String get templateAppHint =>
      'The package of the app, for example com.example.bank. On an Android phone you choose it from a list.';

  @override
  String get templateAppMissing => 'Say which app sends the notifications.';

  @override
  String get templateBefore => 'Right before an amount';

  @override
  String get templateAfter => 'Right after an amount';

  @override
  String get templatePlaceHint =>
      'The sign of the currency, for example: in “Purchase 5.00 EUR” it is “EUR” after the amount. Leave it empty if there is none. It is the same for the balance.';

  @override
  String get templateWhichBalance => 'Which balance';

  @override
  String get templateHoldIf => 'It is a hold if the text has';

  @override
  String get templateSkipIf => 'Skip if the text has';

  @override
  String get templateWordsHint => 'Several words with commas between them.';

  @override
  String get templateByHand => 'Written by hand. Change it in “Text”.';

  @override
  String get templateJson => 'Text of the template';

  @override
  String get templateJsonHint =>
      'For those who know regular expressions. The form shows the same template.';

  @override
  String get templateJsonWrong =>
      'This is not a template: check the brackets, the quotes and the commas.';

  @override
  String templateFieldsWrong(String fields) {
    return 'Correct this: $fields.';
  }

  @override
  String get templateSave => 'Save the template';

  @override
  String get templateSaved => 'The template is saved';

  @override
  String get templateLeave => 'The template may have been saved already';

  @override
  String get templateGone => 'This template was deleted on another device';

  @override
  String get templateExport => 'Export to a file';

  @override
  String get templateExportText =>
      'The file has only this. Your accounts, amounts, samples and your own words are not in it.';

  @override
  String get templateExportSave => 'Save the file';

  @override
  String get templateExported => 'The file is saved';

  @override
  String get templateNotExported => 'The file is not saved';

  @override
  String get templateNotExportedText => 'Choose another place and try again.';

  @override
  String get templateImportTitle => 'Import a template';

  @override
  String get templateImportText =>
      'For notifications. The file has no accounts, amounts or texts.';

  @override
  String get templateImportAccount => 'Use it for the account';

  @override
  String get templateImportAccountMissing => 'Choose an account.';

  @override
  String get templateImportNoAccounts => 'Add an account first.';

  @override
  String get templateImportTry => 'Try it on a notification of yours';

  @override
  String get templateImportTryText =>
      'Another person has made it. After it is added, open it and paste a text of your bank.';

  @override
  String get templateImportThere => 'There is a template for this app already';

  @override
  String get templateImportThereText =>
      'On this device the new one will be used instead. The old one stays in the list.';

  @override
  String get templateImportAdd => 'Add the template';

  @override
  String get templateImported => 'The template is added';

  @override
  String get templateImportBad => 'Template not read';

  @override
  String get templateImportBadText =>
      'The file is damaged or made by another version. Nothing was changed.';

  @override
  String get templateImportAgain => 'Choose another file';

  @override
  String get templateDelete => 'Delete the template';

  @override
  String get templateDeleteTitle => 'Delete the template?';

  @override
  String get templateDeleteText =>
      'Recorded transactions stay. New notifications of this app will go to review as unrecognized. The samples on this device are deleted too.';

  @override
  String get templateDeleted => 'The template is deleted';

  @override
  String get wordName => 'The name of a shop or a person';

  @override
  String get nameTitle => 'The word is not saved';

  @override
  String get nameNotSaved =>
      'Names do not get into the template and do not go to the server.';

  @override
  String get nameNotFound => 'Vektor cannot find the shop here';

  @override
  String get nameNotFoundText =>
      'The bank puts it between other words, and it is not clear where the name ends. You will enter such transactions by hand. Try another notification of the bank: its order of words can be different.';

  @override
  String get nameBack => 'Back to the template';

  @override
  String unreadConflict(String expense, String income) {
    return '“$expense” means an expense, and “$income” means an income.';
  }

  @override
  String unreadConflictIncome(String expense, String income) {
    return '“$expense” means an expense, and you have marked “$income” as an income. If that is wrong, remove the word below.';
  }

  @override
  String unreadConflictExpense(String expense, String income) {
    return '“$income” means an income, and you have marked “$expense” as an expense. If that is wrong, remove the word below.';
  }

  @override
  String unreadConflictBoth(String expense, String income) {
    return 'You have marked “$expense” as an expense and “$income” as an income. Remove one of them below.';
  }

  @override
  String templateUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count samples are not recognized',
      one: 'This sample is not recognized',
    );
    return '$_temp0';
  }

  @override
  String get templateUnreadText =>
      'You will have to enter the transactions of such notifications by hand.';

  @override
  String get templateCorrect => 'Correct the template';

  @override
  String get templateSaveAnyway => 'Save anyway';

  @override
  String get templateNotSaved => 'The template is not saved';

  @override
  String get templateNotSavedText => 'What you have changed will be lost.';

  @override
  String get templateTextFirst => 'Correct the text to go back to the form.';

  @override
  String get templateAppWrong =>
      'It must look like com.example.bank. It is easier to make a template on an Android phone: there you choose the app from a list.';

  @override
  String get templateNotPortable => 'The template cannot be shared yet';

  @override
  String templateNotPortableText(String word) {
    return 'Your word “$word” is in a rule that is written by hand. Take it out of the rule in “Text”.';
  }

  @override
  String get templateSaveTitle => 'Save the template?';

  @override
  String get assignTitle => 'What was it?';

  @override
  String get assignPeople => 'People / unexpected';

  @override
  String assignPeopleLeft(String amount) {
    return '$amount left in this period';
  }

  @override
  String get assignOwn => 'Between own accounts';

  @override
  String get assignArchived =>
      'The account is in the archive: the answer counts when it is restored';

  @override
  String get assignPayout => 'Payout';

  @override
  String get assignPayoutNote => 'Opens the confirmation';

  @override
  String get assignIncomeNote => 'Becomes part of “can spend”';

  @override
  String get assignSavings => 'To a savings pot or the cushion';

  @override
  String get assignElse => 'Something else';

  @override
  String get assignChange => 'Change what it was';

  @override
  String get assignSay => 'Say what it was';

  @override
  String get assignSaved => 'Saved';

  @override
  String assignReserveBecomes(String amount) {
    return 'The reserve becomes $amount.';
  }

  @override
  String get assignWhichEvent => 'Which event?';

  @override
  String get assignWhichPayment => 'Which payment?';

  @override
  String assignEventEffect(String planned, String spent) {
    return 'Expected $planned, spent $spent';
  }

  @override
  String get assignPaid => 'The payment becomes paid';

  @override
  String get assignPaidText => 'Even if the amount differs from the plan.';

  @override
  String get assignMissing => 'Choose what it was.';

  @override
  String get assignOneSide => 'Only one side is visible';

  @override
  String get assignCameTo => 'Came to the account';

  @override
  String get assignLeft => 'Left the account';

  @override
  String get assignOtherLater =>
      'If the other side arrives later, both are merged into one transfer.';

  @override
  String get assignRefused => 'It could not be saved';

  @override
  String get assignRefusedText =>
      'The plan or the transaction has changed since. Go back and choose again.';

  @override
  String get assignClosed => 'It has paid a payment of a closed period';

  @override
  String get assignClosedText => 'What a closed period has counted stays.';

  @override
  String get transactionPeople => 'for people / unexpected';

  @override
  String get transactionPayout => 'payout';

  @override
  String reviewDoneAs(String amount, String what) {
    return '$amount: $what';
  }

  @override
  String assignFromLine(String amount) {
    return '$amount from the line';
  }

  @override
  String assignFromReserve(String amount) {
    return '$amount from the reserve';
  }

  @override
  String assignUncovered(String amount) {
    return '$amount not covered';
  }

  @override
  String wordIsName(String word) {
    return '“$word” is a name: enter such transactions by hand, or paste another sample.';
  }

  @override
  String get assignPaymentsHidden => 'Not in the list';

  @override
  String get assignPaymentsMarked => 'Every payment is marked already';

  @override
  String assignPaymentHidden(String name, String state) {
    return '$name: $state.';
  }

  @override
  String get assignPaidElse => 'Paid with another transaction';

  @override
  String get assignPaymentsHiddenText =>
      'To choose such a payment, mark it as unpaid in the Plan section first.';

  @override
  String get assignNothingToChoose => 'There is nothing to choose.';

  @override
  String get sampleChoose => 'Choose a notification';

  @override
  String get samplePaste => 'Or paste a text';

  @override
  String get savedTitle => 'Saved on this device';

  @override
  String get savedDays => 'The last 90 days.';

  @override
  String get savedMore => 'Show more';

  @override
  String get templateRerun => 'Save and run again on saved notifications';

  @override
  String get rerunTitle => 'Run again';

  @override
  String get rerunRunning => 'Reading the saved notifications';

  @override
  String rerunNew(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new transactions',
      one: '1 new transaction',
      zero: 'No new transactions',
    );
    return '$_temp0';
  }

  @override
  String get rerunText =>
      'From notifications saved on this device over the last 90 days.';

  @override
  String get rerunWaiting => 'Sent when there is a connection';

  @override
  String get rerunLeft => 'Left the review queue';

  @override
  String get rerunKnown => 'Recorded before, not changed';

  @override
  String get rerunDismissed => 'Dismissed before, not changed';

  @override
  String get rerunUnread => 'Still unrecognized';

  @override
  String get rerunReview => 'Go to review';

  @override
  String get rerunDone => 'Done';

  @override
  String get rerunBack => 'Back to the template';

  @override
  String get rerunNone => 'There are no saved notifications on this device';

  @override
  String get rerunNoneText =>
      'Run the template again on the phone that caught them.';

  @override
  String get rerunNotChosen => 'This device does not read this app any more';

  @override
  String get rerunNotChosenText =>
      'The template is saved. Nothing is recorded from the saved notifications until the app is read again.';

  @override
  String get rerunNoAccount => 'This app has no account';

  @override
  String get rerunNoAccountText =>
      'The template is saved. Choose the account, then the saved notifications are read.';

  @override
  String get rerunFailed => 'Not everything was read';

  @override
  String get rerunFailedText =>
      'What is recorded already stays, and nothing is recorded twice.';

  @override
  String get unrecognizedTitle => 'Unrecognized notification';

  @override
  String get unrecognizedUnbound => 'Not bound to an account';

  @override
  String get unrecognizedHere => 'The text is only on this device.';

  @override
  String get unrecognizedGone => 'The text is not on this device any more.';

  @override
  String unrecognizedElsewhere(String name) {
    return 'Text on device $name';
  }

  @override
  String get unrecognizedCreate => 'Create a template from this text';

  @override
  String get unrecognizedCorrect => 'Correct the template';

  @override
  String get unrecognizedDismiss => 'Dismiss';

  @override
  String get unrecognizedEnter => 'Enter manually instead';

  @override
  String get unrecognizedDismissed => 'Dismissed, nothing is recorded';

  @override
  String get unrecognizedEntered => 'Entered by hand';

  @override
  String get unrecognizedRun => 'Save and run again';

  @override
  String get unrecognizedDismissTitle => 'Dismiss the notification?';

  @override
  String get unrecognizedDismissExpense =>
      'The expense will not be recorded. This cannot be undone.';

  @override
  String get unrecognizedDismissText =>
      'Nothing will be recorded. This cannot be undone.';

  @override
  String get sources => 'Bank notifications';

  @override
  String get sourcesNoneShort => 'Not connected';

  @override
  String sourcesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps are read',
      one: '$count app is read',
    );
    return '$_temp0';
  }

  @override
  String get sourcesAndroidShort => 'Only on Android';

  @override
  String get sourcesThisPhone => 'This phone';

  @override
  String get sourcesNone => 'No banking apps connected';

  @override
  String get sourcesNoneText =>
      'Balances and purchases can come from the notifications of your bank.';

  @override
  String get sourcesConnect => 'Connect';

  @override
  String get sourcesConnectAnother => 'Connect another app';

  @override
  String get sourcesOff => 'Bank notifications are not being read';

  @override
  String get sourcesOffText =>
      'Vektor has no access to notifications on this phone.';

  @override
  String get sourcesRestore => 'Restore';

  @override
  String get sourcesEachPhone => 'Each phone has its own list of apps.';

  @override
  String get sourcesAndroid =>
      'Auto-entry from notifications is available only on Android';

  @override
  String get sourcesAndroidText =>
      'On this device you can import a statement or add transactions by hand. What Vektor reads on an Android phone shows up here too.';

  @override
  String get sourceRead => 'read';

  @override
  String get sourceNotRead => 'not read';

  @override
  String get sourceLast => 'Last notification';

  @override
  String get sourceNever => 'never';

  @override
  String silenceTitle(String app, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'No notifications from $app for $_temp0';
  }

  @override
  String get silenceText => 'Check access or enter the balance.';

  @override
  String get silenceCheck => 'Check access';

  @override
  String get silenceHide => 'Hide until the next notification';

  @override
  String get silenceHidden =>
      'The warning about silence is hidden until the next notification.';

  @override
  String sourceSilent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'silent for $_temp0';
  }

  @override
  String get sourceSilenceDays => 'Warn if silent for';

  @override
  String sourceDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String crowdedTitle(String app) {
    return 'Remove the notifications of $app';
  }

  @override
  String crowdedText(int count) {
    return '$count of them are on the phone. Swipe them away in the notification shade. Android keeps no more than 50 of one app: purchases over that are lost.';
  }

  @override
  String get sourceNoAccount => 'Not bound to an account';

  @override
  String get sourceNoAccountText =>
      'Its notifications wait in review until you choose the account.';

  @override
  String get sourceNoTemplate => 'no template yet';

  @override
  String get sourceGone => 'This app is not on the phone any more.';

  @override
  String get sourceDroppedText =>
      'They looked like a message with a one-time code, or had the words that the template skips. Their texts are not kept. If a payment is missing, enter it by hand.';

  @override
  String get sourceTitle => 'Notification source';

  @override
  String get sourceAccount => 'Account';

  @override
  String get sourceTemplate => 'Template';

  @override
  String get sourceTemplateNone => 'Without a template';

  @override
  String get sourceTemplateNoneText =>
      'Its notifications come to review. Make a template from the first one, and the next ones are read by themselves.';

  @override
  String get sourceTemplateSame => 'The template of this app';

  @override
  String sourceTemplateNumber(int number) {
    return 'Template $number';
  }

  @override
  String get sourceConnected => 'Connected';

  @override
  String get sourceAccountMissing => 'Choose the account.';

  @override
  String get sourceChooseAccount => 'Choose the account';

  @override
  String get sourceSaved => 'Saved';

  @override
  String get sourceStop => 'Stop reading this app';

  @override
  String get sourceStopTitle => 'Stop reading this app?';

  @override
  String get sourceStopText =>
      'Its new notifications will not be read. Recorded transactions stay. The saved texts stay on this phone until they are 90 days old.';

  @override
  String get sourceStopAction => 'Stop reading';

  @override
  String get sourceStopped => 'The app is not read any more';

  @override
  String get connectRead => 'What the app will read';

  @override
  String get connectReadChosen =>
      'Only notifications of the banking apps you choose.';

  @override
  String get connectReadHere => 'They are parsed on this phone.';

  @override
  String get connectReadKept =>
      'The original text stays only on this phone, for 90 days.';

  @override
  String get connectReadServer =>
      'The server gets parsed transactions and which apps are read: their names and packages. For an unrecognized notification it gets only a mark, without the text.';

  @override
  String get connectNotNow => 'Not now';

  @override
  String get connectOpenSettings => 'Open the settings';

  @override
  String get connectDone => 'Done, continue';

  @override
  String get connectRestricted => 'Allow restricted settings';

  @override
  String get connectRestricted1 =>
      'Open the page of this app in the phone settings.';

  @override
  String get connectRestricted2 => 'Tap the three dots at the top.';

  @override
  String get connectRestricted3 => 'Choose “Allow restricted settings”.';

  @override
  String get connectRestrictedWhy => 'Why this is needed';

  @override
  String get connectRestrictedWhyText =>
      'The app was installed from a file, not from a store.';

  @override
  String get connectRestrictedNone => 'Is there no such item?';

  @override
  String get connectRestrictedNoneText =>
      'Go on to the next step. If the phone does not let you switch Vektor on there, come back: the item appears after that.';

  @override
  String get connectAccess => 'Give access to notifications';

  @override
  String get connectAccess1 =>
      'Open the list of apps with notification access.';

  @override
  String get connectAccess2 => 'Switch on Vektor.';

  @override
  String get connectAccess3 => 'Come back here.';

  @override
  String get connectAccessWarning => 'The phone will warn you';

  @override
  String get connectAccessWarningText =>
      'It says that Vektor could read all notifications. Vektor reads and keeps only those of the apps you choose. You can take the access back in the same list at any time.';

  @override
  String get connectNotGranted => 'Access not granted';

  @override
  String get connectNotGrantedText =>
      'The setup stopped at this step. Switch on Vektor in the list. If the phone does not allow it, allow restricted settings first.';

  @override
  String get connectGranted => 'Access granted';

  @override
  String get connectGrantedText =>
      'Now the phone must not put the app to sleep.';

  @override
  String get connectCheckText =>
      'Vektor can read the notifications. Check the rest too.';

  @override
  String get connectCheck1 =>
      'Notifications are switched on in the app of the bank and for it in the settings of the phone.';

  @override
  String get connectCheck2 =>
      'The phone does not put Vektor to sleep: battery optimization is off for it, autostart is allowed.';

  @override
  String get connectCheck3 =>
      'If you do not use this card, hide the warning until the next notification.';

  @override
  String get connectOpenVektor => 'Open the settings of Vektor';

  @override
  String get connectAwake => 'Keep the app awake';

  @override
  String get connectAwake1 => 'Switch off battery optimization for Vektor.';

  @override
  String get connectAwake2 =>
      'Allow autostart, if your phone has this setting.';

  @override
  String get connectAwakeHint => 'Where to find it';

  @override
  String get connectAwakeHintText =>
      'Usually: Battery, “Unrestricted”.\nXiaomi, Redmi, POCO: “Autostart”, and Battery saver, “No restrictions”.\nHuawei, Honor: Battery, App launch, manage manually.';

  @override
  String get connectChoose => 'Choose banking apps';

  @override
  String get connectChooseNone => 'Choose at least one app.';

  @override
  String get connectAppMissing =>
      'Is your bank not in the list? Install its app on this phone and sign in to it first.';

  @override
  String get connectAppsFailed => 'The list of apps could not be read';

  @override
  String connectAccountOf(String app) {
    return 'Choose the account of $app.';
  }

  @override
  String get connectAsks =>
      'Then the phone may ask whether Vektor may show notifications. That is only to warn you when a bank goes silent. Everything else works without it.';

  @override
  String connectReadApps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Read $count apps',
      one: 'Read $count app',
    );
    return '$_temp0';
  }

  @override
  String get setupNotifications => 'Let the balance update itself';

  @override
  String get setupNotificationsText =>
      'The app can read the notifications of your bank. Everyday purchases then need no entry at all.';

  @override
  String get setupNotificationsNote =>
      'Only the apps you choose, and the texts stay on this phone. You can do it later: “More”, “Bank notifications”.';

  @override
  String get setupNotificationsConnect => 'Connect notifications';

  @override
  String get setupNotificationsSkip => 'Skip';

  @override
  String sourceDropped(int count) {
    return 'Notifications skipped in 90 days: $count';
  }

  @override
  String get sourceDroppedShort => 'codes and skipped words';

  @override
  String get sourceGoneText =>
      'If you do not need it, choose “Stop reading this app”.';

  @override
  String get sourcesNoAccess => 'No access';

  @override
  String get sourcesSavedNoAccess =>
      'Saved. Vektor has no access to notifications';

  @override
  String get sourcesAccessLeft => 'Vektor still has access to notifications';

  @override
  String get sourcesAccessLeftText =>
      'Without chosen apps nothing is read. To take the access back, switch Vektor off in the list on the phone.';

  @override
  String get statementTitle => 'Import a statement';

  @override
  String get statementEntryText => 'Transactions from a file of your bank';

  @override
  String get statementChoose => 'Choose the file from your bank';

  @override
  String get statementFormats =>
      'CSV, PDF, PDF with attachments or a signed .p7s file. At most 20 MB and 10,000 lines.';

  @override
  String get statementAccount => 'Transactions go to the account';

  @override
  String get statementChooseFile => 'Choose a file';

  @override
  String get statementPrivacy => 'The file stays on this device';

  @override
  String get statementPrivacyText =>
      'Only transactions with their whole texts, the balance and the file name go to the server. There can be names and account numbers in them.';

  @override
  String get statementBefore => 'Imported before';

  @override
  String statementLines(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return '$date, $_temp0';
  }

  @override
  String get statementOffline => 'Import works when the connection is back.';

  @override
  String get statementChange => 'Change';

  @override
  String get statementChangeSpoken => 'Choose another file';

  @override
  String get statementReading => 'Reading the file';

  @override
  String get statementReadingText => 'A large file can take up to a minute.';

  @override
  String get statementCancel => 'Cancel';

  @override
  String get statementPassword => 'Password of the file';

  @override
  String get statementPasswordHint =>
      'It is not saved: you enter it for each import.';

  @override
  String get statementPasswordWrong => 'Wrong password. Nothing was recorded.';

  @override
  String get statementPasswordMissing => 'Enter the password.';

  @override
  String get statementPasswordOpen => 'Open the file';

  @override
  String get statementNoTemplate => 'No template fits this file';

  @override
  String get statementNoTemplateText => 'Choose the one to read it with.';

  @override
  String get statementNoTemplates =>
      'A template says in which column the date, the amount and the name are. You have none for statements yet.';

  @override
  String get statementTooLarge =>
      'File too large: at most 20 MB and 10,000 lines, export a shorter period';

  @override
  String get statementNothing => 'Nothing was recorded.';

  @override
  String statementUnreadable(String reason) {
    return 'Could not read the file: $reason';
  }

  @override
  String get statementReasonTooLarge => 'there is too much inside it';

  @override
  String get statementReasonTimeout => 'it takes too long';

  @override
  String get statementReasonDamaged => 'it is damaged';

  @override
  String get statementReasonFailed => 'the app could not open it';

  @override
  String get statementReasonProtection =>
      'the app does not know this kind of protection';

  @override
  String get statementReasonNoContent =>
      'there is a signature in it, but no statement';

  @override
  String get statementReasonTemplate => 'the template is for another file';

  @override
  String statementAlready(String date) {
    return 'This file was already imported on $date';
  }

  @override
  String get statementAlreadyText => 'No new transactions will appear.';

  @override
  String get statementSignature => 'Signature invalid';

  @override
  String get statementSignatureText =>
      'The file may have been changed after the bank signed it.';

  @override
  String get statementUnverified => 'The signature cannot be checked';

  @override
  String get statementSignatureUnknown =>
      'The app does not know this kind of signature.';

  @override
  String get statementSignatureWeak =>
      'It is of an old kind that can be forged.';

  @override
  String get statementSignatureNobody =>
      'The file does not say whose signature it is.';

  @override
  String get statementSignatureNone =>
      'The file looks like a signed one, but nobody has signed it.';

  @override
  String get statementAnyway => 'Read it anyway';

  @override
  String get statementCheck => 'Check the statement';

  @override
  String get statementChecking => 'Checking';

  @override
  String statementRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'lines read',
      one: 'line read',
    );
    return '$_temp0';
  }

  @override
  String get statementUnread => 'not read';

  @override
  String statementPeriod(String account, String from, String to) {
    return '$account, $from to $to';
  }

  @override
  String statementTotal(String amount) {
    return 'New ones add up to $amount';
  }

  @override
  String statementNew(int count) {
    return 'New $count';
  }

  @override
  String statementNewNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'They will be recorded. $count of them will wait in “Review”.',
      one: 'They will be recorded. 1 of them will wait in “Review”.',
      zero: 'They will be recorded.',
    );
    return '$_temp0';
  }

  @override
  String get statementNoNew => 'There is nothing new in the file.';

  @override
  String statementKnown(int count) {
    return 'Known $count';
  }

  @override
  String get statementKnownNote =>
      'They were recorded before and will not be added again.';

  @override
  String statementSame(int count) {
    return 'Same? $count';
  }

  @override
  String get statementSameNote =>
      'They look like transactions that you have already. After the import say in “Review” whether they are the same.';

  @override
  String statementHold(int count) {
    return 'Was on hold $count';
  }

  @override
  String get statementHoldNote =>
      'The bank held this money before and has posted it now. After the import say in “Review” whether it is the same.';

  @override
  String statementMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count more',
    );
    return '$_temp0';
  }

  @override
  String get statementLeftOut => 'Not read, will be left out';

  @override
  String statementLine(int number, String reason) {
    return 'line $number: $reason';
  }

  @override
  String get statementLineNoAmount => 'no amount';

  @override
  String get statementLineZero => 'the amount is 0';

  @override
  String get statementLineCurrency => 'another currency';

  @override
  String get statementLineNoDate => 'date not recognized';

  @override
  String get statementLineCells =>
      'the columns have moved, so the amount is not clear';

  @override
  String get statementLineBalance =>
      'the balance after it does not match, the amount can be wrong';

  @override
  String get statementLineFuture => 'the date is in the future';

  @override
  String statementBalance(String date, String amount) {
    return 'Balance at the end of $date: $amount';
  }

  @override
  String get statementBalanceNote =>
      'If it is the newest balance of the account, the app counts from it. A difference that it cannot explain goes to everyday spending, a large one to “Review”.';

  @override
  String get statementNoBalance => 'There is no balance in the file';

  @override
  String get statementNoBalanceNote =>
      'What is on the account changes only by new transactions that are later than its last balance.';

  @override
  String get statementImport => 'Import';

  @override
  String get statementImportRest => 'Import the rest';

  @override
  String get statementImporting => 'Importing';

  @override
  String get statementMaybe =>
      'The statement may have been imported already. Try again: nothing will be recorded twice.';

  @override
  String get statementLeave => 'The statement may have been imported already';

  @override
  String get statementLeaveText =>
      'When there is a connection, look for the file in “Imported before”.';

  @override
  String get statementEmpty => 'Nothing to import';

  @override
  String get statementEmptyText =>
      'The template has found no transactions in this file.';

  @override
  String get statementAllIncome => 'Every amount is an income';

  @override
  String get statementAllIncomeText =>
      'If something was spent here, the template reads the file wrongly: do not import it.';

  @override
  String statementStatus(String name) {
    return 'The file has the column “$name”';
  }

  @override
  String get statementStatusText =>
      'The app does not look at it: every line is imported as a finished transaction. Check that none of them was declined or is still waiting.';

  @override
  String get statementOthers => 'There are several statements in the file';

  @override
  String get statementOthersText => 'Only the first one was read.';

  @override
  String get statementNoYear => 'The dates in the file have no year';

  @override
  String get statementNoYearText =>
      'The app takes the last year that fits. If the statement is older, do not import it.';

  @override
  String get statementDone => 'Import finished';

  @override
  String statementRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions recorded',
      one: '1 transaction recorded',
      zero: 'No new transactions',
    );
    return '$_temp0';
  }

  @override
  String statementKnownDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count were known already.',
      one: '1 was known already.',
    );
    return '$_temp0';
  }

  @override
  String get statementDoneText => 'You see them in the history of the account.';

  @override
  String statementReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions to review',
      one: '1 transaction to review',
    );
    return '$_temp0';
  }

  @override
  String statementReviewSame(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count possible duplicates to review',
      one: '1 possible duplicate to review',
    );
    return '$_temp0';
  }

  @override
  String statementReviewHold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count holds and their postings to review',
      one: '1 hold and its posting to review',
    );
    return '$_temp0';
  }

  @override
  String statementBalanceOn(String date) {
    return 'Balance on $date';
  }

  @override
  String get statementUnreadLines => 'Lines not read';

  @override
  String get statementToFeed => 'To the feed';

  @override
  String get statementAgain => 'Import another file';

  @override
  String statementSizeKb(int size) {
    return '$size KB';
  }

  @override
  String statementSizeMb(int size) {
    return '$size MB';
  }

  @override
  String get statementSaved => 'What the server saves with the import';

  @override
  String statementSavedText(String name) {
    return 'The texts of the lines that were read, also with names and account numbers, the numbers that the bank gives them, the balance, the file name “$name”, the first and the last day, the number of lines, and a fingerprint of the file, by which the same file is known again. The file itself is not sent.';
  }

  @override
  String get statementLeaveTitle => 'Leave the import?';

  @override
  String get statementLeftOutText =>
      'If these are transactions, enter them by hand.';

  @override
  String statementBalanceNew(String now, String amount, String date) {
    return 'Now the account has $now. After the import the app counts from $amount at the end of $date. A difference that it cannot explain goes to everyday spending, a large one to “Review”.';
  }

  @override
  String statementBalanceOld(String now) {
    return 'The account has a newer balance, so the import does not change it: $now.';
  }

  @override
  String statementBalanceKept(String now) {
    return 'The import does not change the balance of the account: $now.';
  }

  @override
  String statementBalanceLater(String now, String date) {
    return 'Now the account has $now. Only the new transactions after $date change it.';
  }

  @override
  String get statementWasLeftOut => 'Not read and not imported';

  @override
  String get statementUnchecked => 'The statement is not checked yet';

  @override
  String get statementUncheckedText =>
      'Press “Try again” to see what is new in it.';

  @override
  String get templateForNotifications => 'For notifications';

  @override
  String get templateForNotificationsText => 'The app reads them on this phone';

  @override
  String get templateForStatements => 'For statements';

  @override
  String get templateForStatementsText => 'CSV or PDF files from the bank';

  @override
  String get templateOfStatements => 'Template for statements';

  @override
  String templateStatementRow(String type) {
    return 'Statements, $type';
  }

  @override
  String get statementCreateTemplate => 'Create a template';

  @override
  String get statementFixTemplate => 'Fix the template';

  @override
  String get statementSampleTitle => 'Choose a statement';

  @override
  String get statementSampleText =>
      'Take any statement of this bank: the template is made with it, and you see at once what is read from it.';

  @override
  String get statementSamplePrivate =>
      'Only the template is saved: where the date, the amount and the name are, and what the file is recognized by.';

  @override
  String get statementSampleNoText => 'There is no text in this file';

  @override
  String get statementSampleNoTextHint =>
      'It may be a scan. Download the statement from the bank as CSV or PDF.';

  @override
  String get statementSampleNone =>
      'Choose a statement to see what is read from it.';

  @override
  String get statementSampleChoose => 'Choose a sample file';

  @override
  String get statementSampleAnother => 'Another sample file';

  @override
  String get statementTrialMissing =>
      'Fill in the marked fields to see what is read.';

  @override
  String get statementTrialLines => 'Lines';

  @override
  String statementTrialCount(int read, int unread) {
    return '$read read, $unread not read';
  }

  @override
  String statementTrialReason(int count, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return '$_temp0: $reason';
  }

  @override
  String statementTrialBalanceOn(String date) {
    return 'Balance on $date';
  }

  @override
  String get statementTrialNoBalance => 'not read';

  @override
  String get statementTrialOther => 'The template would not find this file';

  @override
  String get statementTrialOtherText => 'Check what the file is recognized by.';

  @override
  String get statementTrialBalance => 'The column of the balance may not fit';

  @override
  String statementTrialBalanceText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Without it $count lines are read.',
      one: 'Without it 1 line is read.',
    );
    return '$_temp0 The balance of the account will not be taken from the file then.';
  }

  @override
  String get statementTrialBalanceOff => 'Do not read the balance';

  @override
  String get statementTrialAllIncomeText =>
      'If something was spent here, change what a minus means or choose another column.';

  @override
  String get statementFormNothing => 'Nothing is read from this file yet.';

  @override
  String get statementFieldName => 'Name in the list';

  @override
  String get statementFieldNameHint =>
      'For example, the name of the bank. It does not get into an exported file.';

  @override
  String get statementFieldNameWrong => 'This name is too long.';

  @override
  String get statementFieldType => 'File type';

  @override
  String get statementFieldHeader => 'Recognize by the header';

  @override
  String get statementFieldNoHeader => 'There is no such row in the file';

  @override
  String get statementFieldPage => 'Recognize by the text on page 1';

  @override
  String get statementFieldPageHint =>
      'A text that is the same in every statement of this bank, such as its title. Not your name or a number: it is saved on the server and goes into an exported file.';

  @override
  String get statementFieldFileName => 'And by a part of the file name';

  @override
  String get statementFieldFileNameHint =>
      'The part that is the same every month. It can stay empty when the file is recognized by a text in it.';

  @override
  String statementFieldFileNameOf(String name) {
    return 'This file is “$name”. Enter the part that is the same every month. It can stay empty when the file is recognized by a text in it.';
  }

  @override
  String get statementFieldMark =>
      'It is too long or has a long number, such as that of a card. Take a part without it.';

  @override
  String get statementFieldEncoding => 'Encoding';

  @override
  String get statementFieldSeparator => 'Separator';

  @override
  String get statementSemicolon => '; semicolon';

  @override
  String get statementComma => ', comma';

  @override
  String get statementTab => 'tab';

  @override
  String get statementPoint => '. point';

  @override
  String get statementFieldDecimal => 'Decimal sign';

  @override
  String get statementFieldDates => 'Date format';

  @override
  String get statementDateLetters => 'DMY';

  @override
  String get statementFieldDate => 'Date';

  @override
  String get statementFieldDescription => 'Description';

  @override
  String get statementFieldDescriptionText =>
      'The texts of these columns are joined in the order in which you choose them.';

  @override
  String get statementFieldAmounts => 'Amounts are';

  @override
  String get statementAmountsOne => 'in one column';

  @override
  String get statementAmountsTwo => 'expenses and incomes apart';

  @override
  String get statementFieldAmount => 'Amount';

  @override
  String get statementFieldSign => 'An expense is written';

  @override
  String get statementSignMinus => 'with a minus';

  @override
  String get statementSignPlus => 'without a minus';

  @override
  String get statementFieldExpense => 'Expenses';

  @override
  String get statementFieldIncome => 'Incomes';

  @override
  String get statementFieldCurrency => 'Currency';

  @override
  String get statementFieldCurrencyHint =>
      'With it only the lines in the currency of the account are read.';

  @override
  String get statementFieldBankId => 'Number of the transaction at the bank';

  @override
  String get statementFieldBankIdHint =>
      'It helps not to record a transaction twice.';

  @override
  String get statementFieldNone => 'no such column';

  @override
  String get statementFieldBalance => 'Balance';

  @override
  String get statementBalanceNone => 'do not read';

  @override
  String get statementBalanceColumn => 'in a column';

  @override
  String get statementBalanceText => 'after a text';

  @override
  String get statementFieldBalanceColumn => 'Column of the balance';

  @override
  String get statementFieldBalanceLine => 'The newest line is';

  @override
  String get statementBalanceFirst => 'at the top';

  @override
  String get statementBalanceLast => 'at the bottom';

  @override
  String get statementFieldBalanceAfter => 'The text before the balance';

  @override
  String get statementFieldBalanceAfterHint =>
      'For example, “Closing balance”.';

  @override
  String get statementFieldMissing => 'Fill in this field.';

  @override
  String statementColumn(int number) {
    return 'column $number';
  }

  @override
  String statementColumnNamed(int number, String name) {
    return 'column $number, $name';
  }

  @override
  String get statementColumnEmpty => 'empty';

  @override
  String statementColumnHas(String samples) {
    return 'In it: $samples';
  }

  @override
  String get statementColumnsDone => 'Done';

  @override
  String get statementPageTitle => 'Mark the columns';

  @override
  String get statementPageText =>
      'Move the lines between the columns, then say what each column is.';

  @override
  String get statementPageLeft => 'Line to the left';

  @override
  String get statementPageRight => 'Line to the right';

  @override
  String get statementPageAdd => 'Split the column';

  @override
  String get statementPageRemove => 'Join with the one before';

  @override
  String get statementExportText =>
      'The file has only this. Check that there is no name or number of yours in it.';

  @override
  String get statementTemplateDelete =>
      'Recorded transactions stay. The next statement of this bank will need another template.';

  @override
  String get statementJsonHint =>
      'The form shows the same template. The number of columns always comes from the file.';

  @override
  String get statementFormSample =>
      'Choose a sample file: the number of columns is taken from it.';

  @override
  String statementTrialColumns(int now, int was) {
    String _temp0 = intl.Intl.pluralLogic(
      now,
      locale: localeName,
      other: '$now columns',
      one: '1 column',
    );
    return 'The file has $_temp0, the template was made for $was';
  }

  @override
  String get statementTrialColumnsText =>
      'If you save it, the template will read files like this one, and may not read the ones before.';

  @override
  String statementFormFields(String fields) {
    return 'Fill in: $fields.';
  }

  @override
  String statementFormFieldsMore(String fields, int count) {
    return 'Fill in: $fields and $count more.';
  }

  @override
  String statementFormOtherCurrency(String currency) {
    return 'Every line is in another currency. The account is in $currency.';
  }

  @override
  String get statementCurrencies => 'Several columns have a currency';

  @override
  String statementCurrenciesText(String currency) {
    return 'Choose the column with the amounts in $currency, the currency of the account, and the column with the currency of these amounts.';
  }

  @override
  String get statementFormMore => 'More settings';

  @override
  String get statementPageWide =>
      'The table is wider than the screen: move it sideways to see the rest.';

  @override
  String get statementFieldBalanceSeen =>
      'The file seems to have a column of the balance. With it the app finds lines whose cells have moved.';

  @override
  String get statementFieldNoFile =>
      'To change the columns, choose a sample file.';

  @override
  String get statementFieldHeaderHint =>
      'This text is saved on the server and goes into an exported file. Choose the row with the names of the columns, not one with your name or a number.';

  @override
  String get statementHeaderOwn =>
      'Check that your name or account number is not here';

  @override
  String statementHeaderOwnText(String none) {
    return 'If there is no row with the names of the columns, choose “$none”.';
  }

  @override
  String get archive => 'Archived';

  @override
  String get archiveAction => 'Archive';

  @override
  String get archiveRestore => 'Restore';

  @override
  String get archiveEmpty => 'The archive is empty';

  @override
  String archivedOn(String day) {
    return 'Archived on $day';
  }

  @override
  String get archivedAlready => 'In the archive';

  @override
  String get accountsArchived => 'Archived accounts';

  @override
  String get accountsArchivedText =>
      'They are not part of any calculation. A restored account counts again with its last balance: enter the one it has now. If a bank app was read for it, choose the account for the app again.';

  @override
  String accountRestoreEffect(String effect) {
    return 'If you restore it: $effect';
  }

  @override
  String get accountRestoreBesides =>
      'This also counts its holds and your answers since it was archived.';

  @override
  String get accountRestoreFirst => 'Restore the account first';

  @override
  String get accountRestore => 'Restore the account';

  @override
  String get accountRestored => 'The account is back. Check its balance';

  @override
  String get paidArchived => 'Restore the account first';

  @override
  String get paidArchivedText =>
      'The payment was paid from an account that is in the archive. It stays paid until the account is back.';

  @override
  String accountArchiveNamed(String name) {
    return 'Archive $name';
  }

  @override
  String get accountArchiveTitle => 'Archive the account?';

  @override
  String get accountArchiveInstead => 'Archive the account';

  @override
  String get accountArchiveBack => 'Back to the account';

  @override
  String get accountArchiveNotYet => 'This account cannot be archived yet';

  @override
  String get accountArchiveFirst =>
      'Change these first: choose another account for them. Transfer rules can also be deleted, and savings pots archived.';

  @override
  String get accountArchiveNoOther =>
      'Change these first. There is no other account of this type to choose for them: add one. Transfer rules can also be deleted, and savings pots archived.';

  @override
  String get accountUsePayment => 'mandatory payment';

  @override
  String accountUseMoves(String day) {
    return 'moves to another account on $day';
  }

  @override
  String get accountArchiveHolds =>
      'Holds on this account will no longer be counted';

  @override
  String accountArchiveWithHolds(String effect) {
    return 'Together with the holds on this account: $effect';
  }

  @override
  String accountArchiveBalance(String amount) {
    return 'The balance $amount will no longer be counted';
  }

  @override
  String get accountArchiveLast =>
      'There is no other everyday account: “can spend” will have nothing to count';

  @override
  String get accountArchiveHistory =>
      'The history stays. You can still answer what waits in the review, but the answers count only when the account is restored.';

  @override
  String accountArchiveApps(String apps) {
    return 'New notifications of $apps will wait in the review until you choose another account for them.';
  }

  @override
  String get accountArchived => 'The account is in the archive';

  @override
  String canSpendLower(String amount) {
    return '“Can spend” and the forecast become lower by $amount.';
  }

  @override
  String canSpendHigher(String amount) {
    return '“Can spend” and the forecast become higher by $amount.';
  }

  @override
  String get canSpendSame => '“Can spend” does not change.';

  @override
  String historyArchivedBalance(String amount) {
    return 'The history stays. The last balance was $amount, it counts again when you restore the account.';
  }

  @override
  String get potsArchived => 'Archived savings pots';

  @override
  String potsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count savings pots',
      one: '1 savings pot',
    );
    return '$_temp0';
  }

  @override
  String get potBackEmpty =>
      'A restored savings pot starts from 0.00: the money does not come back. Its contributions are planned again.';

  @override
  String potArchivedTo(String amount, String name) {
    return '$amount went to $name';
  }

  @override
  String potArchivedReleased(String amount) {
    return '$amount was released';
  }

  @override
  String get potRestored => 'The savings pot is back, with 0.00 in it';

  @override
  String get potRestoredElsewhere =>
      'Another device has restored this savings pot already. Its page says which account it is on';

  @override
  String potRestoredOn(String account) {
    return 'The savings pot is back, on the account $account';
  }

  @override
  String get potRestoreTitle => 'Restore the savings pot?';

  @override
  String get potRestoreAccount =>
      'The account it was on is not in use any more. Choose where to save for it now.';

  @override
  String potMoved(String from, String to) {
    return 'Transfer of the accumulated amount: $from to $to';
  }

  @override
  String get potReleased => 'Not set aside any more';

  @override
  String potMoveAmount(String amount) {
    return '$amount is in it';
  }

  @override
  String get potMoveWhere => 'Where does the money go?';

  @override
  String get potMoveRelease => 'Release';

  @override
  String get potMoveReleaseText =>
      'The money stays on its savings account and is not set aside for anything any more. “Can spend” does not change.';

  @override
  String potMoveBank(String from, String to) {
    return 'The money itself is still on $from. Transfer it to $to in your bank.';
  }

  @override
  String get potMoveMissing => 'Choose where the money goes.';

  @override
  String get potCloseLaterEmpty =>
      'It can be restored later, but it starts from 0.00: the money does not come back.';

  @override
  String get potCloseGoneText => 'Its money was not moved again.';

  @override
  String get potDeleteFinal =>
      'It cannot be restored. The deletion can only be undone in the plan history until the next period begins, and the money does not come back. If you may need the savings pot again, archive it instead.';

  @override
  String get potDeleteRules => 'Transfer rules for it stop working.';

  @override
  String get potDeleteClosed =>
      'Closed periods still show this savings pot. Its transactions stay in the history of the account, but can no longer be cancelled, edited or deleted.';

  @override
  String get cushionStays =>
      'The cushion cannot be deleted once money has come to it or gone out of it.';

  @override
  String get dataTitle => 'Data and account';

  @override
  String get dataYours => 'Your data';

  @override
  String get dataExportText =>
      'One JSON file with everything: accounts, transactions, the plan and its history. It opens without the app. Notification texts are not in it: they are only on the phone. Records that were not sent to the server yet are not in it either.';

  @override
  String get dataExportRunning => 'Collecting your data';

  @override
  String get dataExportRunningText =>
      'The file will be saved on this device. Stay on this screen: if you leave it, there will be no file.';

  @override
  String get dataExportCancel => 'Cancel';

  @override
  String get dataDelete => 'Delete your Vektor account';

  @override
  String get dataDeleteTitle => 'Delete your Vektor account?';

  @override
  String get dataDeleteForGood => 'This cannot be undone';

  @override
  String get dataDeleteText =>
      'Everything is deleted from the server: accounts, transactions, the plan, savings and their history. Shared ledgers stay with the joint payers, your name there becomes “deleted account”. Server backups keep a copy for up to 15 days.';

  @override
  String get dataDeleteExport => 'Export the data first';

  @override
  String get dataDeleteWrong =>
      'Wrong password. Your Vektor account was not deleted.';

  @override
  String get dataDeleteUnconfirmed =>
      'Your Vektor account may already be deleted. Check the connection and try again: if it is, this device will be signed out.';

  @override
  String get dataDeleteDevices =>
      'All your devices are signed out and delete their data as soon as they are online. Unsent records on them are lost. If a device already shows the sign-in screen, its data stays on it. To delete it too, sign in there before you delete your Vektor account.';

  @override
  String get dataEntryText => 'Save to a file, sign out, delete';

  @override
  String get dataExportBusy =>
      'It is making another file. Try again in a minute.';

  @override
  String get dataExportInBrowser =>
      'The file was given to the browser, check the downloads';

  @override
  String dataExportUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unsent records will not be in the file',
      one: '1 unsent record will not be in the file',
    );
    return '$_temp0';
  }

  @override
  String get dataDeleted => 'Your Vektor account is deleted';

  @override
  String get dataDeletedText => 'Server backups keep a copy for up to 15 days.';

  @override
  String get serverTooOld => 'The server cannot do this yet';

  @override
  String get serverTooOldText =>
      'The server has to be updated first. Nothing was changed.';

  @override
  String get debts => 'Debts';

  @override
  String get debtsText => 'With people outside the app';

  @override
  String get debtsEmpty => 'No debts yet';

  @override
  String get debtsEmptyText =>
      'Add a person, then record who has lent to whom.';

  @override
  String get debtsAddPerson => 'Add a counterparty';

  @override
  String get debtsToMe => 'Owed to you';

  @override
  String get debtsByMe => 'You owe';

  @override
  String debtsToMeSum(String amount) {
    return 'owed to you $amount';
  }

  @override
  String debtsByMeSum(String amount) {
    return 'you owe $amount';
  }

  @override
  String get debtsClosed => 'Closed';

  @override
  String get debtsClosedText => 'Nobody owes anything here.';

  @override
  String debtsPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get debtsNoRecords => 'No records yet';

  @override
  String get debtsRecord => 'Record a debt';

  @override
  String debtExpectedBy(String day) {
    return 'expected by $day';
  }

  @override
  String debtGiveBackBy(String day) {
    return 'to give back by $day';
  }

  @override
  String debtOverdueSince(String day) {
    return 'overdue since $day';
  }

  @override
  String get debtNoDate => 'without a date';

  @override
  String debtPartOf(String amount, String when) {
    return '$amount $when';
  }

  @override
  String get debtOwesMe => 'Owes you';

  @override
  String get debtIOwe => 'You owe';

  @override
  String get debtSettled => 'Settled';

  @override
  String debtClosedOn(String day) {
    return 'Closed on $day';
  }

  @override
  String get debtInForecast => 'It is in the forecast, not in “can spend”.';

  @override
  String get debtOutOfForecast =>
      'The repayment is out of the forecast until you set a new date.';

  @override
  String get debtInCanSpend => 'It is subtracted from “can spend”.';

  @override
  String get debtNotYetInCanSpend =>
      'It is in the forecast, not in “can spend” yet.';

  @override
  String get debtNotInForecast =>
      'It is not in the forecast until it has a date.';

  @override
  String get debtSetNewDate => 'Set a new date';

  @override
  String get debtSetDate => 'Set a date';

  @override
  String get debtChangeDate => 'Change the date';

  @override
  String get debtLent => 'You lent';

  @override
  String get debtBorrowed => 'You borrowed';

  @override
  String get debtReturnedToMe => 'Gave back to you';

  @override
  String get debtReturnedByMe => 'You gave back';

  @override
  String get debtRecordRepayment => 'Record a repayment';

  @override
  String get debtRecordMore => 'Lend or borrow more';

  @override
  String get debtRecordAgain => 'Lend or borrow again';

  @override
  String get debtNew => 'New record';

  @override
  String get debtRepayment => 'Repayment';

  @override
  String get debtEdit => 'Edit the record';

  @override
  String debtEditNamed(String record) {
    return 'Edit, $record';
  }

  @override
  String get debtWhat => 'What happened';

  @override
  String get debtWho => 'Who';

  @override
  String get debtWhoMissing => 'Choose who.';

  @override
  String get debtSomeoneNew => 'Someone new';

  @override
  String get debtBackToMe => 'Expected back by, if you like';

  @override
  String get debtBackByMe => 'To give back by, if you like';

  @override
  String get debtRemoveDate => 'Remove the date';

  @override
  String get debtToAccount => 'To the account';

  @override
  String get debtFromAccount => 'From the account';

  @override
  String get debtNoAccount => 'No account';

  @override
  String get debtNoAccountNote => 'Cash, or before the app: no balance changes';

  @override
  String get debtRecordAction => 'Record';

  @override
  String debtRecordAmount(String amount) {
    return 'Record $amount';
  }

  @override
  String get debtFuture => 'This day has not come yet.';

  @override
  String get debtFutureMissing => 'Choose today or an earlier day.';

  @override
  String debtOpposite(String amount) {
    return 'The difference of $amount will become a debt in the opposite direction';
  }

  @override
  String debtOppositeByMe(String name, String amount) {
    return 'After this you owe $name $amount.';
  }

  @override
  String debtOppositeToMe(String name, String amount) {
    return 'After this $name owes you $amount.';
  }

  @override
  String debtNamedToMe(String name) {
    return '$name owes you';
  }

  @override
  String debtNamedByMe(String name) {
    return 'You owe $name';
  }

  @override
  String debtOwesAmount(String who, String amount) {
    return '$who: $amount';
  }

  @override
  String get debtSaved => 'Recorded';

  @override
  String get debtLeaveWarning => 'The record may have been saved already';

  @override
  String get debtLeaveWarningText =>
      'Check the debts when there is a connection.';

  @override
  String get debtPersonGone => 'This person was deleted or archived.';

  @override
  String get debtOfTransaction => 'Debt or loan';

  @override
  String get debtOfTransactionNote => 'Lent, borrowed or given back';

  @override
  String get debtCorrect => 'Correct the amount, date or account';

  @override
  String get debtInArchive =>
      'The account of this transaction is in the archive: restore it to delete the record or to make it something else';

  @override
  String get debtModuleOff =>
      'The module “Debts” is off: turn it on in the settings to change what this was';

  @override
  String get debtOffDeleted => 'Its debt in the module “Debts” is deleted too.';

  @override
  String get debtOffFollows =>
      'The amount of the debt in the module “Debts” changes too.';

  @override
  String get debtOffStaysApart =>
      'The debt of the second one stays in the module “Debts”, but without it.';

  @override
  String get debtRefused => 'The debt could not be saved';

  @override
  String get debtRefusedText =>
      'The person, the account or the transaction has changed since. Go back and look again.';

  @override
  String get debtDelete => 'Delete the record';

  @override
  String get debtDeleteTitle => 'Delete the record?';

  @override
  String get debtDeleteReview =>
      'The transaction stays and waits in “Review” again.';

  @override
  String get debtDeleteEveryday =>
      'The transaction stays, as everyday spending.';

  @override
  String get debtDeleteIncome => 'The transaction stays, as everyday income.';

  @override
  String get debtDeleteCash =>
      'It is linked to no transaction: no balance changes.';

  @override
  String get debtDeleted => 'The record is deleted';

  @override
  String get personAddTitle => 'Who is it?';

  @override
  String get personName => 'Name or nickname';

  @override
  String get personNameHint => 'Only you see it.';

  @override
  String get personNameMissing => 'Enter a name.';

  @override
  String get personAdd => 'Add';

  @override
  String get personUnconfirmed =>
      'The person may have been added already. Try again to find out: nobody is added twice.';

  @override
  String get personLeaveWarning => 'The person may have been added already';

  @override
  String get personRename => 'Change the name';

  @override
  String get personArchiveTitle => 'Archive this person?';

  @override
  String personArchiveBalance(String amount) {
    return 'The debt of $amount will no longer be counted';
  }

  @override
  String get personArchiveToMe =>
      'It leaves the list, the sums and the forecast.';

  @override
  String get personArchiveByMe =>
      'It leaves the list, the sums, “can spend” and the forecast.';

  @override
  String get personArchiveText =>
      'The records stay. You can restore the person later.';

  @override
  String get personArchived => 'The person is in the archive';

  @override
  String get personArchivedText =>
      'The debt is in no calculation. Restore the person to record or change something.';

  @override
  String get personRestored => 'The person is back';

  @override
  String get personOnlyArchive =>
      'A person with records can only be archived: the history stays.';

  @override
  String get personDeleteTitle => 'Delete this person?';

  @override
  String get personDeleteText =>
      'There are no records of debts with this person.';

  @override
  String get personHasRecords => 'There are records of debts';

  @override
  String get personHasRecordsText =>
      'The history would be lost. Archive the person instead.';

  @override
  String get personDeleted => 'The person is deleted';

  @override
  String get personGone => 'This person is not here any more';

  @override
  String get peopleArchived => 'Archived people';

  @override
  String get peopleArchivedText =>
      'Their debts are not part of any calculation. The debts of a restored person count again.';

  @override
  String get transactionDebt => 'debt or loan';

  @override
  String get cancelledDebt => 'The record of the debt is deleted.';

  @override
  String debtLinked(String kind, String name) {
    return '$kind: $name';
  }

  @override
  String debtLinkedAmount(String debt, String amount) {
    return '$debt, $amount';
  }

  @override
  String debtPersonInArchive(String name) {
    return '$name is in the archive: restore the person to change this debt';
  }

  @override
  String debtPersonArchived(String name) {
    return '$name is in the archive now';
  }

  @override
  String get debtPersonArchivedText =>
      'Nothing can be recorded until the person is restored.';

  @override
  String debtPersonDeleted(String name) {
    return '$name is not here any more';
  }

  @override
  String get debtPersonDeletedText =>
      'The person was deleted. Nothing can be recorded here.';

  @override
  String get debtOtherAnswer => 'If it was something else';

  @override
  String debtNamedAmount(String named, String amount) {
    return '$named $amount';
  }

  @override
  String debtUndoDeletes(String name) {
    return 'Debt with $name. “Undo” deletes the record.';
  }

  @override
  String debtStays(String kind, String name) {
    return 'The record “$kind” ($name) stays.';
  }

  @override
  String debtStaysApart(String kind, String name) {
    return 'The record “$kind” ($name) stays, without a transaction.';
  }

  @override
  String get personRestoreFirst => 'Restore the person first';

  @override
  String debtEitherInArchive(String name) {
    return 'The account of this transaction or $name is in the archive now';
  }

  @override
  String get effectDebtGone => 'The record of the debt is deleted.';

  @override
  String get breakdownDebts => 'Your debts';

  @override
  String payoutDebtToMe(String name, String day) {
    return '$name gives back, $day';
  }

  @override
  String payoutDebtByMe(String name, String day) {
    return 'You give back to $name, $day';
  }

  @override
  String get modules => 'Modules';

  @override
  String get modulesDebtsText => 'Who owes whom, with people outside the app';

  @override
  String get modulesOffText =>
      'A module that is off hides its data and does not delete it. Debts are not in “can spend” and the forecast then. The second currency is never in them, even when it is on.';

  @override
  String moduleOff(String module) {
    return 'The module “$module” is off';
  }

  @override
  String get moduleOffText =>
      'It was turned off on another device. Nothing is deleted: turn it on in the settings to go on.';

  @override
  String get setupModules => 'Add what you need';

  @override
  String get setupModulesText => 'You can also turn it on later in settings.';

  @override
  String get secondCurrency => 'Second currency';

  @override
  String get secondCurrencyMissing => 'Choose the second currency.';

  @override
  String get secondCurrencyRefused =>
      'An account or an active shared ledger is in the second currency, so it stays as it was.';

  @override
  String get secondCurrencyLocked =>
      'It cannot be changed: there is already an account in it.';

  @override
  String get secondCurrencyHint =>
      'Its accounts are kept apart and never converted. It cannot be changed after the first account in it.';

  @override
  String get secondCurrencyFixed => 'An account is in this currency';

  @override
  String secondCurrencyLedger(String login) {
    return 'The ledger with $login is in this currency. Break the link to change it.';
  }

  @override
  String get secondThreshold => 'Large in the second currency';

  @override
  String get modulesSecondCurrencyText => 'Separate accounts and exchange';

  @override
  String get moduleOffRefusal => 'This module is off';

  @override
  String get exchange => 'Exchange';

  @override
  String get exchangeEdit => 'Edit the exchange';

  @override
  String get exchangeGave => 'I gave';

  @override
  String get exchangeReceived => 'I received';

  @override
  String get exchangeIsInto => 'Into the second currency';

  @override
  String get exchangeIsFrom => 'From the second currency';

  @override
  String get exchangeReceivedOn => 'Received on';

  @override
  String get exchangeAmountReceived => 'Amount received';

  @override
  String get exchangeGivenFrom => 'Given from';

  @override
  String get exchangeAmountGiven => 'Amount given';

  @override
  String get exchangeNotRecorded => 'Not recorded yet';

  @override
  String get exchangeRate => 'Rate';

  @override
  String get exchangeInto => 'Exchange into the second currency';

  @override
  String get exchangeFrom => 'Exchange from the second currency';

  @override
  String get exchangeNeither => 'Neither spending nor income.';

  @override
  String exchangeLineInto(String amount) {
    return 'Exchange into the second currency: $amount';
  }

  @override
  String exchangeLineFrom(String amount) {
    return 'Exchange from the second currency: $amount';
  }

  @override
  String get exchangeLineIntoText =>
      'A separate line of the period, not everyday spending.';

  @override
  String get exchangeLineFromText =>
      'A separate line of the period, not income.';

  @override
  String get exchangeBothAmounts => 'Both real amounts are needed.';

  @override
  String get exchangeCheck =>
      'Check both amounts: the rate is counted from them again.';

  @override
  String get exchangeSave => 'Save the exchange';

  @override
  String get exchangeSaveBoth => 'Both amounts are right, save';

  @override
  String get exchangeSaved => 'The exchange is saved';

  @override
  String get exchangeNoAccount =>
      'An exchange needs an account in each currency';

  @override
  String get exchangeNoSecondAccount => 'Add one in the second currency first.';

  @override
  String get exchangeNoMainAccount => 'Add one in the main currency first.';

  @override
  String get exchangeGone => 'This exchange is no longer there';

  @override
  String get exchangeGoneText =>
      'It was deleted, or one of its transactions is something else now.';

  @override
  String get exchangeRefused => 'The exchange could not be saved';

  @override
  String get exchangeRefusedText =>
      'An account or a transaction has changed since. Go back and look again.';

  @override
  String get exchangeLeaveWarning => 'The exchange may have been saved already';

  @override
  String get exchangeSideWaits => 'One side may be recorded twice';

  @override
  String get exchangeSideWaitsText => 'Decide about it in “Review” first.';

  @override
  String get accountCurrency => 'Currency';

  @override
  String accountCurrencyMain(String code) {
    return 'Main: $code';
  }

  @override
  String accountCurrencySecond(String code) {
    return 'Second: $code';
  }

  @override
  String get transactionExchange => 'exchange';

  @override
  String get transactionShared => 'shared expense';

  @override
  String get transactionSettlement => 'settlement';

  @override
  String get sharesMismatch => 'The shares are not the whole amount';

  @override
  String get pairBroken => 'The link with this joint payer is broken';

  @override
  String get pairBrokenText => 'The shared ledger can only be read.';

  @override
  String exchangeTo(String account) {
    return 'Exchange to $account';
  }

  @override
  String exchangeFromAccount(String account) {
    return 'Exchange from $account';
  }

  @override
  String get exchangeModuleOff =>
      'The module “Second currency” is off: turn it on in the settings to change this exchange';

  @override
  String get exchangeInArchive =>
      'One of its accounts is in the archive: restore it to make this something else';

  @override
  String get exchangeDeleteTitle => 'Delete the exchange?';

  @override
  String get exchangeUndoText =>
      'The exchange is taken apart, both transactions stay. The other one waits in “Review”, and so does this one if it is large or was decided there.';

  @override
  String get cancelledExchange =>
      'The exchange is taken apart, its other transaction waits in “Review”.';

  @override
  String get exchangeRateChanged => 'Rate changed';

  @override
  String get exchangeOtherAnswerText =>
      'The exchange is then taken apart, and its other transaction waits in “Review”.';

  @override
  String get feedSecondNote =>
      'The balances of these accounts are not part of the forecast or “can spend”: they are in another currency, and nothing is converted.';

  @override
  String exchangeLastOn(String day) {
    return 'last on $day';
  }

  @override
  String get accountSecondNote => 'in the second currency';

  @override
  String get entryBetweenCurrencies =>
      'Between two currencies it is an exchange: open “More”, then “Exchange”.';

  @override
  String get sourceAccountHidden =>
      'The account of this app is in the second currency, and that module is off. Its notifications are still recorded.';

  @override
  String get duplicateExchangeApart =>
      'The exchange of the second record is then taken apart, and its other transaction waits in “Review”.';

  @override
  String rateUnit(String many, String one) {
    return '$many per 1 $one';
  }

  @override
  String get staleHoldExchange =>
      'It is one side of an exchange. If the bank has cancelled it, the exchange is taken apart, and the other transaction waits in “Review”.';

  @override
  String get staleHoldExchangeOff =>
      'It is one side of an exchange. If the bank has cancelled it, turn the module “Second currency” on in the settings first.';

  @override
  String get feedNoMainAccount => 'Add an account in the main currency';

  @override
  String get feedNoMainAccountText =>
      '“Can spend” and the forecast are counted in the main currency only.';

  @override
  String get exchangeUndoSplits =>
      '“Undo” takes the exchange apart: both transactions stay and wait in “Review”.';

  @override
  String get exchangeSideTaken => 'The other side already has another purpose';

  @override
  String get exchangeSideTakenText =>
      'Another device was first. Choose another transaction or “Not recorded yet”.';

  @override
  String get exchangeSideTakenAlone =>
      'Another device was first. If the right one is not here yet, choose “Not recorded yet”.';

  @override
  String get exchangeSideMissing =>
      'Choose the other side or “Not recorded yet”.';

  @override
  String get sharedExpenses => 'Shared expenses';

  @override
  String get modulesSharedText => 'A common ledger with another user';

  @override
  String get pairsText => 'Joint payers on your server';

  @override
  String get pairsEmpty => 'No joint payers yet';

  @override
  String get pairsEmptyText =>
      'Both of you use the app on the same server. Only the shared ledger is visible to the other.';

  @override
  String get pairsInvite => 'Invite';

  @override
  String get pairsInviteLogin => 'Login of the other person';

  @override
  String get pairsInviteHint =>
      'On the same server. Capital and small letters in the login are different. To answer, the other person turns on “Shared expenses” in the settings.';

  @override
  String get pairsInviteSend => 'Send the invitation';

  @override
  String get pairsInviteSent => 'The invitation is sent';

  @override
  String get pairsUserNotFound => 'User not found';

  @override
  String get pairsSelf => 'This is your own login';

  @override
  String pairsLinked(String login) {
    return 'You already keep shared expenses with $login';
  }

  @override
  String pairsAlreadyInvited(String login) {
    return '$login has already invited you: go back and answer the invitation';
  }

  @override
  String pairsOtherCurrency(String currency) {
    return 'This person does not have $currency in the app. Ask them to add it.';
  }

  @override
  String pairsOtherCurrencyChoice(String currency) {
    return 'This person does not have $currency in the app. Choose another currency, or ask them to add it.';
  }

  @override
  String pairsOwnCurrency(String currency, String login) {
    return 'You do not have $currency, the currency of this ledger with $login';
  }

  @override
  String get pairsCurrency => 'Currency of the ledger';

  @override
  String pairsLedgerIn(String currency) {
    return 'The ledger will be in $currency';
  }

  @override
  String get pairsCurrencyFinal => 'It cannot be changed later.';

  @override
  String get pairsSecond =>
      'It is your second currency: this ledger will not be part of your everyday spending, the forecast or “can spend”.';

  @override
  String get pairsAcceptOff =>
      'To accept, turn on the module “Second currency”';

  @override
  String pairsInviterCurrency(String login) {
    return '$login cannot keep the ledger in this currency any more. You can decline the invitation.';
  }

  @override
  String get pairsChanged => 'The invitation has changed, look at it again';

  @override
  String get pairsReceived => 'invites you to keep shared expenses';

  @override
  String get pairsReceivedText =>
      'The other person will see only the shared ledger, nothing else.';

  @override
  String get pairsAccept => 'Accept';

  @override
  String get pairsDecline => 'Decline';

  @override
  String pairsAccepted(String login) {
    return 'You keep shared expenses with $login now';
  }

  @override
  String get pairsDeclined =>
      'The invitation is declined. If you change your mind, invite this person yourself.';

  @override
  String get pairsAnswered =>
      'This invitation does not wait for an answer any more';

  @override
  String get pairsActive => 'you are linked';

  @override
  String get pairsBroken => 'the link is broken';

  @override
  String get pairsDeletedAccount => 'Deleted account';

  @override
  String pairsSentOn(String day) {
    return 'invitation sent on $day';
  }

  @override
  String get pairsDeclinedMark => 'declined';

  @override
  String get pairsInviteAgain => 'Invite again';

  @override
  String pairsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invitations wait for your answer',
      one: '1 invitation waits for your answer',
    );
    return '$_temp0';
  }

  @override
  String pairsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count joint payers',
      one: '1 joint payer',
    );
    return '$_temp0';
  }

  @override
  String pairsAlreadyInvitedHere(String login) {
    return '$login has already invited you: answer the invitation in this list';
  }

  @override
  String get pairsOtherCurrencyText =>
      'Add it as the second currency in the settings, or decline the invitation.';

  @override
  String pairsAgainGone(String currency) {
    return 'You do not have $currency in the app any more.';
  }

  @override
  String get pairsInviteOther =>
      'To invite in another currency, press “Invite” below.';

  @override
  String pairsSecondFixed(String currency) {
    return 'Your second currency is $currency, and it cannot be changed: an account or a shared ledger is in it. You can decline the invitation.';
  }

  @override
  String pairsSentWaiting(String day) {
    return 'waiting for an answer, sent on $day';
  }

  @override
  String get modulesOffShared => 'Your joint payers keep the shared ledger.';

  @override
  String pairsInvitesYou(String login) {
    return '$login invites you';
  }

  @override
  String get pairsTurnOn => 'Turn it on to answer';

  @override
  String get pairsAnswer => 'Answer';

  @override
  String get pairsInvitationOff =>
      'Invitation to shared expenses: turn the module on';

  @override
  String pairsInvitationsOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invitations',
      one: '$count invitation',
    );
    return '$_temp0 to shared expenses: turn the module on';
  }

  @override
  String get ledgerText => 'Shared ledger';

  @override
  String get ledgerNotInCanSpend => 'Not part of “can spend”';

  @override
  String get ledgerSecond =>
      'Not part of your everyday spending, the forecast or “can spend”.';

  @override
  String get ledgerHidden =>
      'This ledger is in your second currency: turn the module on to see it';

  @override
  String get ledgerBalance => 'Balance';

  @override
  String get ledgerEmpty => 'No shared expenses yet';

  @override
  String get ledgerEmptyText =>
      'Record the first one: both of you will see it.';

  @override
  String get ledgerRecords => 'Records';

  @override
  String get ledgerEarlier => 'Show earlier records';

  @override
  String get ledgerRecordExpense => 'Record an expense';

  @override
  String get ledgerSettleUp => 'Settle up';

  @override
  String get ledgerSharesAndLink => 'Shares and the link';

  @override
  String get ledgerYouPaid => 'You paid';

  @override
  String ledgerTheyPaid(String name) {
    return '$name paid';
  }

  @override
  String ledgerYouGave(String name) {
    return 'You gave $name';
  }

  @override
  String ledgerTheyGave(String name) {
    return '$name gave you';
  }

  @override
  String ledgerDeletedTitle(String record) {
    return '$record, deleted';
  }

  @override
  String ledgerDeletedBy(String name, String when) {
    return 'Deleted by $name, $when';
  }

  @override
  String ledgerDeletedByYou(String when) {
    return 'You deleted it, $when';
  }

  @override
  String ledgerChangedBy(String name, String when) {
    return 'Changed by $name, $when';
  }

  @override
  String ledgerChangedByYou(String when) {
    return 'You changed it, $when';
  }

  @override
  String get ledgerSharedEqually => 'shared equally';

  @override
  String ledgerSharedOwn(String share) {
    return 'your share $share';
  }

  @override
  String ledgerBalanceBecame(String amount) {
    return 'The balance became $amount';
  }

  @override
  String ledgerWith(String name) {
    return 'With $name';
  }

  @override
  String ledgerSharedWith(String name) {
    return 'Shared with $name';
  }

  @override
  String ledgerOfIt(String owes) {
    return '$owes of it';
  }

  @override
  String get ledgerYourShare => 'Your share';

  @override
  String ledgerShareOf(String name) {
    return '$name’s share';
  }

  @override
  String get ledgerYou => 'You';

  @override
  String get ledgerExpense => 'Shared expense';

  @override
  String get ledgerSettlement => 'Settlement';

  @override
  String get ledgerWhatFor => 'What for, if you like';

  @override
  String get ledgerWhatForLong => 'This text is too long.';

  @override
  String get ledgerWhoPaid => 'Who paid';

  @override
  String get ledgerWhoGave => 'Who gave the money';

  @override
  String get ledgerShares => 'Shares';

  @override
  String get ledgerEqual => 'Equal';

  @override
  String get ledgerPercent => 'Percent';

  @override
  String get ledgerAmounts => 'Amounts';

  @override
  String ledgerPercentOf(String name) {
    return '$name, %';
  }

  @override
  String ledgerPercentText(String name, String percent) {
    return '$name: $percent%';
  }

  @override
  String ledgerMismatch(String shares, String amount) {
    return 'The shares are $shares, the expense is $amount';
  }

  @override
  String ledgerShareOutMore(String amount) {
    return 'Share out $amount more.';
  }

  @override
  String ledgerShareOutLess(String amount) {
    return 'Make the shares $amount smaller.';
  }

  @override
  String get ledgerPercentMissing => 'Enter a whole percent from 0 to 100.';

  @override
  String get ledgerSharesMissing => 'Enter both shares.';

  @override
  String ledgerPartnerSees(String name) {
    return '$name will see the change';
  }

  @override
  String get ledgerHistoryKeeps =>
      'The history keeps who changed what and when.';

  @override
  String ledgerWas(String amount) {
    return 'was $amount';
  }

  @override
  String ledgerTransactionStays(String amount) {
    return 'Your transaction stays as it is: $amount.';
  }

  @override
  String get ledgerPayerDetaches =>
      'Your transaction will not belong to this record any more.';

  @override
  String get ledgerChangedMeanwhile =>
      'The record was changed while it was open here';

  @override
  String get ledgerChangedMeanwhileText =>
      'Only what you change here is saved. The rest stays as it is in the ledger, not as it is on this screen.';

  @override
  String get ledgerRecordDeleted => 'This record is deleted';

  @override
  String get ledgerRecordDeletedText =>
      'It stays in the history and is not counted.';

  @override
  String get ledgerRecordGone => 'This record is not here any more';

  @override
  String get ledgerGone => 'This ledger is not here any more';

  @override
  String get ledgerUsualShares => 'Usual shares';

  @override
  String get ledgerUsualSharesNote =>
      'For new records. The old ones do not change.';

  @override
  String get ledgerUsualSharesSaved => 'The usual shares are saved';

  @override
  String get ledgerBreak => 'Break the link';

  @override
  String ledgerBreakTitle(String name) {
    return 'Break the link with $name?';
  }

  @override
  String get ledgerBreakText =>
      'New records will not be possible. The history and the final balance stay visible to both of you.';

  @override
  String get ledgerBreakFinal =>
      'This cannot be undone: a new invitation begins a new ledger.';

  @override
  String get ledgerBroken => 'The link is broken';

  @override
  String get ledgerBrokenText =>
      'The history stays for both of you, new records are not possible.';

  @override
  String get ledgerAccountDeletedText =>
      'This account was deleted. The history stays with you, new records are not possible.';

  @override
  String get ledgerReadOnly => 'Read-only';

  @override
  String get ledgerFinalBalance => 'The final balance';

  @override
  String get ledgerSettlementNote => 'Not income and not an expense';

  @override
  String get ledgerSettlementNoteText => 'It only settles the shared balance.';

  @override
  String get ledgerRecordSettlement => 'Record the settlement';

  @override
  String get ledgerYourTransaction => 'Your transaction';

  @override
  String ledgerDeleteSeen(String name) {
    return '$name will see in the history that you deleted it.';
  }

  @override
  String get ledgerDeleteNoTransaction =>
      'None of your transactions belongs to it: your balances do not change.';

  @override
  String get ledgerRefused => 'The record could not be saved';

  @override
  String get ledgerRefusedText =>
      'The record, the account or the transaction has changed since. Go back and look again.';

  @override
  String get ledgerLeaveText =>
      'Check the shared ledger when there is a connection.';

  @override
  String get ledgerExpenseOption => 'Paid for both of you';

  @override
  String get ledgerSettlementOption => 'With a joint payer';

  @override
  String get ledgerWithWhom => 'With whom';

  @override
  String get ledgerWhomMissing => 'Choose a joint payer.';

  @override
  String get ledgerWhomGone => 'The link with this joint payer is broken.';

  @override
  String get ledgerThere => 'Already in the ledger';

  @override
  String ledgerThereNote(String name, String when) {
    return 'Recorded by $name, $when';
  }

  @override
  String get ledgerThereGone =>
      'Choose again: the record you chose cannot be used any more.';

  @override
  String ledgerDiffer(String transaction, String record) {
    return 'The amounts differ: your transaction is $transaction, the record is $record';
  }

  @override
  String get ledgerDifferText => 'Both stay as they are.';

  @override
  String get ledgerLink => 'Link to the record';

  @override
  String get ledgerEffectGone =>
      'The record is deleted from the shared ledger too.';

  @override
  String get ledgerEffectStays =>
      'The record in the shared ledger stays as it is.';

  @override
  String get ledgerMayFollow =>
      'The record in the shared ledger changes with this transaction only if it was made from it.';

  @override
  String ledgerEffectBelow(String name, String amount) {
    return '$name’s share is $amount: the shared expense cannot be smaller. Change the shares in the ledger first.';
  }

  @override
  String get ledgerOffDeleted =>
      'Its record in the module “Shared expenses” is deleted too.';

  @override
  String get ledgerOffFollows =>
      'Its record in the module “Shared expenses” changes too.';

  @override
  String get ledgerModuleOff =>
      'The module “Shared expenses” is off: turn it on in the settings to change what this was';

  @override
  String ledgerBrokenPurpose(String name) {
    return 'The link with $name is broken: what this was cannot be changed';
  }

  @override
  String get ledgerCancelledGone =>
      'The record is deleted from the shared ledger.';

  @override
  String get ledgerCancelledStays =>
      'The record stays in the shared ledger, without this transaction.';

  @override
  String ledgerUndoDeletes(String name) {
    return 'Shared ledger with $name. “Undo” deletes the record.';
  }

  @override
  String ledgerUndoKeeps(String name) {
    return 'Shared ledger with $name. “Undo” keeps the record.';
  }

  @override
  String get ledgerStaleHold =>
      'If the bank has cancelled it, its record in the shared ledger is deleted too.';

  @override
  String get ledgerStaleHoldStays =>
      'If the bank has cancelled it, the record in the shared ledger stays as it is.';

  @override
  String get ledgerStaleHoldOff =>
      'If the bank has cancelled it, its record in the module “Shared expenses” is deleted too.';

  @override
  String get ledgerStaysApart =>
      'The record of the second one stays in the shared ledger, without it.';

  @override
  String get ledgerOneGoes =>
      'Both are in one shared ledger: the record of the second one is deleted.';

  @override
  String get ledgerOwesYou => 'owes you';

  @override
  String get ledgerYouOwe => 'you owe';

  @override
  String get ledgerSettled => 'settled';

  @override
  String get ledgerSharesChanged => 'Shares changed';

  @override
  String get ledgerPayerChanged => 'Who paid changed';

  @override
  String get ledgerDayChanged => 'Day changed';

  @override
  String get ledgerWhatForChanged => 'What for changed';

  @override
  String get ledgerNothingSaid => 'not said';

  @override
  String get ledgerMade => 'Recorded';

  @override
  String get ledgerWhoGaveMissing => 'Choose who gave the money.';

  @override
  String get ledgerThereMissing => 'Choose a record or “New record”.';

  @override
  String get ledgerNoTransaction => 'No transaction of yours is here';

  @override
  String get ledgerPartnerSeesNot =>
      'The transaction and the account stay yours only.';

  @override
  String get ledgerUsualSharesNotSaved => 'The usual shares are not saved';

  @override
  String get ledgerUsualSharesNotSavedText =>
      'What you have chosen will be lost.';

  @override
  String get ledgerDeletedPurpose =>
      'The account of the joint payer is deleted: what this was cannot be changed';

  @override
  String get ledgerThereMore => 'Show more';

  @override
  String get ledgerThereChoose => 'Choose a record of the ledger';

  @override
  String ledgerNow(String values) {
    return 'Now: $values';
  }

  @override
  String get ledgerNowNoWhatFor => 'no “What for”';

  @override
  String ledgerNoAccountShare(String name) {
    return 'No balance changes, your everyday spending becomes smaller by $name’s share';
  }

  @override
  String ledgerNoAccountShareOf(String amount, String name) {
    return 'No balance changes, your everyday spending becomes smaller by $amount ($name’s share)';
  }

  @override
  String get ledgerNoAccountGave =>
      'No balance changes, your everyday spending becomes smaller by this amount';

  @override
  String ledgerNoAccountGaveOf(String amount) {
    return 'No balance changes, your everyday spending becomes smaller by $amount';
  }

  @override
  String get ledgerNoAccountGot =>
      'No balance changes, your everyday spending becomes larger by this amount';

  @override
  String ledgerNoAccountGotOf(String amount) {
    return 'No balance changes, your everyday spending becomes larger by $amount';
  }

  @override
  String get ledgerFromOtherAccount => 'From an account in another currency';

  @override
  String get ledgerToOtherAccount => 'To an account in another currency';

  @override
  String ledgerOtherNotLeft(String currency) {
    return 'Your everyday spending does not change: the money did not leave your accounts in $currency. The balance of that account does not change either: record the payment there separately.';
  }

  @override
  String ledgerOtherNotCome(String currency) {
    return 'Your everyday spending does not change: the money did not come to your accounts in $currency. The balance of that account does not change either: record the money that came there separately.';
  }

  @override
  String get ledgerOtherRecordPayment =>
      'The balance of that account does not change: record the payment there separately.';

  @override
  String get ledgerOtherRecordMoney =>
      'The balance of that account does not change: record the money that came there separately.';

  @override
  String get ledgerOnlyYou => 'Only you see this.';

  @override
  String ledgerPartnerSeesExpense(String name) {
    return '$name will see the amount, the day, the shares and “What for”';
  }

  @override
  String ledgerPartnerSeesSettlement(String name) {
    return '$name will see the amount and the day, but not the transaction or the account.';
  }

  @override
  String ledgerThereNoteOwn(String name, String when) {
    return 'Recorded by you, with $name, $when';
  }

  @override
  String ledgerLinkHow(String option) {
    return 'If you have one of this money, open it in the review or in the history, choose “$option”, then this record.';
  }

  @override
  String ledgerUndoneDeleted(String name) {
    return '$name deleted the record of this transaction in the shared ledger.';
  }

  @override
  String ledgerUndonePayer(String name) {
    return '$name corrected who paid in the shared record of this transaction.';
  }

  @override
  String ledgerEffectAmount(String amount, String name) {
    return 'The record in the shared ledger becomes $amount, $name will see the change.';
  }

  @override
  String ledgerEffectDay(String day, String name) {
    return 'The day of the record in the shared ledger becomes $day, $name will see the change.';
  }

  @override
  String ledgerEffectAmountDay(String amount, String day, String name) {
    return 'The record in the shared ledger becomes $amount, $day: $name will see the change.';
  }

  @override
  String get scenarios => 'Scenarios';

  @override
  String get modulesScenariosText =>
      'See the future with another income or expense';

  @override
  String get scenariosText => 'Scenarios do not change the plan';

  @override
  String scenariosOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count scenarios are on',
      one: '1 scenario is on',
    );
    return '$_temp0';
  }

  @override
  String get scenariosFull => 'There are too many scenarios';

  @override
  String get scenariosFullText => 'Delete one to add another.';

  @override
  String get scenarioEmpty => 'What happens if you work less?';

  @override
  String scenarioEmptyExample(String income, String was, String date) {
    return 'For example: an expected income of $income instead of $was from $date.';
  }

  @override
  String get scenarioEmptyText =>
      'You will see it over your forecast, and the plan stays as it is.';

  @override
  String get scenarioTry => 'Try this example';

  @override
  String get scenarioExample => 'Working less';

  @override
  String get scenarioNew => 'New scenario';

  @override
  String get scenario => 'Scenario';

  @override
  String scenarioLine(String what, String content, String date) {
    return '$what: $content, from $date';
  }

  @override
  String scenarioLineOnce(String what, String content, String date) {
    return '$what: $content, $date';
  }

  @override
  String scenarioLinesMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more changes',
      one: '1 more change',
    );
    return '$_temp0';
  }

  @override
  String scenarioFrom(String what, String date) {
    return '$what, from $date';
  }

  @override
  String scenarioShort(String name, String amount, String date) {
    return '$name: short by $amount on $date';
  }

  @override
  String get scenarioShortUsual => 'Even with usual income.';

  @override
  String get scenarioShortCautious => 'If income is cautious.';

  @override
  String get scenarioOnlyShown => 'Your plan and “can spend” do not change.';

  @override
  String get scenarioShowFeed => 'Show in the feed';

  @override
  String get scenarioShown => 'Shown in the feed';

  @override
  String scenarioShownOf(String name) {
    return 'Shown in the feed: “$name”';
  }

  @override
  String scenarioTooLarge(String name) {
    return '$name: the amounts are too large to count';
  }

  @override
  String get scenarioChanges => 'Changes';

  @override
  String get scenarioAdd => 'Add a change';

  @override
  String get scenarioAddIt => 'Add the change';

  @override
  String get scenarioChangesMissing => 'Add a change.';

  @override
  String scenarioChangesFull(int count) {
    return 'A scenario has at most $count changes.';
  }

  @override
  String get scenarioDeleteChange => 'Delete the change';

  @override
  String get scenarioSaveShow => 'Save and show in the feed';

  @override
  String get scenarioSaved => 'The scenario is saved';

  @override
  String get scenarioLeaveWarning => 'The scenario may have been added already';

  @override
  String get scenarioGone => 'The scenario is not there any more';

  @override
  String get scenarioGoneText =>
      'It was deleted on another device, or something in it was.';

  @override
  String get scenarioSaveFirst => 'Save your changes first.';

  @override
  String get scenarioTurnOnFirst => 'Turn the scenario on first.';

  @override
  String get scenarioChangesLost => 'Your changes will not be saved';

  @override
  String get scenarioChangesLostText => 'The scenario stays as it was.';

  @override
  String get scenarioNotAdded => 'The scenario is not added yet.';

  @override
  String get scenarioNotApplicable => 'not applicable';

  @override
  String get scenarioItemGone => 'deleted from the plan';

  @override
  String scenarioIgnored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes are ignored',
      one: 'One change is ignored',
    );
    return '$_temp0';
  }

  @override
  String scenarioIgnoredText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'They are not counted in the feed and will not get into the plan.',
      one: 'It is not counted in the feed and will not get into the plan.',
    );
    return '$_temp0';
  }

  @override
  String get scenarioDelete => 'Delete the scenario';

  @override
  String get scenarioDeleteTitle => 'Delete the scenario?';

  @override
  String get scenarioDeleteText => 'The plan stays as it is';

  @override
  String get scenarioDeleted => 'The scenario is deleted';

  @override
  String get scenarioKind => 'What changes?';

  @override
  String get scenarioIncomeText => 'Another amount, rate or hours, or 0';

  @override
  String get scenarioNoIncome => 'No income';

  @override
  String get scenarioExpense => 'Extra expense';

  @override
  String get scenarioExpenseText => 'Once or in every period';

  @override
  String get scenarioContribution => 'Contribution';

  @override
  String get scenarioContributionText => 'To a savings pot or the cushion';

  @override
  String get scenarioItem => 'Something in the plan';

  @override
  String get scenarioItemText => 'A payment, an event, everyday spending';

  @override
  String scenarioInPlan(String amount) {
    return '$amount in the plan';
  }

  @override
  String get scenarioNoPots =>
      'There is no cushion in the plan, and no savings pot without a date.';

  @override
  String get scenarioNoItems =>
      'There are no payments, events or everyday spending in the plan.';

  @override
  String get scenarioWhat => 'What';

  @override
  String get scenarioWhatMissing => 'Choose what changes.';

  @override
  String get scenarioBecomes => 'Becomes';

  @override
  String get scenarioZero => '0 means without it.';

  @override
  String get scenarioApply => 'Apply scenario';

  @override
  String get scenarioApplyTitle => 'Apply scenario?';

  @override
  String get scenarioApplyText => 'The plan will change';

  @override
  String get scenarioApplyNothing => 'There is nothing to apply.';

  @override
  String get scenarioChanged => 'The scenario has changed, check the list';

  @override
  String get scenarioCheckFirst => 'Check the list first.';

  @override
  String get scenarioChecked => 'The list is right';

  @override
  String scenarioClosed(String what) {
    return '“$what” begins in a closed period. Change or delete it in the scenario.';
  }

  @override
  String get scenarioOpenChange => 'Open the change';

  @override
  String get scenarioClosedFirst => 'Change the scenario first.';

  @override
  String get scenarioApplying => 'Applying';

  @override
  String get scenarioApplied => 'The plan is changed, the scenario is off';

  @override
  String get scenarioKeep => 'Keep it as a scenario';

  @override
  String get scenarioIsOff => 'The scenario is off';

  @override
  String get scenarioIsOffText =>
      'It was applied or turned off on another device.';

  @override
  String get scenarioWith => 'with the scenario';

  @override
  String get scenarioTurnOff => 'Turn off';

  @override
  String scenarioTurnOffOf(String name) {
    return 'Turn off “$name”';
  }

  @override
  String scenarioChart(
    String name,
    String usual,
    String cautious,
    String date,
  ) {
    return '$name: usual $usual, cautious $cautious on $date.';
  }

  @override
  String get scenarioGoals => 'Goals with the scenario';

  @override
  String scenarioSame(String dates) {
    return 'no change: $dates';
  }
}
