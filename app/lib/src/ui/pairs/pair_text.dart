import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';
import '../../local/settings.dart';

/// The other one of the [pair].
String partnerText(AppLocalizations texts, Pair pair) =>
    pair.partner ?? texts.pairsDeletedAccount;

/// Whether a ledger in [currency] says which one that is: to a user with two of
/// them, and when it is not of this user any more.
bool showsLedgerCode(Settings settings, Currency currency) =>
    settings.hasSecondCurrency || currency != settings.primaryCurrency;

/// Which [module] hides a ledger.
String ledgerOffText(AppLocalizations texts, Module module) => texts.moduleOff(
  module == Module.secondCurrency ? texts.secondCurrency : texts.sharedExpenses,
);

/// A long [login] goes on in the next line after a dot or an @, not in the
/// middle of a word.
String breakableLogin(String login) =>
    login.replaceAllMapped(RegExp('[.@]'), (sign) => '${sign[0]}\u200B');

/// Why there is no pair with [login], whose ledger was to be in [currency]. Null:
/// the [error] is about something else. [isInvited]: the answer of this user was
/// refused. [hasChoice]: this user has another currency to ask in.
/// [isInList]: said where the invitation of the other one can be answered.
String? pairRefusalText(
  AppLocalizations texts,
  DomainError error,
  String login, {
  required Currency currency,
  required bool isInList,
  bool isInvited = false,
  bool hasChoice = false,
}) => switch (error.code) {
  DomainErrorCode.userNotFound => texts.pairsUserNotFound,
  DomainErrorCode.invitationRejected => switch (InvitationRefusal.values
      .asNameMap()[error.params['reason']]) {
    InvitationRefusal.self => texts.pairsSelf,
    InvitationRefusal.linked => texts.pairsLinked(login),
    InvitationRefusal.received =>
      isInList
          ? texts.pairsAlreadyInvitedHere(login)
          : texts.pairsAlreadyInvited(login),
    InvitationRefusal.currency =>
      isInvited
          ? texts.pairsOwnCurrency(currency.code, login)
          : hasChoice
          ? texts.pairsOtherCurrencyChoice(currency.code)
          : texts.pairsOtherCurrency(currency.code),
    InvitationRefusal.inviterCurrency => texts.pairsInviterCurrency(login),
    InvitationRefusal.changed => texts.pairsChanged,
    null => null,
  },
  _ => null,
};
