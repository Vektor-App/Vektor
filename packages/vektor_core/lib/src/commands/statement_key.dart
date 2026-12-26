import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'import_request.dart';

/// Which transaction of the bank a line is: the same one has the same key in
/// every statement (UC-18.1).
abstract final class StatementKey {
  /// [occurrence] is the place of the line, from 0, among the equal ones of its
  /// day in the same file.
  static String of(String accountId, ImportLine line, int occurrence) => sha256
      .convert(
        utf8.encode(
          switch (line.externalId) {
            final id? => ['id', accountId, id],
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

  /// Those of the [lines] of one file, in their order.
  static List<String> ofAll(String accountId, List<ImportLine> lines) {
    final keys = <int, String>{};
    final counts = <Object, int>{};

    for (final line
        in lines.toList()..sort((a, b) => a.lineNo.compareTo(b.lineNo))) {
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

  static String _normalized(String text) =>
      text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}
