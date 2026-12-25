import 'dart:convert';
import 'dart:io';

import 'package:vektor_app/testing.dart';

import '../../test/capture/notification_channel_contract.dart';

/// Asks `TestPhone` of the Android tests, which runs beside this one.
Future<String> ask(String command) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, 47613);
  socket.writeln(command);
  final answer = await utf8.decodeStream(socket);
  socket.destroy();
  if (!answer.startsWith('ok ')) throw StateError('$command: $answer');

  return answer.substring(3).trim();
}

/// The notifications are real ones of the shell.
class AndroidPhone implements Phone {
  @override
  final channel = NotificationChannel();

  @override
  String get package => 'com.android.shell';

  @override
  Future<void> post(
    String tag, {
    required String title,
    required String text,
  }) => ask('post $tag $title $text');

  @override
  Future<void> setAccess({required bool isGranted}) => ask('access $isGranted');

  @override
  Future<void> settle() => ask('settle');
}
