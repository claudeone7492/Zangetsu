import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/provider/raw_http.dart';

/// `dart:io` refuses header values above 0x7E, and MovieBox's `x-fetc-url`
/// needs one: the value has to end in the byte 0xA0. These tests drive the
/// real socket client against a real server and check the bytes on the wire,
/// because that byte — not the string — is what the server compares.
void main() {
  test('needsRawTransport flags exactly what dart:io would reject', () {
    expect(RawHttp.needsRawTransport({'a': 'plain ascii'}), isFalse);
    expect(RawHttp.needsRawTransport({'a': 'with\ttab'}), isFalse);
    expect(RawHttp.needsRawTransport({'a': 'h5sec\u00A0'}), isTrue);
    expect(RawHttp.needsRawTransport({'a': 'café'}), isTrue);
    expect(RawHttp.needsRawTransport({'a': 'bad\nvalue'}), isTrue);
  });

  test('sends a U+00A0 header as the single byte 0xA0', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    late List<int> receivedUnits;
    server.listen((request) async {
      receivedUnits = request.headers.value('x-fetc-url')!.codeUnits;
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': true}));
      await request.response.close();
    });

    final res = await RawHttp.request(
      uri: Uri.parse('http://127.0.0.1:${server.port}/detail?detailPath=x'),
      headers: {
        'X-Fetc-Url': 'h5sec\u00A0',
        'X-Client-Info': '{"timezone":"UTC"}',
      },
    );

    expect(res.statusCode, 200);
    expect(jsonDecode(res.body), {'ok': true});
    expect(res.headers['content-type'], contains('application/json'));
    // "h5sec" then the one byte, not the two-byte UTF-8 pair.
    expect(receivedUnits, [104, 53, 115, 101, 99, 0xA0]);
  });

  test('reads a chunked body', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) async {
      request.response
        ..statusCode = 200
        ..write('chunk-one-');
      await request.response.flush();
      request.response.write('chunk-two');
      await request.response.close();
    });

    final res = await RawHttp.request(
      uri: Uri.parse('http://127.0.0.1:${server.port}/'),
      headers: {'X-Test': 'h5sec\u00A0'},
    );

    expect(res.statusCode, 200);
    expect(res.body, 'chunk-one-chunk-two');
  });

  test('posts a body with a content length', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    late String method;
    late String seen;
    server.listen((request) async {
      method = request.method;
      seen = await utf8.decoder.bind(request).join();
      request.response.write('ok');
      await request.response.close();
    });

    await RawHttp.request(
      uri: Uri.parse('http://127.0.0.1:${server.port}/submit'),
      method: 'POST',
      headers: {'X-Test': 'h5sec\u00A0'},
      body: '{"q":"pull strings"}',
    );

    expect(method, 'POST');
    expect(seen, '{"q":"pull strings"}');
  });

  test('a plain request keeps the normal transport', () {
    expect(
      RawHttp.needsRawTransport({'User-Agent': 'Mozilla/5.0', 'Accept': '*/*'}),
      isFalse,
      reason: 'only raw-byte headers pay for the extra lane',
    );
  });
}
