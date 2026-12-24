import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' show VektorApp;
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/no_storage.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_app/src/ui/start_error_screen.dart';
import 'package:vektor_core/vektor_core.dart';

/// A page for `tool/web_check`, not a part of the app. It shows the `text` of
/// its address, and without one whether the data of the last visit is there.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(VektorApp(home: await _page()));
}

Future<Widget> _page() async {
  try {
    final text = Uri.base.queryParameters['text'] ?? await _visit();

    return Scaffold(body: Text(text));
  } on NoStorage catch (error) {
    return StartErrorScreen(error: error);
  }
}

Future<String> _visit() async {
  final random = SecureRandomSource();
  final server = ServerUrl.parse('https://vektor.example.org');
  final prefs = await SessionPrefs.open(random);
  final db = await LocalDb.open(server, 'anna', const SystemClock());
  final outbox = await db.pending();
  final found =
      'token: ${prefs.token}, rev: ${db.rev}, unsent: ${outbox.length}';

  await prefs.saveSession(serverUrl: server, login: 'anna', token: 'test');
  await db.applyBatch(
    SyncBatch(rev: db.rev + 1, changes: const [], hasMore: false),
  );
  await db.enqueue(UpdateSettings(CommandId.random(random)));

  return found;
}
