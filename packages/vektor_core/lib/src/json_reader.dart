import 'errors/domain_error.dart';
import 'limits.dart';
import 'money/currency.dart';
import 'money/money.dart';
import 'time/local_date.dart';
import 'uuid.dart';

/// Where a value is in the JSON, and how to treat an unknown field below it.
class JsonPlace {
  const JsonPlace(this.path, {this.strict = false});

  final String path;

  /// True in a command: an unknown field is an error. Stored data may come from
  /// a newer version, there it is skipped.
  final bool strict;

  JsonPlace field(String name) =>
      JsonPlace(path.isEmpty ? name : '$path.$name', strict: strict);

  JsonPlace item(int index) => JsonPlace('$path[$index]', strict: strict);

  DomainError invalid() => DomainError.invalidPayload(path);
}

/// Reads the value found at a place. A wrong value throws `invalidPayload` with
/// its path.
typedef JsonRead<T> = T Function(Object? json, JsonPlace at);

/// The fields of one JSON object.
class JsonFields {
  JsonFields._(this._json, this._at);

  final Map<String, Object?> _json;
  final JsonPlace _at;
  final _known = <String>{};

  T required<T>(String name, JsonRead<T> read) {
    _known.add(name);

    return read(_json[name], _at.field(name));
  }

  /// A field that is absent or null gives null.
  T? optional<T>(String name, JsonRead<T> read) {
    _known.add(name);
    final value = _json[name];

    return value == null ? null : read(value, _at.field(name));
  }

  DomainError invalid(String name) => _at.field(name).invalid();
}

T readObject<T>(
  Object? json,
  JsonPlace at,
  T Function(JsonFields fields) build,
) {
  if (json is! Map<String, Object?>) throw at.invalid();

  final fields = JsonFields._(json, at);
  final value = build(fields);

  if (at.strict) {
    for (final name in json.keys) {
      if (!fields._known.contains(name)) throw fields.invalid(name);
    }
  }

  return value;
}

JsonRead<List<T>> readList<T>(JsonRead<T> read, {int min = 0, int? max}) =>
    (json, at) {
      if (json is! List<Object?> ||
          json.length < min ||
          (max != null && json.length > max)) {
        throw at.invalid();
      }

      return [for (final (i, item) in json.indexed) read(item, at.item(i))];
    };

/// Skips the items that this version cannot read: a newer server may have added
/// a type.
JsonRead<List<T>> readKnown<T extends Object>(JsonRead<T> read) =>
    (json, at) => readList<T?>((item, at) {
      try {
        return read(item, at);
      } on DomainError {
        return null;
      }
    })(json, at).nonNulls.toList();

JsonRead<T> readEnum<T extends Enum>(List<T> values) =>
    (json, at) =>
        values.where((value) => value.name == json).firstOrNull ??
        (throw at.invalid());

/// Reads a string with [parse], which throws a [FormatException] if it is wrong.
JsonRead<T> readParsed<T>(T Function(String text) parse) => (json, at) {
  try {
    return parse(readString(json, at));
  } on FormatException {
    throw at.invalid();
  }
};

final readUuid = readParsed(parseUuid);
final readDate = readParsed(LocalDate.parse);
final readMoment = readParsed((text) => DateTime.parse(text).toUtc());

String readString(Object? json, JsonPlace at) =>
    json is String ? json : throw at.invalid();

int readInt(Object? json, JsonPlace at) =>
    json is int ? json : throw at.invalid();

Map<String, Object?> readJsonObject(Object? json, JsonPlace at) =>
    json is Map<String, Object?> ? json : throw at.invalid();

bool readBool(Object? json, JsonPlace at) =>
    json is bool ? json : throw at.invalid();

String readName(Object? json, JsonPlace at) {
  final text = readString(json, at);

  return isName(text) ? text : throw at.invalid();
}

String readReason(Object? json, JsonPlace at) {
  final text = readString(json, at);

  return _isText(text, maxReasonLength) ? text : throw at.invalid();
}

String readStatementLine(Object? json, JsonPlace at) {
  final text = readString(json, at);

  return _isText(text, maxStatementLineLength) ? text : throw at.invalid();
}

Currency readCurrency(Object? json, JsonPlace at) =>
    currencies[json] ?? (throw at.invalid());

Money readMoney(Object? json, JsonPlace at) => readObject(json, at, (fields) {
  final minor = fields.required('minor', readInt);
  if (minor < -maxAmountMinor || minor > maxAmountMinor) {
    throw fields.invalid('minor');
  }

  return Money(minor, fields.required('currency', readCurrency));
});

/// A computed sum. It can be above the limit of a single amount.
Money readTotal(Object? json, JsonPlace at) => readObject(
  json,
  at,
  (fields) => Money(
    fields.required('minor', readInt),
    fields.required('currency', readCurrency),
  ),
);

/// Zero or more.
Money readAmount(Object? json, JsonPlace at) {
  final money = readMoney(json, at);

  return money.isNegative ? throw at.invalid() : money;
}

/// More than zero.
Money readPositiveAmount(Object? json, JsonPlace at) {
  final money = readAmount(json, at);

  return money.minor == 0 ? throw at.invalid() : money;
}

bool isName(String text) =>
    text.trim().isNotEmpty && _isText(text, maxNameLength);

// PostgreSQL does not store the character 0 in a text.
bool _isText(String text, int maxLength) =>
    text.length <= maxLength && !text.contains('\u0000');
