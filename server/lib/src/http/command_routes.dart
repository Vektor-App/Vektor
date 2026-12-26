import 'dart:convert';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../commands/command_service.dart';
import '../limits.dart';
import 'json_request.dart';
import 'json_response.dart';

class CommandRoutes {
  CommandRoutes(this._commands);

  final CommandService _commands;

  Future<Response> execute(Request request, AuthContext auth) async {
    final body = await readBody(request);
    if (body.length > maxBodyBytes && !_isImport(body)) return Response(413);

    final command = CommandCodec.decode(parseJson(request, body));
    // The last of two types counts.
    if (body.length > maxBodyBytes && command is! ImportStatement) {
      return Response(413);
    }

    final result = await _commands.execute(auth, command);

    return jsonResponse(200, result.toJson());
  }

  Future<Response> previewImport(Request request, AuthContext auth) async {
    final statement = CommandCodec.decodeImport(await readJson(request));
    final preview = await _commands.previewImport(auth, statement);

    return jsonResponse(200, preview.toJson());
  }

  /// By the start of [body]: a large one is not parsed only to be refused. The
  /// type goes before the payload, as in [CommandCodec.encode].
  static bool _isImport(Uint8List body) =>
      _importStart.hasMatch(latin1.decode(Uint8List.sublistView(body, 0, 200)));

  static final _importStart = RegExp(
    r'^\s*\{\s*("id"\s*:\s*"[^"]*"\s*,\s*)?'
    r'"type"\s*:\s*"importStatement"\s*[,}]',
  );
}
