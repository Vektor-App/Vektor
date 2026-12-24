/// A calendar date without a time and a time zone.
class LocalDate implements Comparable<LocalDate> {
  LocalDate(this.year, this.month, this.day) {
    final date = DateTime.utc(year, month, day);

    if (year < 1 || year > 9999 || date.month != month || date.day != day) {
      throw FormatException('No such date', '$year-$month-$day');
    }
  }

  /// Reads `YYYY-MM-DD`.
  factory LocalDate.parse(String text) {
    if (!_pattern.hasMatch(text)) throw const FormatException('Not a date');

    final [year, month, day] = text.split('-').map(int.parse).toList();

    return LocalDate(year, month, day);
  }

  static final _pattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final int year;
  final int month;
  final int day;

  /// The number of days from this date to [other], negative if it is earlier.
  int daysUntil(LocalDate other) => DateTime.utc(
    other.year,
    other.month,
    other.day,
  ).difference(DateTime.utc(year, month, day)).inDays;

  @override
  int compareTo(LocalDate other) => _ordinal.compareTo(other._ordinal);

  @override
  bool operator ==(Object other) =>
      other is LocalDate && other._ordinal == _ordinal;

  @override
  int get hashCode => _ordinal;

  /// `YYYY-MM-DD`.
  @override
  String toString() =>
      '${'$year'.padLeft(4, '0')}-${'$month'.padLeft(2, '0')}-'
      '${'$day'.padLeft(2, '0')}';

  int get _ordinal => (year * 100 + month) * 100 + day;
}
