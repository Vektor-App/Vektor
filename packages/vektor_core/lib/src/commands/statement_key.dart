import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../time/local_date.dart';
import 'import_request.dart';

/// Which transaction of the bank a line is: the same one has the same key in
/// every statement (UC-18.1).
abstract final class StatementKey {
  /// [occurrence] is the place of the line, from 0, among the equal ones of its
  /// day in the same file. One with an id is known by it also when the bank has
  /// moved it, see [near].
  static String of(String accountId, ImportLine line, int occurrence) =>
      _of(accountId, line, occurrence, 0);

  /// The keys that [line] would have up to [days] earlier or later. Only one
  /// with an id has them. Further away it is another transaction: the id can be
  /// only the number of the line.
  static Iterable<String> near(String accountId, ImportLine line, int days) => [
    if (line.externalId != null)
      for (var i = -days; i <= days; i++) _of(accountId, line, 0, i),
  ];

  static String _of(
    String accountId,
    ImportLine line,
    int occurrence,
    int daysLater,
  ) => sha256
      .convert(
        utf8.encode(
          switch (line.externalId) {
            final id? => [
              'id',
              accountId,
              '${_epoch.daysUntil(line.occurredOn) + daysLater}',
              '${line.amount.minor}',
              id,
            ],
            null => [
              'line',
              accountId,
              '${line.occurredOn}',
              '${line.amount.minor}',
              _normalized(line.statementLine),
              '$occurrence',
            ],
          }.join('\n'),
        ),
      )
      .toString();

  /// The [lines] of one file without the ids that are there twice: such an id is
  /// not of one transaction. A purchase and its fee can have one, or a column
  /// says something else, such as the card.
  static List<ImportLine> withOwnIds(List<ImportLine> lines) {
    final counts = <String, int>{};

    for (final ImportLine(:externalId) in lines) {
      if (externalId != null) {
        counts[externalId] = (counts[externalId] ?? 0) + 1;
      }
    }

    return [
      for (final line in lines)
        (counts[line.externalId] ?? 0) > 1 ? line.withoutId() : line,
    ];
  }

  /// Those of the [lines] of one file, in their order, see [withOwnIds].
  static List<String> ofAll(String accountId, List<ImportLine> lines) {
    final keys = <int, String>{};
    final counts = <Object, int>{};

    for (final line in withOwnIds(
      lines,
    )..sort((a, b) => a.lineNo.compareTo(b.lineNo))) {
      final kind = (
        line.occurredOn,
        line.amount.minor,
        _normalized(line.statementLine),
      );
      final occurrence = counts[kind] ?? 0;
      counts[kind] = occurrence + 1;
      keys[line.lineNo] = of(accountId, line, occurrence);
    }

    return [for (final line in lines) keys[line.lineNo]!];
  }

  static final _epoch = LocalDate(1970, 1, 1);

  static String _normalized(String text) =>
      text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}
