import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

// The web build is served by the server itself.
const _serverUrl = kIsWeb
    ? ''
    : String.fromEnvironment(
        'VEKTOR_SERVER_URL',
        defaultValue: 'http://localhost:8080',
      );

void main() {
  runApp(VektorApp(isServerUp: _checkHealth()));
}

Future<bool> _checkHealth() async {
  final response = await http.get(Uri.parse('$_serverUrl/health'));

  return response.statusCode == 200;
}

class VektorApp extends StatelessWidget {
  const VektorApp({required this.isServerUp, super.key});

  final Future<bool> isServerUp;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: FutureBuilder(
          future: isServerUp,
          builder: (context, snapshot) => Text(switch (snapshot) {
            AsyncSnapshot(connectionState: ConnectionState.waiting) =>
              'connecting',
            AsyncSnapshot(data: true) => 'server is up',
            _ => 'server is down',
          }),
        ),
      ),
    ),
  );
}
