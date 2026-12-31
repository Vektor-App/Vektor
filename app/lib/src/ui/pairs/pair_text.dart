import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';

/// The other one of the [pair].
String partnerText(AppLocalizations texts, Pair pair) =>
    pair.partner ?? texts.pairsDeletedAccount;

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
    null => null,
  },
  _ => null,
};
