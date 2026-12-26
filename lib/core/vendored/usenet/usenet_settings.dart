/// The preferences the ported Usenet layer and network client read.
///
/// VyseTV keeps these in `lib/data/app_settings.dart` (560 lines of every
/// setting the app has). Only the keys below are read by anything ported so
/// far; each one keeps upstream's key and default, so a device that has run
/// both apps keeps its choice, and [initialize] reads them the same way.
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A saved preference you can listen to.
class Setting<T> extends ValueNotifier<T> {
  Setting(this.key, this.fallback) : super(fallback);
  final String key;
  final T fallback;

  void set(T v) {
    value = v;
    UsenetSettings._save(key, v);
  }
}

class UsenetSettings {
  static SharedPreferences? _prefs;

  static Future<void> initialize() async {
    final p = _prefs = await SharedPreferences.getInstance();
    for (final s in _all) {
      final v = p.get(s.key);
      if (v != null && (s.fallback == null || v.runtimeType == s.fallback.runtimeType)) s.value = v;
    }
  }

  /// Settings > Playback > Network: the encrypted-DNS choice ('', 'cloudflare', 'google',
  /// 'quad9' or 'custom') and a custom server's address.
  static final dns = Setting<String>('device.dns', '');
  static final dnsUrl = Setting<String>('device.dns.url', '');

  // Usenet (Settings > Usenet). Providers and indexers are not here: they live in
  // the keychain (usenet_sources.dart).
  static final usenetAllowPrivate = Setting<bool>('device.usenet.allowPrivateNetwork', false);
  static final usenetSearchUserAgent = Setting<String>('device.usenet.searchUserAgent', '');
  static final usenetDownloadUserAgent = Setting<String>('device.usenet.downloadUserAgent', '');
  static final usenetFallback = Setting<bool>('device.usenet.fallback', false);
  static final usenetFallbackMax = Setting<int>('device.usenet.fallbackMax', 5);
  static final usenetHoleFilling = Setting<bool>('device.usenet.holeFilling', false);
  static final usenetMaxMissing = Setting<int>('device.usenet.maxMissing', 5);
  static final usenetMaxConsecutiveMissing = Setting<int>('device.usenet.maxConsecutiveMissing', 2);
  static final usenetPrefetch = Setting<bool>('device.usenet.prefetch', false);
  static final usenetCacheNzb = Setting<bool>('device.usenet.cacheNzb', true);
  static final usenetFastMkv = Setting<bool>('device.usenet.fastMkv', true);
  static final usenetFastNzb = Setting<bool>('device.usenet.fastNzb', true);
  static final usenetPrewarm = Setting<bool>('device.usenet.prewarm', false);
  static final usenetProfile = Setting<String>('device.usenet.profile', 'balanced');
  static final usenetReadAhead = Setting<int>('device.usenet.readAhead', 0);
  static final usenetMaxConnections = Setting<int>('device.usenet.maxConnections', 0);

  static final List<Setting<Object?>> _all = [
    dns,
    dnsUrl,
    usenetAllowPrivate,
    usenetSearchUserAgent,
    usenetDownloadUserAgent,
    usenetFallback,
    usenetFallbackMax,
    usenetHoleFilling,
    usenetMaxMissing,
    usenetMaxConsecutiveMissing,
    usenetPrefetch,
    usenetCacheNzb,
    usenetFastMkv,
    usenetFastNzb,
    usenetPrewarm,
    usenetProfile,
    usenetReadAhead,
    usenetMaxConnections,
  ];

  static void _save(String key, Object? v) {
    final p = _prefs;
    if (p == null) return;
    switch (v) {
      case null:
        p.remove(key);
      case bool b:
        p.setBool(key, b);
      case int i:
        p.setInt(key, i);
      case String s:
        p.setString(key, s);
    }
  }
}
