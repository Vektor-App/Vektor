import 'package:test/test.dart';
import 'package:vektor_app/src/local/server_url.dart';

void main() {
  String parse(String text) =>
      ServerUrl.parse(text, allowLocalhost: false).uri.toString();

  test('test_client_rejects_http_url', () {
    for (final address in [
      'http://vektor.example.org',
      'HTTP://vektor.example.org',
      'http://localhost:8080',
      'http://127.0.0.1:8080',
      'ftp://vektor.example.org',
    ]) {
      expect(
        () => parse(address),
        throwsA(ServerUrlError.notHttps),
        reason: address,
      );
    }
  });

  test('http is allowed only for localhost and only outside a release', () {
    Uri parseInDebug(String text) =>
        ServerUrl.parse(text, allowLocalhost: true).uri;

    expect(
      parseInDebug('http://localhost:8080'),
      Uri.parse('http://localhost:8080'),
    );

    for (final address in [
      'http://vektor.example.org',
      'http://localhost.example.org',
      'http://127.0.0.1:8080',
    ]) {
      expect(
        () => parseInDebug(address),
        throwsA(ServerUrlError.notHttps),
        reason: address,
      );
    }
  });

  test('one server has one spelling', () {
    for (final address in [
      'https://vektor.example.org',
      ' https://Vektor.example.org/ ',
      'https://vektor.example.org:443',
      'vektor.example.org',
    ]) {
      expect(parse(address), 'https://vektor.example.org', reason: address);
    }

    expect(parse('vektor.example.org:8443'), 'https://vektor.example.org:8443');
    expect(
      parse('vektor.example.org:65535'),
      'https://vektor.example.org:65535',
    );
  });

  test('an address with a path, a query or a login is refused', () {
    for (final address in [
      'https://example.org/vektor',
      'https://example.org//',
      'https://example.org/?a=1',
      'https://example.org#a',
      'https://anna@example.org',
      'https://vektor.example.org@evil.example',
    ]) {
      expect(
        () => parse(address),
        throwsA(ServerUrlError.notOnlyServer),
        reason: address,
      );
    }
  });

  test('a text that is no address is refused', () {
    for (final text in [
      '',
      '  ',
      'https://',
      'https://:80',
      'a b',
      'https://a.org:0',
      'https://a.org:65536',
    ]) {
      expect(
        () => parse(text),
        throwsA(ServerUrlError.notAnAddress),
        reason: '"$text"',
      );
    }
  });
}
