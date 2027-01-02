import '../commands/command.dart';

/// The name of a value is its code on the wire.
enum DomainErrorCode {
  wrongCredentials,
  loginLocked,
  passwordChangeRequired,
  wrongPassword,
  weakPassword,
  notFound,
  reasonRequired,
  closedPeriodsNotRewritten,
  cautiousAboveUsual,
  futureDate,
  zeroAmount,
  goalDateInPast,
  needsSavingsAccount,
  undoUnavailable,
  accountHasTransactions,
  accountHasSavings,
  itemNotDeletable,
  moveToRequired,
  alreadyReviewed,
  invalidPayload,
  loginBusy,
  temporaryPasswordExpired,
  sessionExpired,
  sessionTerminated,
  counterpartyHasBalance,
  counterpartyHasRecords,
  payoutLinked,
  exchangeNeedsBothAmounts,
  splitMismatch,
  sharesMismatch,
  userNotFound,
  invitationRejected,
  pairBroken,
  moduleDisabled,
  secondCurrencyModuleOff,
  templateInvalid,
  fileAlreadyImported,
  accountInUse,
  balanceNotZero,
  savingsUsed,
  accountArchived,

  // Only on the client.
  connectionNeeded,
  serverUnavailable,
  serverTooOld,
  signatureInvalid,
  couldNotReadFile,
  fileTooLarge,
}

/// Why there is no pair with the other user.
enum InvitationRefusal {
  self,
  linked,

  /// The other one has invited the user: the invitation waits for an answer.
  received,

  /// The one who is invited does not have that of the ledger.
  currency,

  /// The one who has invited does not have it any more.
  inviterCurrency,

  /// The ledger is in another currency than the one that was answered.
  changed,
}

class DomainError implements Exception {
  const DomainError(this.code, [this.params = const {}]);

  /// [field] is the path of the wrong value, for example `payload.name`.
  DomainError.invalidPayload(String field)
    : this(DomainErrorCode.invalidPayload, {'field': field});

  DomainError.moduleDisabled(Module module)
    : this(DomainErrorCode.moduleDisabled, {'module': module.name});

  DomainError.invitationRejected(InvitationRefusal reason)
    : this(DomainErrorCode.invitationRejected, {'reason': reason.name});

  final DomainErrorCode code;
  final Map<String, Object?> params;

  // Without params: they can hold user data, and errors are logged.
  @override
  String toString() => 'DomainError ${code.name}';
}

/// A wrong field of a form or a payload.
class FieldError {
  const FieldError(this.field, [this.code = DomainErrorCode.invalidPayload]);

  final String field;
  final DomainErrorCode code;

  @override
  String toString() => '$field: ${code.name}';
}
