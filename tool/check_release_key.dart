import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// The names of secrets do not depend on the case.
final _key = RegExp('ANDROID_KEY', caseSensitive: false);

/// Not `secrets.NAME`: `secrets.*`, `secrets[…]`, `toJSON(secrets)`, `inherit`.
final _allSecrets = RegExp(r'\bsecrets\b(?!\.[a-z_])', caseSensitive: false);
const _signSteps = [
  'actions/download-artifact',
  'Merged manifest',
  'Sign',
  'actions/upload-artifact',
];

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
      if (_mayBeRelease(part)) {
        found.add('$place: may run in the environment release');
      }
    }

    if (name != 'release.yml') continue;

    final steps = [
      for (final step in (jobs['sign'] as YamlMap)['steps'] as YamlList)
        '${(step as YamlMap)['uses'] ?? step['name']}'.split('@').first,
    ];
    if (steps.join('\n') != _signSteps.join('\n')) {
      found.add('$name, sign: has the steps ${steps.join(', ')}');
    }
  }

  return found;
}

/// The case does not matter to GitHub, and an expression can give any name.
bool _mayBeRelease(Object? job) {
  final environment = job is Map ? job['environment'] : null;
  final name = '${environment is Map ? environment['name'] : environment}';

  return name.toLowerCase() == 'release' || name.contains(r'${{');
}
