import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/phone_link/phone_link_server.dart';
import 'package:watch_app/core/phone_link/phone_link_setting.dart';
import 'package:watch_app/core/phone_link/phone_link_transfer.dart';

/// The server, over a real socket, with a store that lives in this test.
class _Panel {
  bool amoled = false;
  double size = 1;
  String quality = 'auto';
  final writes = <String>[];

  late final List<PhoneLinkSetting> settings = [
    PhoneLinkSetting(
      id: 'theme.amoled',
      label: 'Black background',
      kind: PhoneLinkKind.toggle,
      read: () => '$amoled',
      write: (v) async {
        writes.add('amoled=$v');
        amoled = v == 'true';
      },
    ),
    PhoneLinkSetting(
      id: 'subtitle.size',
      label: 'Subtitle size',
      kind: PhoneLinkKind.number,
      min: 0.5,
      max: 2,
      step: 0.05,
      read: () => '$size',
      write: (v) async {
        writes.add('size=$v');
        size = double.parse(v);
      },
    ),
    PhoneLinkSetting(
      id: 'playback.quality',
      label: 'Stream quality',
      kind: PhoneLinkKind.choice,
      choices: const ['auto', '720p'],
      read: () => quality,
      write: (v) async {
        writes.add('quality=$v');
        quality = v;
      },
    ),
  ];
}

void main() {
  late _Panel panel;
  late PhoneLinkServer server;

  Future<void> start() async {
    panel = _Panel();
    server = PhoneLinkServer(
      settings: panel.settings,
      deviceName: 'TV',
      random: Random(7),
    );
    await server.start();
    addTearDown(server.stop);
  }

  Uri url(String path) => Uri.parse('http://127.0.0.1:${server.boundPort}$path');

  Future<HttpClientResponse> get(String path, {String? code}) async {
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final request = await client.getUrl(url(path));
    if (code != null) request.headers.set(PhoneLinkServer.kCodeHeader, code);
    return request.close();
  }

  Future<HttpClientResponse> post(
    String path,
    Object body, {
    String? code,
  }) async {
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final request = await client.postUrl(url(path));
    request.headers.contentType = ContentType.json;
    if (code != null) request.headers.set(PhoneLinkServer.kCodeHeader, code);
    request.write(jsonEncode(body));
    return request.close();
  }

  Future<Map<String, dynamic>> body(HttpClientResponse response) async =>
      jsonDecode(await response.transform(utf8.decoder).join())
          as Map<String, dynamic>;

  test('the page itself needs no code, and names the device', () async {
    await start();
    final response = await get('/');
    expect(response.statusCode, 200);
    final html = await response.transform(utf8.decoder).join();
    expect(html, contains('<title>TV'));
    expect(html, contains('/api/state'));
  });

  test('a request without the code is refused, and the state stays shut', () async {
    await start();
    final response = await get('/api/state');
    expect(response.statusCode, 403);
    await response.drain<void>();
  });

  test('the right code reads the settings the screen draws', () async {
    await start();
    final state = await body(await get('/api/state', code: server.code));
    expect(state['device'], 'TV');
    final settings = (state['settings'] as List).cast<Map<String, dynamic>>();
    expect(settings.map((s) => s['id']), [
      'theme.amoled',
      'subtitle.size',
      'playback.quality',
    ]);
    expect(settings[1]['min'], 0.5);
  });

  test('a write lands in the store, in the canonical form, and is reported', () async {
    await start();
    final response = await post(
      '/api/set',
      {'id': 'subtitle.size', 'value': '1.237'},
      code: server.code,
    );
    expect(response.statusCode, 200);
    final result = await body(response);
    expect(panel.size, 1.25);
    expect(result['lastChange'], 'Subtitle size: 1.25');
    expect(server.lastChange.value, 'Subtitle size: 1.25');
    expect(server.revision.value, 1);
  });

  test('a switch is spoken back as on or off, not true or false', () async {
    await start();
    final result = await body(
      await post(
        '/api/set',
        {'id': 'theme.amoled', 'value': 'true'},
        code: server.code,
      ),
    );
    expect(panel.amoled, isTrue);
    expect(result['lastChange'], 'Black background: on');
  });

  test('an unknown id writes nothing', () async {
    await start();
    final response = await post(
      '/api/set',
      {'id': 'theme.notAThing', 'value': 'true'},
      code: server.code,
    );
    expect(response.statusCode, 404);
    await response.drain<void>();
    expect(panel.writes, isEmpty);
  });

  test('a value the setting refuses is a 400 and writes nothing', () async {
    await start();
    final response = await post(
      '/api/set',
      {'id': 'playback.quality', 'value': '2160p'},
      code: server.code,
    );
    expect(response.statusCode, 400);
    expect((await body(response))['error'], contains('choices'));
    expect(panel.writes, isEmpty);
  });

  test('a body that is not JSON is a 400, not a crash', () async {
    await start();
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final request = await client.postUrl(url('/api/set'));
    request.headers.set(PhoneLinkServer.kCodeHeader, server.code);
    request.headers.contentType = ContentType.json;
    request.write('{"id": "theme.amoled", "value"');
    final response = await request.close();
    expect(response.statusCode, 400);
    await response.drain<void>();
    expect(panel.writes, isEmpty);
  });

  test('the bundle carries every value the settings hold', () async {
    await start();
    panel.amoled = true;
    panel.size = 1.3;
    final bundle = PhoneLinkBundle.tryParse(
      await (await get('/api/bundle', code: server.code))
          .transform(utf8.decoder)
          .join(),
    )!;
    expect(bundle.device, 'TV');
    expect(bundle.values, {
      'theme.amoled': 'true',
      'subtitle.size': '1.3',
      'playback.quality': 'auto',
    });
  });

  test('five wrong codes shut the door for a while, even for the right one', () async {
    await start();
    for (var i = 0; i < PhoneLinkServer.maxWrongCodes; i++) {
      final response = await get('/api/state', code: '000000');
      expect(response.statusCode, 403);
      await response.drain<void>();
    }
    final locked = await get('/api/state', code: server.code);
    expect(locked.statusCode, 429);
    await locked.drain<void>();
  });

  test('the transfer pulls a bundle from a running server', () async {
    await start();
    panel.amoled = true;
    final bundle = await PhoneLinkTransfer.pull(
      address: '127.0.0.1:${server.boundPort}',
      code: server.code,
    );
    expect(bundle.values['theme.amoled'], 'true');
  });

  test('the transfer says plainly when the code is wrong', () async {
    await start();
    await expectLater(
      PhoneLinkTransfer.pull(
        address: '127.0.0.1:${server.boundPort}',
        code: '999999',
      ),
      throwsA(
        isA<PhoneLinkTransferError>().having(
          (e) => e.message,
          'message',
          contains('refused'),
        ),
      ),
    );
  });

  test('the transfer says plainly when nothing answers', () async {
    await expectLater(
      PhoneLinkTransfer.pull(address: '127.0.0.1:1', code: '123456'),
      throwsA(isA<PhoneLinkTransferError>()),
    );
  });

  test('an address typed without a scheme gets one, and a port if missing', () {
    expect(
      PhoneLinkTransfer.addressToUri('192.168.1.20:46010').toString(),
      'http://192.168.1.20:46010',
    );
    expect(
      PhoneLinkTransfer.addressToUri('192.168.1.20').toString(),
      'http://192.168.1.20:46010',
    );
    expect(
      PhoneLinkTransfer.addressToUri('http://box.local/').toString(),
      'http://box.local:46010/',
    );
    expect(
      () => PhoneLinkTransfer.addressToUri('   '),
      throwsA(isA<PhoneLinkTransferError>()),
    );
  });
}
