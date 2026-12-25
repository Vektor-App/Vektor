import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/file_access.dart';

/// The dialogs of the system and whoever answers them.
abstract interface class FileUser {
  void choose(String name, List<int> bytes);

  /// Closes the next dialog without a file or a place.
  void cancel();

  /// Null when nothing was saved with this name.
  List<int>? savedAs(String name);
}

/// What every [FileAccess] does. [open] is called for each test.
void fileAccessContract((FileAccess, FileUser) Function() open) {
  final content = utf8.encode('{"a": "ż"}');

  test('a chosen file has its name and its content', () async {
    final (files, user) = open();
    user.choose('bank.json', content);

    final file = await files.pick(['json']);

    expect(file!.name, 'bank.json');
    expect(await file.read(maxBytes: content.length), content);
  });

  test('a file that is too large is not read', () async {
    final (files, user) = open();
    user.choose('bank.json', content);

    final file = await files.pick(['json']);

    await expectLater(
      file!.read(maxBytes: content.length - 1),
      throwsA(isA<FileTooLarge>()),
    );
  });

  test('no file is chosen', () async {
    final (files, user) = open();
    user
      ..choose('bank.json', content)
      ..cancel();

    expect(await files.pick(['json']), isNull);
  });

  test('all parts of a file are saved', () async {
    final (files, user) = open();

    final isSaved = await files.save(
      'bank.json',
      Stream.fromIterable([content.sublist(0, 3), content.sublist(3)]),
    );

    expect(isSaved, isTrue);
    expect(user.savedAs('bank.json'), content);
  });

  test('no place is chosen', () async {
    final (files, user) = open();
    user.cancel();

    expect(await files.save('bank.json', Stream.value(content)), isFalse);
    expect(user.savedAs('bank.json'), isNull);
  });
}
