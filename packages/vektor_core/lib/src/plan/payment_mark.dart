/// Whether a mandatory payment of one date still counts (UC-4). All but
/// [unpaid] settle it.
enum PaymentMark {
  unpaid,
  paid,
  skipped,

  /// Paid from money that is not in the records.
  outside,
}
