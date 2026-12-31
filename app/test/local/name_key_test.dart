import 'package:test/test.dart';
import 'package:vektor_app/src/local/name_key.dart';

void main() {
  test('names are in the order of the Ukrainian alphabet', () {
    const names = [
      'Card',
      'вареники',
      "В'язання",
      'вʼялка',
      'гараж',
      'гривня',
      'Ґанок',
      'дах',
      'еспресо',
      'Євро',
      'жито',
      'ирій',
      'іграшки',
      'Їжа',
      'йогурт',
      'яблука',
    ];

    expect(
      names.reversed.toList()..sort((a, b) => nameKey(a).compareTo(nameKey(b))),
      names,
    );
  });
}
