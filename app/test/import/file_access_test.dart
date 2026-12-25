import 'package:vektor_app/testing.dart';

import 'file_access_contract.dart';

void main() => fileAccessContract(() {
  final files = FakeFileAccess();

  return (files, _User(files));
});

class _User implements FileUser {
  const _User(this._files);

  final FakeFileAccess _files;

  @override
  void choose(String name, List<int> bytes) =>
      _files.next = (name: name, bytes: bytes);

  @override
  void cancel() => _files.isCancelling = true;

  @override
  List<int>? savedAs(String name) => _files.saved[name];
}
