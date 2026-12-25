import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// The WebAssembly files of the web build are copies from the GitHub releases of
/// the locked packages. After an update of a package, download its file again and
/// set the version and the `sha256` digest shown on the page of the release.
///
/// pdfium is from an archive, `pdfium-wasm.tgz` with the digest 77db4ef8c9ab0ecef
/// 2af659fe7d407279a0ebacff4cfcc1b3cc28160be2abfbd: the build of PDFium that
/// `pdfium_dart` names in `lib/src/pdfium_archive_integrity.dart`. Take also the
/// licenses from it, for `assets/licenses/pdfium.txt`.
const _files = [
  (
    // https://github.com/simolus3/drift/releases/tag/drift-2.36.0
    file: 'web/drift_worker.js',
    package: 'drift',
    version: '2.36.0',
    sha256: 'cebb509de894b51b0d3afb424a4c7576de42f0b0929a2f9fa83711fc029ff46d',
  ),
  (
    // https://github.com/simolus3/sqlite3.dart/releases/tag/sqlite3-3.9.3
    file: 'web/sqlite3.wasm',
    package: 'sqlite3',
    version: '3.9.3',
    sha256: 'e7451780e78c56ff864fe9317a0fbcd6aeb2e8de3beba7f5efd963202f7ec3d9',
  ),
  (
    // https://github.com/bblanchon/pdfium-binaries/releases/tag/chromium/8125
    file: 'web/pdfium.js',
    package: 'pdfium_dart',
    version: '0.4.4',
    sha256: '9bdac90c5714c50187d5a96ce04b2dd9b01c5a8e6ded68978536ee3820f6e218',
  ),
  (
    file: 'web/pdfium.wasm',
    package: 'pdfium_dart',
    version: '0.4.4',
    sha256: 'e192a1af355b2c8af4f25783aac0fadc14c0471e310100ed96ff73f903b06c10',
  ),
];

void main() {
  final lock = loadYaml(File('../pubspec.lock').readAsStringSync()) as YamlMap;
  final packages = lock['packages'] as YamlMap;

  for (final (:file, :package, :version, sha256: digest) in _files) {
    test('$file is from $package $version', () {
      expect((packages[package] as YamlMap)['version'], version);
      expect('${sha256.convert(File(file).readAsBytesSync())}', digest);
    });
  }
}
