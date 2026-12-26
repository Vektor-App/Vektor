import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vektor_app/src/capture/capture.dart';
import 'package:vektor_app/src/capture/capture_port.dart';
import 'package:vektor_app/src/capture/notification_ingest.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/open_native.dart' as native;
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'test_storage.dart';

const _server = String.fromEnvironment('VEKTOR_SERVER_URL');
const _seed = String.fromEnvironment('VEKTOR_SEED_URL');
const _password = '10 letters';

const bank = 'com.example.bank';
const purchase = 'Purchase 23.60 EUR at Grocery Store. Available 976.40 EUR';
final eur = currencies['EUR']!;

/// A request as the server has got it.
class SentRequest {
  SentRequest(http.BaseRequest request)
    : method = request.method,
      url = request.url,
      headers = {...request.headers},
      body = (request as http.Request).body;

  SentRequest._(this.method, this.url, this.headers, this.body);

  /// A `recordNotification` without the one part of a text that is sent.
  factory SentRequest.withoutMerchant(SentRequest request) {
    final body = jsonDecode(request.body) as Map<String, Object?>;
    final payload = body['payload']! as Map<String, Object?>;
    (payload['parsed']! as Map<String, Object?>).remove('merchant');

    return SentRequest._(
      request.method,
      request.url,
      request.headers,
      jsonEncode(body),
    );
  }

  final String method;
  final Uri url;
  final Map<String, String> headers;
  final String body;

  @override
  String toString() => '$method $url\n$headers\n$body';
}

/// The way of the phone to the server. It can be cut, and keeps what has gone.
class RecordingClient extends http.BaseClient {
  final _client = http.Client();
  var isOnline = true;

  final sent = <SentRequest>[];

  /// The server gets a request of these, but its answer does not come.
  bool Function(http.BaseRequest request)? losesAnswer;

  /// Runs before each request goes out.
  Future<void> Function(http.BaseRequest request)? before;

  List<Map<String, Object?>> get commands => [
    for (final request in sent)
      if (request.method == 'POST' && request.url.path == '/v1/commands')
        jsonDecode(request.body) as Map<String, Object?>,
  ];

  List<Map<String, Object?>> get notifications => [
    for (final command in commands)
      if (command['type'] == 'recordNotification')
        command['payload']! as Map<String, Object?>,
  ];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!isOnline) throw http.ClientException('offline');

    await before?.call(request);
    sent.add(SentRequest(request));
    final answer = await _client.send(request);
    if (losesAnswer?.call(request) ?? false) {
      await answer.stream.drain<void>();
      throw http.ClientException('lost');
    }

    return answer;
  }

  @override
  void close() => _client.close();
}

/// The real one, which a test can hold.
class HeldParseRunner implements ParseRunner {
  Future<void> Function()? before;

  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) async {
    await before?.call();

    return const IsolateParseRunner().run(task, timeout, onStart: onStart);
  }
}

/// A phone of a user of the real server that reads the app [bank]. The capture
/// runs next to the app, here in the same isolate.
class CaptureHarness {
  CaptureHarness._();

  static const server = _server;
  static const password = _password;

  /// 1000.00 is on the card, 200.00 is a large expense.
  static Future<CaptureHarness> start() async {
    loadTimeZones();
    native.isShared = true;
    addTearDown(() => native.isShared = false);
    final phone = CaptureHarness._();
    addTearDown(phone._close);
    await phone._signUp();

    return phone;
  }

  final storage = TestStorage();
  final client = RecordingClient();
  final parser = HeldParseRunner();
  final channel = FakeNotificationChannel();
  final random = SecureRandomSource();

  /// The server has the time of the machine.
  final now = DateTime.now().toUtc();
  late final clock = FakeClock(now);
  late final login = 'alex-${random.uuid()}';

  /// Another device of the user.
  late final ApiClient other;
  late final Auth app = Auth(
    client,
    clock,
    random,
    () async {},
    capture: RemoteCapture(),
    clearCaught: channel.clear,
  );
  Capture? _capture;
  Future<void>? _running;

  Session get session => (app.state as SignedIn).session;
  LocalDb get db => session.db;

  Future<void> _signUp() async {
    final reply = await http.post(
      Uri.parse('$_seed/users'),
      body: jsonEncode({'login': login}),
    );
    final {'temporaryPassword': String temporary} =
        jsonDecode(reply.body) as Map;
    final uri = Uri.parse(_server);

    Future<ApiClient> signIn(String password) async => ApiClient(
      uri,
      http.Client(),
      token: (await ApiClient(uri, http.Client()).login(
        LoginRequest(
          login: login,
          password: password,
          deviceId: DeviceId.random(random),
          deviceName: 'Another device',
        ),
      )).token,
    );

    other = await signIn(temporary);
    await other.changePassword(temporary, _password);
    await other.command(
      UpdateSettings(
        _id(),
        language: Language.en,
        primaryCurrency: eur,
        timeZone: 'Europe/Berlin',
        thresholds: Thresholds(primary: Money(20000, eur)),
        setupStep: SetupStep.done,
      ),
    );
    await other.command(
      CreateAccount(
        _id(),
        name: 'Card',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.primary,
        balance: Money(100000, eur),
      ),
    );

    await signInOnPhone();
    channel.setAccess(isGranted: true);
    await channel.setWatchedPackages([bank]);
  }

  CommandId _id() => CommandId.random(random);

  /// On the phone.
  Future<void> signInOnPhone() async {
    await app.open();
    await app.signIn(
      serverUrl: ServerUrl.parse(_server),
      login: login,
      password: _password,
      deviceName: 'Phone',
    );
    await until(() async => (await session.data.accounts.first).isNotEmpty);
  }

  Future<String> get card async =>
      (await session.data.accounts.first).single.id;

  /// The phone reads [bank] with a template made from [sample].
  Future<void> choose({String sample = purchase, String? skipIf}) async =>
      session.data.importTemplate(
        SaveTemplate(
          _id(),
          template: Template.fromJson({
            ...templateOf(sample).toJson(),
            'skipIf': ?skipIf,
          }),
        ),
        appLabel: 'Bank',
        accountId: await card,
        device: session.deviceId,
      );

  static NotificationTemplate templateOf(String sample) =>
      TemplateDraft.fromText(sample, package: bank);

  Future<String> get templateId async =>
      (await session.data.templates.first).single.id;

  /// As Android wakes it.
  void startCapture() {
    final capture = _capture = Capture(
      openAuth: () =>
          Auth(client, clock, random, () async {}, clearCaught: channel.clear),
      channel: channel,
      parser: parser,
    );
    _running = capture.run();
  }

  Future<void> stopCapture() async {
    _capture?.close();
    await _running;
    _capture = null;
  }

  NotificationIngest get ingest =>
      NotificationIngest(session, parser, channel: channel);

  /// An app shows a notification, [ago] before now.
  void post(
    String text, {
    Duration ago = const Duration(minutes: 5),
    String key = 'one',
    String package = bank,
    bool? isSummary = false,
  }) => channel.post(
    RawNotification(
      package: package,
      key: key,
      text: text,
      postedAt: now.subtract(ago),
      isSummary: isSummary,
    ),
  );

  /// The rows of [entity] that another device gets, without the deleted ones.
  Future<List<Map<String, Object?>>> serverRows(String entity) async {
    final batch = await other.sync(
      0,
      dayOf(inTimeZone(clock.now(), 'Europe/Berlin')),
      Duration.zero,
    );

    return [
      for (final change in batch.changes)
        if (change.entity == entity) ?change.row,
    ];
  }

  /// In minor units, in the order of their time.
  Future<List<int>> amounts() async =>
      ((await serverRows('transactions'))..sort(
            (a, b) => '${a['occurred_at']}'.compareTo('${b['occurred_at']}'),
          ))
          .map((row) => row['amount']! as int)
          .toList();

  /// Of the unrecognized notifications.
  Future<List<Object?>> itemStatuses() async => [
    for (final row in await serverRows('review_items'))
      if (row['kind'] == 'unrecognized') row['status'],
  ];

  /// Everything that was caught is on the server and back.
  Future<void> settled() => until(
    () async => channel.isEmpty && (await db.watchFeed().first).unsent.isEmpty,
  );

  Future<void> _close() async {
    await stopCapture();
    if (app.state case SignOutStopped()) app.staySignedIn();
    await app.close();
    client.close();
    storage.delete();
  }
}

/// Looks again after every turn of the event loop. Fails after 20 seconds.
Future<void> until(Future<bool> Function() isTrue) async {
  final waited = Stopwatch()..start();

  while (!await isTrue()) {
    if (waited.elapsed > const Duration(seconds: 20)) fail('Waited too long');
    await Future<void>.delayed(Duration.zero);
  }
}
