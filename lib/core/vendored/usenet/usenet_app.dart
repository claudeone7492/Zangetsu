/// The two app-wide seams the ported Usenet layer reaches for.
///
/// Upstream imports `lib/data/catalog/tmdb.dart` (a `Tmdb.get(path, query)`
/// static that its own Dio client serves) and `lib/data/updates/updater.dart`
/// (`Updater.instance.current`, the running version).
library;

import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../../app_config.dart';
import '../../metadata/tmdb.dart';

/// TMDB through the app's shared Dio, which attaches the API key and retries
/// TMDB's other host (see initDependencies).
class UsenetTmdb {
  UsenetTmdb._();

  static Future<Map<String, dynamic>> get(
    String path, [
    Map<String, String> query = const {},
  ]) async {
    final r = await GetIt.instance<Dio>().get<dynamic>(
      '${Tmdb.base}$path',
      queryParameters: query.isEmpty ? null : query,
    );
    final data = r.data;
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }
}

/// The running app's version, for the User-Agent the indexers and NZB
/// downloads send.
String get usenetAppVersion => kAppVersion;
