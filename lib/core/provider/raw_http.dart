import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// What [RawHttp.request] got back.
class RawHttpResponse {
  const RawHttpResponse({
    required this.statusCode,
    required this.body,
    required this.headers,
  });

  final int statusCode;
  final String body;

  /// Lower-cased response header names.
  final Map<String, String> headers;
}

/// A minimal HTTP/1.1 client, for the handful of requests `dart:io` won't
/// send.
///
/// `HttpHeaders` refuses any value with a character above 0x7E, but some BFFs
/// compare a header against a single raw byte. MovieBox's `x-fetc-url` ends in
/// U+00A0 and the server only accepts it as the byte 0xA0: a plain space, a
/// tab, the UTF-8 pair C2 A0 and the percent-encoded form all answer
/// `403 invalid request`. Dio, `package:http` and OkHttp all reject the value
/// before it leaves the process, so the request is written here instead —
/// header text goes out as ISO-8859-1, which is what turns U+00A0 into 0xA0.
///
/// Deliberately narrow: one request per connection, no redirects, no
/// keep-alive, and compression is only decoded if the server sends it anyway.
class RawHttp {
  const RawHttp._();

  /// The character range `dart:io` accepts in a header value.
  static bool needsRawTransport(Map<String, String> headers) {
    for (final value in headers.values) {
      for (final unit in value.codeUnits) {
        if (unit > 0x7e || (unit < 0x20 && unit != 0x09)) return true;
      }
    }
    return false;
  }

  static Future<RawHttpResponse> request({
    required Uri uri,
    String method = 'GET',
    Map<String, String> headers = const {},
    String? body,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final secure = uri.scheme != 'http';
    final defaultPort = secure ? 443 : 80;
    final port = uri.hasPort ? uri.port : defaultPort;
    final bodyBytes = body == null ? null : utf8.encode(body);

    final request = StringBuffer()
      ..write('${method.toUpperCase()} ${uri.path.isEmpty ? '/' : uri.path}')
      ..write(uri.hasQuery ? '?${uri.query}' : '')
      ..write(' HTTP/1.1\r\n')
      ..write('Host: ${uri.host}${port == defaultPort ? '' : ':$port'}\r\n');
    headers.forEach((k, v) => request.write('$k: $v\r\n'));
    if (bodyBytes != null) {
      request.write('Content-Length: ${bodyBytes.length}\r\n');
    }
    request.write('Connection: close\r\n\r\n');

    final socket = secure
        ? await SecureSocket.connect(uri.host, port, timeout: timeout)
        : await Socket.connect(uri.host, port, timeout: timeout);
    try {
      socket.add(latin1.encode(request.toString()));
      if (bodyBytes != null) socket.add(bodyBytes);
      await socket.flush();

      final received = BytesBuilder(copy: false);
      final done = Completer<void>();
      final sub = socket.listen(
        received.add,
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        onError: (Object _) {
          if (!done.isCompleted) done.complete();
        },
      );
      final timer = Timer(timeout, () {
        if (!done.isCompleted) done.complete();
      });
      await done.future;
      timer.cancel();
      await sub.cancel();
      return parseResponse(received.takeBytes());
    } finally {
      socket.destroy();
    }
  }

  /// Splits a whole HTTP/1.1 response into status, headers and decoded body.
  static RawHttpResponse parseResponse(Uint8List raw) {
    final split = _headerEnd(raw);
    if (split < 0) throw const HttpException('no response headers');
    final lines = latin1.decode(raw.sublist(0, split)).split('\r\n');
    final statusLine = lines.first.split(' ');
    final status = statusLine.length > 1 ? int.tryParse(statusLine[1]) ?? 0 : 0;
    final headers = <String, String>{};
    for (final line in lines.skip(1)) {
      final colon = line.indexOf(':');
      if (colon <= 0) continue;
      headers[line.substring(0, colon).trim().toLowerCase()] =
          line.substring(colon + 1).trim();
    }
    List<int> payload = raw.sublist(split + 4);
    if ((headers['transfer-encoding'] ?? '').contains('chunked')) {
      payload = _dechunk(payload);
    }
    if ((headers['content-encoding'] ?? '').contains('gzip') &&
        payload.isNotEmpty) {
      payload = gzip.decode(payload);
    }
    return RawHttpResponse(
      statusCode: status,
      body: utf8.decode(payload, allowMalformed: true),
      headers: headers,
    );
  }

  static int _headerEnd(List<int> bytes) {
    for (var i = 0; i + 3 < bytes.length; i++) {
      if (bytes[i] == 13 &&
          bytes[i + 1] == 10 &&
          bytes[i + 2] == 13 &&
          bytes[i + 3] == 10) {
        return i;
      }
    }
    return -1;
  }

  static Uint8List _dechunk(List<int> body) {
    final out = BytesBuilder(copy: false);
    var i = 0;
    while (i < body.length) {
      var lineEnd = i;
      while (lineEnd + 1 < body.length &&
          !(body[lineEnd] == 13 && body[lineEnd + 1] == 10)) {
        lineEnd++;
      }
      if (lineEnd + 1 >= body.length) break;
      final sizeText =
          latin1.decode(body.sublist(i, lineEnd)).split(';').first.trim();
      final size = int.tryParse(sizeText, radix: 16);
      if (size == null || size == 0) break;
      final start = lineEnd + 2;
      final end = start + size;
      if (end > body.length) break;
      out.add(body.sublist(start, end));
      i = end + 2;
    }
    return out.takeBytes();
  }
}
