import '../json_reader.dart';
import '../time/local_date.dart';

/// One plan item in one period.
class ItemRef {
  const ItemRef(this.itemId, [this.occurrence]);

  factory ItemRef.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('item'),
  ]) => readObject(
    json,
    at,
    (fields) => ItemRef(
      fields.required('itemId', readUuid),
      fields.optional('occurrence', readDate),
    ),
  );

  final String itemId;

  /// Set only for payments and events (D-14).
  final LocalDate? occurrence;

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'occurrence': ?occurrence?.toString(),
  };

  @override
  bool operator ==(Object other) =>
      other is ItemRef &&
      other.itemId == itemId &&
      other.occurrence == occurrence;

  @override
  int get hashCode => Object.hash(itemId, occurrence);
}
