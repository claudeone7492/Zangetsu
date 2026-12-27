import 'dart:async';

import 'package:dio/dio.dart';

import 'rate_gate.dart';

/// Puts every tracker call through the gate its service publishes.
///
/// One Dio serves the whole app (`injector.dart`), so the gate cannot be chosen
/// once at construction — it is chosen per request from the host. Gating here
/// rather than in each service method keeps the rule in one place: the list,
/// progress and scrobble paths all go through this Dio, and a rate limit
/// belongs to the account, not to one call site.
///
/// Serial gates (Simkl, Trakt) hold their slot until the response comes back,
/// which is what "one request at a time" means; the pacing-only gates (AniList)
/// release it as soon as the request starts.
class TrackerRateGate extends Interceptor {
  TrackerRateGate([Map<String, RateGate>? gates])
    : gates = gates ?? defaultGates;

  static const traktHost = 'api.trakt.tv';
  static const simklHost = 'api.simkl.com';
  static const anilistHost = 'graphql.anilist.co';

  static final Map<String, RateGate> defaultGates = {
    traktHost: traktGate,
    simklHost: simklGate,
    anilistHost: aniListGate,
  };

  final Map<String, RateGate> gates;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final gate = gates[options.uri.host];
    if (gate == null || !gate.serial) {
      if (gate != null) await gate.run(() async {});
      handler.next(options);
      return;
    }

    final slot = Completer<void>();
    final acquired = Completer<void>();
    unawaited(
      gate.run(() async {
        acquired.complete();
        await slot.future;
      }),
    );
    await acquired.future;
    options.extra[rateGateSlotKey] = slot;
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _release(response.requestOptions);
    final gate = gates[response.requestOptions.uri.host];
    if (gate != null) _observe(gate, response.requestOptions, response.headers);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _release(err.requestOptions);
    final gate = gates[err.requestOptions.uri.host];
    final status = err.response?.statusCode;
    if (gate != null && status == 429) {
      gate.blockFor(
        retryAfter(_lowerCaseHeaders(err.response?.headers.map), fallback: const Duration(seconds: 30)),
      );
    } else if (gate != null) {
      _observe(gate, err.requestOptions, err.response?.headers);
    }
    handler.next(err);
  }

  void _release(RequestOptions options) {
    final slot = options.extra[rateGateSlotKey];
    if (slot is Completer<void> && !slot.isCompleted) slot.complete();
  }

  void _observe(
    RateGate gate,
    RequestOptions options,
    Headers? headers,
  ) {
    final map = _lowerCaseHeaders(headers?.map);
    if (options.uri.host == anilistHost) observeAniListHeaders(map);
    if (map['retry-after'] != null && int.tryParse(map['retry-after']!) != null) {
      gate.blockFor(retryAfter(map));
    }
  }

  static Map<String, String> _lowerCaseHeaders(Map<String, List<String>>? raw) {
    if (raw == null) return const {};
    return {
      for (final entry in raw.entries)
        entry.key.toLowerCase(): entry.value.join(','),
    };
  }
}

const rateGateSlotKey = 'tracker.rateGateSlot';
