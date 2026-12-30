import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' show VektorApp;
import 'package:vektor_app/src/import/file_access.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/no_storage.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart'
    if (dart.library.js_interop) 'package:vektor_app/src/parse/worker_parse_runner.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_app/src/parse/template_preview.dart';
import 'package:vektor_app/src/ui/start_error_screen.dart';
import 'package:vektor_core/vektor_core.dart';

/// A page for `tool/web_check`, not a part of the app. It shows the `text` of
/// its address, copies a file with `files`, and without them says whether the
/// data of the last visit is there.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(VektorApp(home: await _page()));
}

Future<Widget> _page() async {
  if (Uri.base.queryParameters.containsKey('files')) return const _FilesPage();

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

  await prefs.saveSession(
    serverUrl: server,
    userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
    login: 'anna',
    token: 'test',
  );
  await db.applyBatch(
    SyncBatch(rev: db.rev + 1, changes: const [], hasMore: false),
  );
  await db.enqueue(UpdateSettings(CommandId.random(random)));

  return found;
}

/// Reads a text as the notification of a bank, and saves it.
class _FilesPage extends StatefulWidget {
  const _FilesPage();

  @override
  State<_FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<_FilesPage> {
  var _result = 'No file';

  Future<void> _handleOpen() async {
    const files = PlatformFileAccess();
    final file = await files.pick(const ['json']);
    if (file == null) return;

    final bytes = await file.read(maxBytes: 100);
    final text = utf8.decode(bytes);
    final template = TemplateDraft.fromText(text, package: 'com.bank');
    final previews = await previewSamples(
      openParseRunner(),
      template,
      [text],
      [currencies['EUR']!],
    );
    await files.save('copy.json', Stream.value(bytes));
    if (!mounted) return;

    setState(() => _result = 'Amount: ${previews.single.parsed?.amount.minor}');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        FilledButton(onPressed: _handleOpen, child: const Text('Open')),
        Text(_result),
      ],
    ),
  );
}
