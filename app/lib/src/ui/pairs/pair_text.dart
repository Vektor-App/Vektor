import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';

/// The other one of the [pair].
String partnerText(AppLocalizations texts, Pair pair) =>
    pair.partner ?? texts.pairsDeletedAccount;

/// A long [login] goes on in the next line after a dot or an @, not in the
/// middle of a word.
String breakableLogin(String login) =>
    login.replaceAllMapped(RegExp('[.@]'), (sign) => '${sign[0]}\u200B');

/// Why there is no pair with [login]. Null: the [error] is about something else.
/// [isInList]: said where the invitation of the other one can be answered.
String? pairRefusalText(
  AppLocalizations texts,
  DomainError error,
  String login, {
  required bool isInList,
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
    InvitationRefusal.currency => texts.pairsOtherCurrency,
    InvitationRefusal.inviterCurrency => texts.pairsInviterCurrency(login),
    InvitationRefusal.changed => texts.pairsChanged,
    null => null,
  },
  _ => null,
};
