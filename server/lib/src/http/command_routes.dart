import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../commands/command_service.dart';
import 'json_request.dart';
import 'json_response.dart';

class CommandRoutes {
  CommandRoutes(this._commands);

  final CommandService _commands;

  Future<Response> execute(Request request, AuthContext auth) async {
    final command = CommandCodec.decode(await readJson(request));
    final result = await _commands.execute(auth, command);

    return jsonResponse(200, result.toJson());
  }
}
