import 'package:vektor_core/vektor_core.dart';

/// A row of `accounts` in the replica.
class Account {
  const Account({
    required this.id,
    required this.name,
    required this.type,
    required this.isPrimary,
    required this.isArchived,
    this.archivedAt,
  });

  /// Throws a [FormatException] if the row cannot be read.
  factory Account.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': final String id,
      'name': final String name,
      'type': final String type,
      'status': 'active' || 'archived',
    }
        when AccountType.values.any((value) => value.name == type) =>
      Account(
        id: id,
        name: name,
        type: AccountType.values.byName(type),
        isPrimary: json['currency_role'] == CurrencyRole.primary.name,
        isArchived: json['status'] == 'archived',
        archivedAt: switch (json['archived_at']) {
          final String at => DateTime.parse(at),
          _ => null,
        },
      ),
    _ => throw const FormatException('Not an account'),
  };

  final String id;
  final String name;
  final AccountType type;

  /// In the primary currency.
  final bool isPrimary;
  final bool isArchived;

  /// Null while it is not.
  final DateTime? archivedAt;
}
