import 'dart:convert';

import '../hive/hive_key.dart';

const String kDefaultProfileId = 'default';

/// A registered device owns a default profile whose id carries that device's
/// scope. The bare [kDefaultProfileId] stays readable for installs that
/// predate per-device defaults.
const String kDefaultProfileSuffix = '-default';

bool isDefaultProfileId(String profileId) =>
    profileId == kDefaultProfileId || profileId.endsWith(kDefaultProfileSuffix);

const String kGuestProfileId = '__device_guest__';

String profileScopePrefix(String profileId) =>
    'p:${hiveKey(profileId, maxBytes: 96)}::';

String profileScopedKey(String profileId, String legacyKey) {
  if (isDefaultProfileId(profileId)) return legacyKey;
  final prefix = profileScopePrefix(profileId);
  return '$prefix${hiveKey(legacyKey, maxBytes: 255 - utf8.encode(prefix).length)}';
}

bool profileOwnsKey(Object? key, String profileId) {
  if (key is! String) return false;
  if (isDefaultProfileId(profileId)) return !key.startsWith('p:');
  return key.startsWith(profileScopePrefix(profileId));
}
