import 'random/random_source.dart';
import 'uuid.dart';

/// Identifies an installation of the app.
extension type const DeviceId._(String value) {
  DeviceId.random(RandomSource random) : value = random.uuid();

  DeviceId.parse(String text) : value = parseUuid(text);
}
