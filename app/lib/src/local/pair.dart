import 'package:vektor_core/vektor_core.dart';

/// Two users who keep shared expenses together (UC-22). A row of `pairs` in the
/// replica.
class Pair {
  const Pair({
    required this.id,
    required this.partner,
    required this.status,
    required this.isInviter,
    required this.invitedAt,
    required this.currency,
    required this.defaultShares,
  });

  final String id;

  /// The login of the other one. Null after the deletion of that account.
  final String? partner;
  final PairStatus status;

  /// This user has invited the other one.
  final bool isInviter;
  final DateTime invitedAt;

  /// Of every amount in their ledger.
  final Currency currency;

  /// Of a new shared expense, as this user sees them. Never amounts.
  final ShareSpec defaultShares;

  /// The invitation waits for the answer of this user.
  bool get isReceived => status == PairStatus.invited && !isInviter;

  /// They have a ledger, also one that can only be read.
  bool get isLinked =>
      status == PairStatus.active || status == PairStatus.broken;

  /// This user has asked, and there is no ledger yet.
  bool get isSent => isInviter && !isLinked;
}

/// Throws an [Exception] if the row cannot be read.
Pair readPair(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'partner': final String? partner,
    'status': final String status,
    'is_inviter': final bool isInviter,
    'invited_at': final String invitedAt,
    'currency': final currency,
    'default_shares': final defaultShares,
  } =>
    Pair(
      id: id,
      partner: partner,
      status: PairStatus.values.firstWhere(
        (value) => value.name == status,
        orElse: () =>
            throw const FormatException('A status of a newer version'),
      ),
      isInviter: isInviter,
      invitedAt: DateTime.parse(invitedAt),
      // A server before the currencies of the ledgers does not say that of an
      // invitation, and takes no answer of this app.
      currency:
          currencies[currency] ??
          (throw const FormatException('Not a known currency')),
      defaultShares: ShareSpec.fromJson(defaultShares),
    ),
  _ => throw const FormatException('Not a pair'),
};
