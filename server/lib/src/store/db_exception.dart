/// An error reported by PostgreSQL, without its message and detail: they can
/// contain user data.
class DbException implements Exception {
  DbException(this.code);

  /// SQLSTATE.
  final String? code;

  @override
  String toString() => 'DbException $code';
}
