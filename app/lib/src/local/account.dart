import 'package:vektor_core/vektor_core.dart';

/// A row of `accounts` in the replica.
class Account {
  const Account({
    required this.id,
    required this.name,
    required this.type,
    required this.isArchived,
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
        isArchived: json['status'] == 'archived',
      ),
    _ => throw const FormatException('Not an account'),
  };

  final String id;
  final String name;
  final AccountType type;
  final bool isArchived;
}
