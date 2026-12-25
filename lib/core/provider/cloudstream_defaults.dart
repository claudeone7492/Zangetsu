import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import 'cloudstream_provider.dart';

/// CloudStream repositories seeded on first launch. Both manifests were
/// fetched live before being listed here; a repo that stops answering is
/// skipped and retried on the next boot, so one dead owner never blocks the
/// other.
///
/// Seeding only fetches the repo's *catalog* — the plugins themselves are still
/// installed one by one from the sources screens, which is what keeps a first
/// boot from pulling dozens of extension APKs.
const List<({String name, String url})> kDefaultCsRepos = [
  (
    name: 'Phisher Repo',
    url:
        'https://raw.githubusercontent.com/phisher98/'
        'cloudstream-extensions-phisher/refs/heads/builds/repo.json',
  ),
  (
    name: 'recloudstream',
    url:
        'https://raw.githubusercontent.com/recloudstream/'
        'extensions/master/repo.json',
  ),
];

const String _seededBox = 'cloudstream_defaults';
const String _seededKey = '__default_repos_v1__';

/// Adds every repo in [kDefaultCsRepos] that is not in the hub yet. Returns how
/// many were newly added.
///
/// Runs once: a marker in [kDefaultCsRepos]' box keeps later boots from
/// re-fetching, and a partial failure leaves the marker unset so the next boot
/// retries only the missing ones.
Future<int> seedDefaultCsRepos(
  CloudStreamManager manager, {
  bool force = false,
}) async {
  // The manager's channel is Android-only and returns 0 elsewhere without
  // throwing; marking the seed done there would strand the repos forever.
  if (!Platform.isAndroid) return 0;
  final marker = Hive.isBoxOpen(_seededBox)
      ? Hive.box<String>(_seededBox)
      : null;
  if (!force && marker?.get(_seededKey) == 'done') return 0;

  final known = manager.repoGroups.map((g) => g.url).toSet();
  var added = 0;
  var failed = 0;
  for (final repo in kDefaultCsRepos) {
    if (known.contains(repo.url)) continue;
    try {
      await manager.addRepo(repo.url);
      added++;
    } catch (e) {
      failed++;
      debugPrint('[cloudstream] default repo ${repo.name} failed: $e');
    }
  }

  if (failed == 0) await marker?.put(_seededKey, 'done');
  return added;
}
