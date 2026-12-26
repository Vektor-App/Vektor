import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// Storage of its own for a test: it never touches the settings, the keyring and
/// the data of the person who runs it.
class TestStorage {
  TestStorage() : directory = Directory.systemTemp.createTempSync('vektor') {
    PathProviderPlatform.instance = _SupportDirectory(directory.path);
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      keyring,
    );
    SharedPreferencesAsyncPlatform.instance = _Preferences({
      'deviceId': deviceId,
    }, () => beforeOpened?.call());
    // A test opens the same data again, as after a restart.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  /// Of this installation of the app.
  final deviceId = 'c56a4180-65aa-42ec-a945-5fd21dec0538';

  /// Holds the databases.
  final Directory directory;
  final keyring = <String, String>{};

  /// Runs before `SessionPrefs` has read the last of its values.
  Future<void> Function()? beforeOpened;

  /// Without a writable directory nothing can be changed or deleted.
  Future<void> setWritable({required bool isWritable}) =>
      Process.run('chmod', [isWritable ? '755' : '555', directory.path]);

  /// As on Linux without a secret service.
  void removeKeyring() => FlutterSecureStoragePlatform.instance = _NoKeyring();

  Iterable<File> get databases => directory.listSync().whereType<File>();

  void delete() => directory.deleteSync(recursive: true);
}

base class _Preferences extends InMemorySharedPreferencesAsync {
  _Preferences(super.data, this._beforeOpened) : super.withData();

  final Future<void>? Function() _beforeOpened;

  @override
  Future<bool?> getBool(String key, SharedPreferencesOptions options) async {
    await _beforeOpened();

    return super.getBool(key, options);
  }
}

class _NoKeyring extends TestFlutterSecureStoragePlatform {
  _NoKeyring() : super({});

  Never _refuse() => throw PlatformException(code: 'Libsecret error');

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async => _refuse();

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async => _refuse();

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async => _refuse();
}

class _SupportDirectory extends PathProviderPlatform {
  _SupportDirectory(this._path);

  final String _path;

  @override
  Future<String?> getApplicationSupportPath() async => _path;
}
