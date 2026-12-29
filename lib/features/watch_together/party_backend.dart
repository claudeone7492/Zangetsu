import 'dart:async';

import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/environment.dart';
import 'watch_together_controller.dart';

/// Whether this install's Supabase project can actually host a party room.
///
/// "The SDK is initialised" is not the same question: that stays true when the
/// project URL no longer resolves (the default in `Environment` pointed at a
/// project that returns NXDOMAIN) or when the `watch_rooms` migration was never
/// applied. One read of the table answers the real one — the host is up, the
/// table exists, and this user's token may select from it — so the lobby can
/// offer two buttons that work instead of two that fail on tap.
class PartyBackend {
  const PartyBackend();

  /// The table answered: 2xx, even with an empty body, because an empty array
  /// is PostgREST saying "no rows for you", not "no table".
  static bool answers(int status) => status >= 200 && status < 300;

  /// Asks the project named by [url] whether `watch_rooms` is readable with
  /// [token]. Never throws: a launch with no network is a launch without
  /// rooms, and that is a thing the lobby already knows how to say.
  Future<bool> roomsAvailable({
    required String url,
    required String token,
    Dio? dio,
  }) async {
    try {
      final resp = await (dio ?? Dio())
          .get<Object?>(
            '${url.replaceFirst(RegExp(r'/$'), '')}/rest/v1/watch_rooms',
            queryParameters: const {'select': 'code', 'limit': 1},
            options: Options(
              headers: {'apikey': token, 'Authorization': 'Bearer $token'},
              responseType: ResponseType.plain,
              validateStatus: (_) => true,
            ),
          )
          .timeout(const Duration(seconds: 6));
      return answers(resp.statusCode ?? 0);
    } catch (_) {
      return false;
    }
  }

  /// Probes this build's own project — [Environment.supabaseUrl], with the
  /// signed-in session's token when there is one, since RLS is written for the
  /// signed-in user. Silent when the SDK was never initialised (a build that
  /// never got as far as Supabase): that is "no rooms", not an error.
  static Future<bool> probeInstalledProject({Dio? dio}) async {
    String token;
    try {
      token =
          Supabase.instance.client.auth.currentSession?.accessToken ??
          Environment.supabaseAnonKey;
    } catch (_) {
      WatchTogetherController.configure(backend: false);
      return false;
    }
    return const PartyBackend().configure(
      url: Environment.supabaseUrl,
      token: token,
      dio: dio,
    );
  }

  /// Probes and hands the answer to the controller, which is what every party
  /// surface reads. Returns the same value, so a caller can report it.
  Future<bool> configure({
    required String url,
    required String token,
    Dio? dio,
  }) async {
    final ok = await roomsAvailable(url: url, token: token, dio: dio);
    WatchTogetherController.configure(backend: ok);
    return ok;
  }
}
