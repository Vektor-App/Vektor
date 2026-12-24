import '../json_reader.dart';
import 'item_ref.dart';

enum ClosingMarkKind { outside, skipped, carried }

/// What the user says about an open item when the period closes (UC-9.2).
class ClosingMark {
  const ClosingMark(this.item, this.mark);

  factory ClosingMark.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('closingMark'),
  ]) => readObject(
    json,
    at,
    (fields) => ClosingMark(
      fields.required('item', ItemRef.fromJson),
      fields.required('mark', readEnum(ClosingMarkKind.values)),
    ),
  );

  final ItemRef item;
  final ClosingMarkKind mark;

  Map<String, Object?> toJson() => {'item': item.toJson(), 'mark': mark.name};
}
