import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// The names of secrets do not depend on the case.
final _key = RegExp('ANDROID_KEY', caseSensitive: false);
final _allSecrets = RegExp(
  r'secrets\s*\[|toJSON\(\s*secrets|"secrets":"inherit"',
  caseSensitive: false,
);

final _artifacts = RegExp('^actions/(download|upload)-artifact@');

void main() {
  final found = checkReleaseKey('.github/workflows');
  found.forEach(stderr.writeln);

  if (found.isNotEmpty) exitCode = 1;
}

/// The APK signing key is read only by the job `sign` of release.yml, which runs
/// no code of the project (T-I11).
List<String> checkReleaseKey(String directory) {
  final found = <String>[];

  for (final file in Directory(directory).listSync().whereType<File>()) {
    final name = p.basename(file.path);
    final workflow = loadYaml(file.readAsStringSync()) as YamlMap;
    final jobs = workflow['jobs'] as YamlMap;
    final parts = {
      '$name, outside the jobs': {...workflow}..remove('jobs'),
      for (final MapEntry(:key, :value) in jobs.entries) '$name, $key': value,
    };

    for (final MapEntry(key: place, value: part) in parts.entries) {
      final text = jsonEncode(part);
      if (_allSecrets.hasMatch(text)) found.add('$place: reads every secret');
      if (place == 'release.yml, sign') continue;

      if (_key.hasMatch(text)) found.add('$place: reads the signing key');
      if (part case {'environment': 'release' || {'name': 'release'}}) {
        found.add('$place: runs in the environment release');
      }
    }

    if (name != 'release.yml') continue;

    final steps = (jobs['sign'] as YamlMap)['steps'] as YamlList;
    for (final step in steps.cast<YamlMap>()) {
      final action = step['uses'] as String?;
      if (action != null && !_artifacts.hasMatch(action)) {
        found.add('$name, sign: uses $action');
      }
    }
  }

  return found;
}
