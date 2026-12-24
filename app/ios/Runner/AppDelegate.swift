import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    excludeDataFromBackup()

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// The local database (lib/src/local/open_native.dart) and the plain
  /// preferences: with them a phone restored from the backup would have the
  /// device id of the old one. The mark covers every file in a directory, also
  /// the ones created later.
  private func excludeDataFromBackup() {
    do {
      let files = FileManager.default
      let library = try files.url(
        for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: true)

      for name in ["Application Support", "Preferences"] {
        var directory = library.appendingPathComponent(name, isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
      }
    } catch {
      NSLog("The data is not excluded from backups: \(error)")
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
