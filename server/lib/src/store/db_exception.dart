/// An error of PostgreSQL or of the connection to it, without its message and
/// detail: they can contain user data.
class DbException implements Exception {
  DbException(this.code);

  /// SQLSTATE. Null if PostgreSQL did not report the error itself.
  final String? code;

  @override
  String toString() => 'DbException $code';
}
