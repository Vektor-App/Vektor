/// For the order of names. Unicode has these Ukrainian letters after `я`, and
/// an apostrophe does not count.
String nameKey(String name) => name.toLowerCase().replaceAllMapped(
  RegExp("[ґєіїʼ'’]"),
  (letter) => switch (letter[0]) {
    'ґ' => 'г\uffff',
    'є' => 'е\uffff',
    'і' => 'и\uffff',
    'ї' => 'и\uffff\uffff',
    _ => '',
  },
);
