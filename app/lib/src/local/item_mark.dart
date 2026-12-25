import 'package:vektor_core/vektor_core.dart';

enum ItemMarkKind { paid, skipped, outside, carried, notMarked }

/// A row of `item_marks` in the replica: what became of a payment or an event.
typedef ItemMark = ({
  ItemRef item,

  /// Null: that of the item is not open yet.
  String? periodId,
  ItemMarkKind kind,

  /// The period that the item was carried over to.
  String? carriedTo,
});

/// Throws an [Exception] if the row cannot be read.
ItemMark readItemMark(Map<String, Object?> json) => switch (json) {
  {
    'item_id': final String itemId,
    'occurrence': final String occurrence,
    'period_id': final String? periodId,
    'mark': final String mark,
    'carried_to': final String? carriedTo,
  } =>
    (
      item: ItemRef(itemId, LocalDate.parse(occurrence)),
      periodId: periodId,
      kind: switch (mark) {
        'paid' => ItemMarkKind.paid,
        'skipped' => ItemMarkKind.skipped,
        'outside' => ItemMarkKind.outside,
        'carried' => ItemMarkKind.carried,
        'not_marked' => ItemMarkKind.notMarked,
        _ => throw const FormatException('A mark of a newer version'),
      },
      carriedTo: carriedTo,
    ),
  _ => throw const FormatException('Not a mark'),
};
