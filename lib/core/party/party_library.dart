import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/di/injector.dart';
import '../../core/models/media_item.dart';
import '../../core/playback/my_list.dart';
import '../../core/supabase/supabase_service.dart';
import 'party_social.dart';

/// How many titles a shared list carries.
///
/// The list travels inside a broadcast payload, so it is a summary — enough to
/// see what a friend is into, not a mirrored library. Recent additions first.
const libraryShareLimit = 60;

/// One title on a friend's list, as their device described it.
class LibraryTitle {
  const LibraryTitle({
    required this.id,
    required this.title,
    this.cover = '',
    this.kind = 'movie',
    this.year,
  });

  final String id;
  final String title;
  final String cover;

  /// 'movie', 'show' or 'anime' — what the item was on the owner's side.
  final String kind;

  final int? year;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (cover.isNotEmpty) 'cover': cover,
    'kind': kind,
    if (year != null) 'year': year,
  };

  static LibraryTitle? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'] as String?;
    final title = raw['title'] as String?;
    if (id == null || title == null || title.trim().isEmpty) return null;
    return LibraryTitle(
      id: id,
      title: title.trim(),
      cover: (raw['cover'] as String?) ?? '',
      kind: (raw['kind'] as String?) ?? 'movie',
      year: (raw['year'] as num?)?.toInt(),
    );
  }
}

/// A friend's list, as they sent it, with the moment they sent it.
class ProfileLibrary {
  const ProfileLibrary({
    required this.owner,
    required this.name,
    required this.titles,
    required this.at,
  });

  final String owner;
  final String name;
  final List<LibraryTitle> titles;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'owner': owner,
    'name': name,
    'at': at.millisecondsSinceEpoch,
    'titles': [for (final t in titles) t.toJson()],
  };

  static ProfileLibrary? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final owner = raw['owner'] as String?;
    final at = (raw['at'] as num?)?.toInt();
    if (owner == null || at == null) return null;
    final titles = raw['titles'];
    return ProfileLibrary(
      owner: owner,
      name: (raw['name'] as String?) ?? '',
      at: DateTime.fromMillisecondsSinceEpoch(at),
      titles: [
        if (titles is List)
          for (final entry in titles) ?LibraryTitle.fromJson(entry),
      ],
    );
  }
}

/// Shares your list with a friend who asks, and keeps the answers you get.
///
/// VyseTV reads a friend's library from `/api/vyse/social/…`, a table on its
/// account server. Party here owns no table, so the list is asked for instead:
/// the question rides the lobby's presence channel (the one channel both
/// installs are already on), and the answer comes back on a channel named by
/// the two ids — the same shape DMs use, so a friend's list is not broadcast to
/// the whole lobby.
///
/// The consequence is honest and worth stating: a friend answers while they
/// have Party open, exactly as a DM arrives only while the DM screen is open.
/// What you last received is kept on this device, so the profile still reads
/// when they are away, labelled with when it was true.
abstract final class PartyLibrary {
  static const askEvent = 'library-ask';
  static const answerEvent = 'library';

  static const _sharingKey = 'party.library.share';
  static const _cachePrefix = 'party.library.cache.';

  /// Whether this device answers at all. Off means asks are ignored, not
  /// refused — nobody learns that you declined.
  static final ValueNotifier<bool> sharing = ValueNotifier(true);

  /// The newest answer per friend, by their profile id.
  static final ValueNotifier<Map<String, ProfileLibrary>> received =
      ValueNotifier(const <String, ProfileLibrary>{});

  /// Stands in for the My List read in tests. Null means the real store.
  static List<LibraryTitle> Function()? titlesProvider;

  /// How long to wait for a channel to report itself subscribed before giving
  /// up on answering. Realtime usually lands in well under a second.
  static const subscribeTimeout = Duration(seconds: 5);

  /// How long the answer stays on the wire before the answering side leaves.
  static const lingerAfterAnswer = Duration(milliseconds: 800);

  static String channelFor(String a, String b) {
    final ids = [a, b]..sort();
    return 'library:${ids.first}_${ids.last}';
  }

  static String _cacheKey(String owner) => '$_cachePrefix$owner';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    sharing.value = prefs.getBool(_sharingKey) ?? true;
    final cached = <String, ProfileLibrary>{};
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_cachePrefix)) continue;
      try {
        final raw = prefs.getString(key);
        final lib = raw == null
            ? null
            : ProfileLibrary.fromJson(jsonDecode(raw));
        if (lib != null) cached[lib.owner] = lib;
      } on FormatException {
        // A cache that no longer parses is simply not a cache.
      }
    }
    received.value = cached;
  }

  static Future<void> setSharing(bool value) async {
    sharing.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_sharingKey, value);
  }

  /// The last list [ownerId] sent, or null when they never have.
  static ProfileLibrary? cachedFor(String ownerId) => received.value[ownerId];

  /// Your list, in the shape a friend would receive it: newest saves first and
  /// no more than [libraryShareLimit].
  static List<LibraryTitle> mine() {
    final injected = titlesProvider;
    if (injected != null) return injected();
    if (!sl.isRegistered<MyListStore>()) return const [];
    final items = sl<MyListStore>().all()
      ..sort((a, b) => (b.savedAtMs ?? 0).compareTo(a.savedAtMs ?? 0));
    return [for (final item in items.take(libraryShareLimit)) _titleOf(item)];
  }

  static LibraryTitle _titleOf(MediaItem item) => LibraryTitle(
    id: '${item.sourceId}::${item.id}',
    title: item.title,
    cover: item.cover ?? '',
    kind: item.sourceId.contains('anime')
        ? 'anime'
        : (item.tmdbIsTv ? 'show' : 'movie'),
    year: item.year,
  );

  /// Answers [toId] with this device's list, on the pair channel.
  ///
  /// Returns whether an answer went out — false when sharing is off, when
  /// Party is not signed in, or when the channel never came up. The caller (the
  /// lobby) does not wait on it.
  static Future<bool> answer(SupabaseService sb, String toId) async {
    final me = PartySocial.me.value;
    if (me == null || !sharing.value || toId.isEmpty) return false;
    if (PartySocial.isBlocked(PartySocial.codeFor(toId))) return false;

    final library = ProfileLibrary(
      owner: me.id,
      name: me.name,
      titles: mine(),
      at: DateTime.now(),
    );
    final channel = sb.client.channel(channelFor(me.id, toId));
    final subscribed = Completer<bool>();
    channel.subscribe((status, _) {
      if (subscribed.isCompleted) return;
      subscribed.complete(status == RealtimeSubscribeStatus.subscribed);
    });
    final ok = await subscribed.future.timeout(
      subscribeTimeout,
      onTimeout: () => false,
    );
    if (!ok) {
      await sb.client.removeChannel(channel);
      return false;
    }
    try {
      await channel.sendBroadcastMessage(
        event: answerEvent,
        payload: {'to': toId, ...library.toJson()},
      );
    } catch (_) {
      await sb.client.removeChannel(channel);
      return false;
    }
    // The receiver needs the frame to arrive; leaving immediately can drop it
    // before the server has fanned it out.
    await Future<void>.delayed(lingerAfterAnswer);
    await sb.client.removeChannel(channel);
    return true;
  }

  /// Listens for the answer from [peerId] on the pair channel.
  ///
  /// Held open by whoever is looking at the profile; [stop] closes it. Answers
  /// are cached on arrival, so the next look does not need the friend online.
  static Future<void> listen(SupabaseService sb, String peerId) async {
    final me = PartySocial.me.value;
    if (me == null || peerId.isEmpty) return;
    if (_watching.containsKey(peerId)) return;
    final channel = sb.client.channel(channelFor(me.id, peerId));
    _watching[peerId] = channel;
    channel.onBroadcast(
      event: answerEvent,
      callback: (payload) {
        final lib = ProfileLibrary.fromJson(payload);
        if (lib == null || lib.owner != peerId) return;
        if (payload['to'] != null && payload['to'] != me.id) return;
        if (PartySocial.isBlocked(PartySocial.codeFor(peerId))) return;
        unawaited(_remember(lib));
      },
    );
    final token = sb.client.auth.currentSession?.accessToken;
    if (token != null && token.isNotEmpty) {
      unawaited(sb.client.realtime.setAuth(token));
    }
    channel.subscribe();
  }

  static final Map<String, RealtimeChannel> _watching = {};

  static Future<void> _remember(ProfileLibrary lib) async {
    received.value = {...received.value, lib.owner: lib};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(lib.owner), jsonEncode(lib.toJson()));
  }

  /// Forgets the answer from [peerId] (the list is theirs; you can stop keeping
  /// a copy).
  static Future<void> forget(String peerId) async {
    final next = {...received.value}..remove(peerId);
    received.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey(peerId));
  }

  /// Stops listening for [peerId]'s answer.
  static Future<void> stop(SupabaseService sb, String peerId) async {
    final channel = _watching.remove(peerId);
    if (channel != null) await sb.client.removeChannel(channel);
  }
}
