import '../random/random_source.dart';
import '../uuid.dart';

/// Given by the client; a command with a known id is not applied again (D-4).
extension type const CommandId._(String value) {
  CommandId.random(RandomSource random) : value = random.uuid();

  CommandId.parse(String text) : value = parseUuid(text);
}
