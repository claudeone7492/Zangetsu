import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Who this install is inside Party: a name, a stable id, and the short code a
/// friend types to add you.
///
/// Party runs on the same Supabase realtime the watch rooms use, so there is no
/// account row to read a profile from: the identity is made here, kept in
/// preferences, and announced over the lobby's presence.
class PartyProfile {
  const PartyProfile({
    required this.id,
    required this.name,
    required this.code,
  });

  final String id;
  final String name;

  /// Six characters, upper case, no vowels — meant to be read out loud.
  final String code;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'code': code};

  static PartyProfile? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'] as String?;
    if (id == null || id.isEmpty) return null;
    return PartyProfile(
      id: id,
      name: (raw['name'] as String?) ?? '',
      code: (raw['code'] as String?) ?? '',
    );
  }

  PartyProfile copyWith({String? name}) =>
      PartyProfile(id: id, name: name ?? this.name, code: code);

  // Equality covers the name as well as the id: a ValueNotifier holding a
  // renamed profile would otherwise drop the new value as "unchanged".
  @override
  bool operator ==(Object other) =>
      other is PartyProfile &&
      other.id == id &&
      other.name == name &&
      other.code == code;

  @override
  int get hashCode => Object.hash(id, name, code);
}

/// A room code kept under a name, so tonight's party is one tap tomorrow.
class PartyLounge {
  const PartyLounge({required this.name, required this.code});

  final String name;
  final String code;

  Map<String, Object?> toJson() => {'name': name, 'code': code};

  static PartyLounge? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final code = raw['code'] as String?;
    if (code == null || code.isEmpty) return null;
    return PartyLounge(name: (raw['name'] as String?) ?? code, code: code);
  }

  @override
  bool operator ==(Object other) =>
      other is PartyLounge && other.name == name && other.code == code;

  @override
  int get hashCode => Object.hash(name, code);
}

/// The identity, the friend list and the block list, on this device.
///
/// Friends and blocks are kept locally rather than in a table: Party's realtime
/// channel is the only shared state the app has, and a friend you added is a
/// fact about you, not about the server.
class PartySocial {
  PartySocial._();

  static const _idKey = 'party.identity.id';
  static const _nameKey = 'party.identity.name';
  static const _friendsKey = 'party.friends';
  static const _blockedKey = 'party.blocked';
  static const _loungesKey = 'party.lounges';
  static const _alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  static final me = ValueNotifier<PartyProfile?>(null);
  static final friends = ValueNotifier<List<PartyProfile>>(const []);
  static final blocked = ValueNotifier<Set<String>>(<String>{});

  /// Saved room codes, newest first.
  static final lounges = ValueNotifier<List<PartyLounge>>(const []);

  /// Reads the identity and lists. Safe to call more than once.
  static Future<void> load() async {
    if (me.value != null) return;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_idKey);
    if (id == null || id.isEmpty) {
      id = _randomId();
      await prefs.setString(_idKey, id);
    }
    final name = prefs.getString(_nameKey) ?? '';
    me.value = PartyProfile(
      id: id,
      name: name.isEmpty ? _defaultName(id) : name,
      code: codeFor(id),
    );
    friends.value = _readProfiles(prefs.getString(_friendsKey));
    blocked.value = _readCodes(prefs.getString(_blockedKey)).toSet();
    lounges.value = _readLounges(prefs.getString(_loungesKey));
  }

  /// Saves [code] under [name]; a code already saved is renamed, not doubled.
  static Future<void> addLounge(String name, String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty) return;
    final label = name.trim().isEmpty ? clean : name.trim();
    lounges.value = [
      PartyLounge(name: label, code: clean),
      for (final lounge in lounges.value)
        if (lounge.code != clean) lounge,
    ];
    await _saveLounges();
  }

  static Future<void> removeLounge(String code) async {
    lounges.value = [
      for (final lounge in lounges.value)
        if (lounge.code != code) lounge,
    ];
    await _saveLounges();
  }

  /// Sets the name friends see. Empty falls back to the generated one.
  static Future<void> rename(String name) async {
    final current = me.value;
    if (current == null) return;
    final trimmed = name.trim();
    final next = current.copyWith(
      name: trimmed.isEmpty ? _defaultName(current.id) : trimmed,
    );
    me.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, next.name);
  }

  /// Adds a friend by their code. Unknown codes are kept anyway: the profile
  /// fills in the first time that friend is seen in the lobby.
  static Future<bool> addFriend(String code) async {
    final clean = normaliseCode(code);
    final mine = me.value;
    if (clean.length != 6 || mine == null || clean == mine.code) return false;
    if (friends.value.any((f) => f.code == clean)) return false;
    friends.value = [
      ...friends.value,
      PartyProfile(id: 'code:$clean', name: clean, code: clean),
    ];
    await _saveFriends();
    return true;
  }

  /// Fills in a friend's real name and id once they have been seen.
  static Future<void> learnProfile(PartyProfile profile) async {
    if (profile.code.isEmpty) return;
    final index = friends.value.indexWhere((f) => f.code == profile.code);
    if (index < 0) return;
    final next = [...friends.value];
    next[index] = profile;
    friends.value = next;
    await _saveFriends();
  }

  static Future<void> removeFriend(String code) async {
    final clean = normaliseCode(code);
    friends.value = [
      for (final f in friends.value)
        if (f.code != clean) f,
    ];
    await _saveFriends();
  }

  static Future<void> block(String code) async {
    final clean = normaliseCode(code);
    blocked.value = {...blocked.value, clean};
    await removeFriend(clean);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_blockedKey, blocked.value.toList());
  }

  static Future<void> unblock(String code) async {
    blocked.value = {...blocked.value}..remove(normaliseCode(code));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_blockedKey, blocked.value.toList());
  }

  static bool isFriend(String code) =>
      friends.value.any((f) => f.code == normaliseCode(code));

  static bool isBlocked(String code) =>
      blocked.value.contains(normaliseCode(code));

  /// Upper case, no spaces or dashes — "abc-123" and "ABC123" are one code.
  static String normaliseCode(String code) =>
      code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// The six characters that stand for [id]. Stable, so a code once shared
  /// keeps working; not secret, since it only gates a friend request.
  static String codeFor(String id) {
    var hash = 0x811c9dc5;
    for (final unit in id.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    final buffer = StringBuffer();
    for (var i = 0; i < 6; i++) {
      buffer.write(_alphabet[hash % _alphabet.length]);
      hash = ((hash ~/ _alphabet.length) ^ ((hash << 3) & 0xffffffff)) &
          0xffffffff;
    }
    return buffer.toString();
  }

  static String _defaultName(String id) =>
      'Guest ${id.substring(id.length > 4 ? id.length - 4 : 0).toUpperCase()}';

  static String _randomId() {
    final r = Random.secure();
    return [
      for (var i = 0; i < 8; i++)
        r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  static List<PartyProfile> _readProfiles(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final entry in list) ?PartyProfile.fromJson(entry),
      ];
    } on FormatException {
      return const [];
    }
  }

  static List<String> _readCodes(String? raw) =>
      raw == null || raw.isEmpty ? const [] : raw.split(',');

  static List<PartyLounge> _readLounges(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final entry in list) ?PartyLounge.fromJson(entry),
      ];
    } on FormatException {
      return const [];
    }
  }

  static Future<void> _saveLounges() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _loungesKey,
      jsonEncode([for (final l in lounges.value) l.toJson()]),
    );
  }

  static Future<void> _saveFriends() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _friendsKey,
      jsonEncode([for (final f in friends.value) f.toJson()]),
    );
  }
}
