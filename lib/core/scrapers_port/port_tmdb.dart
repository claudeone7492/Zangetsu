import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;

import '../metadata/tmdb.dart';
import 'port_net.dart';

/// TMDB lookups for the vendored scrapers (VyseTV's `TmdbKey` shape).
/// Uses the app's own key and its reachable host, retrying once on TMDB's
/// alternative address when the first host is blocked.
class TmdbKey {
  TmdbKey._();

  static const _headers = {'Accept': 'application/json'};

  static Future<dynamic> get(
    String path, {
    Map<String, String> query = const {},
    Duration timeout = const Duration(seconds: 10),
    String host = Tmdb.host,
  }) async {
    final uri = Uri.https(host, '/3$path', {...query, 'api_key': Tmdb.apiKey});
    final res = await netClient.get(uri, headers: _headers).timeout(timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('TMDB ${res.statusCode}', uri: uri);
    }
    return jsonDecode(res.body);
  }

  /// [get] with the blocked-host retry the rest of the app uses.
  static Future<dynamic> getOrFallback(
    String path, {
    Map<String, String> query = const {},
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      return await get(path, query: query, timeout: timeout);
    } catch (e) {
      debugPrint('tmdb host failed ($e), retrying on ${Tmdb.fallbackHost}');
      return get(path, query: query, timeout: timeout, host: Tmdb.fallbackHost);
    }
  }
}
