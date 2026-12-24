final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

/// Returns [text] if it is a UUID v4 in lower case.
String parseUuid(String text) =>
    _uuidV4.hasMatch(text) ? text : throw const FormatException('Not a UUID');
