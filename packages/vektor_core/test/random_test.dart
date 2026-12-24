import 'package:test/test.dart';
import 'package:vektor_core/src/random/testing.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  for (final (name, random) in <(String, RandomSource)>[
    ('SecureRandomSource', SecureRandomSource()),
    ('SeededRandomSource', SeededRandomSource(1)),
  ]) {
    test('$name gives bytes and UUIDs v4', () {
      final bytes = random.bytes(1000);
      expect(bytes, hasLength(1000));
      expect(bytes, everyElement(inInclusiveRange(0, 255)));
      expect(bytes.toSet().length, greaterThan(200));

      final ids = [for (var i = 0; i < 100; i++) random.uuid()];
      expect(ids.toSet(), hasLength(100));

      for (final id in ids) {
        expect(CommandId.parse(id).value, id);
        expect(DeviceId.parse(id).value, id);
      }
    });
  }

  test('SeededRandomSource repeats itself for the same seed', () {
    expect(SeededRandomSource(7).uuid(), SeededRandomSource(7).uuid());
    expect(SeededRandomSource(7).uuid(), isNot(SeededRandomSource(8).uuid()));
  });

  test('CommandId and DeviceId accept only a UUID v4 in lower case', () {
    for (final text in [
      '',
      '3F2504E0-4F89-41D3-9A0C-0305E82C3301',
      '3f2504e0-4f89-11d3-9a0c-0305e82c3301',
      '3f2504e0-4f89-41d3-7a0c-0305e82c3301',
      '3f2504e0-4f89-41d3-9a0c-0305e82c3301\n',
    ]) {
      expect(() => CommandId.parse(text), throwsFormatException, reason: text);
      expect(() => DeviceId.parse(text), throwsFormatException, reason: text);
    }
  });
}
