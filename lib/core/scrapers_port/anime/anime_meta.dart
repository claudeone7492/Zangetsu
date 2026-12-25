import 'dart:async';
import 'dart:convert';

import '../port_net.dart';

/// A trimmed stand-in for VyseTV's `Anime` (data/anime/anilist.dart): only
/// what its anime servers read — the ids, the three titles, the synonyms, the
/// year, the format and the start date. The app's own catalogue model does the
/// rest; this exists so the vendored server code keeps compiling as written.
class Anime {
  const Anime({
    required this.id,
    this.idMal,
    this.romaji = '',
    this.english = '',
    this.native = '',
    this.synonyms = const [],
    this.format = '',
    this.year,
    this.started,
    this.isAdult = false,
  });

  final int id;
  final int? idMal;
  final String romaji;
  final String english;
  final String native;
  final List<String> synonyms;

  /// TV, TV_SHORT, MOVIE, SPECIAL, OVA, ONA, MUSIC.
  final String format;
  final int? year;
  final DateTime? started;
  final bool isAdult;

  bool get isMovie => format == 'MOVIE';

  factory Anime.fromJson(Map<String, dynamic> j) {
    final t = (j['title'] as Map?) ?? const {};
    final start = j['startDate'] as Map?;
    return Anime(
      id: (j['id'] as num).toInt(),
      idMal: (j['idMal'] as num?)?.toInt(),
      romaji: '${t['romaji'] ?? ''}',
      english: '${t['english'] ?? ''}',
      native: '${t['native'] ?? ''}',
      synonyms: ((j['synonyms'] as List?) ?? const []).cast<String>(),
      format: '${j['format'] ?? ''}',
      year:
          (j['seasonYear'] as num?)?.toInt() ??
          (start?['year'] as num?)?.toInt(),
      started: (start?['year'] as num?) == null
          ? null
          : DateTime(
              (start!['year'] as num).toInt(),
              (start['month'] as num?)?.toInt() ?? 1,
              (start['day'] as num?)?.toInt() ?? 1,
            ),
      isAdult: j['isAdult'] == true,
    );
  }
}

class AniListException implements Exception {
  AniListException(this.message);
  final String message;
  @override
  String toString() => 'AniList: $message';
}

/// The one AniList call the anime servers make: a title's details by id.
class AniList {
  static const _url = 'https://graphql.anilist.co';

  static final _details = <int, Future<Anime>>{};

  static Future<Map<String, dynamic>> query(
    String query, [
    Map<String, dynamic> variables = const {},
  ]) async {
    for (var attempt = 0; ; attempt++) {
      final r = await netClient
          .post(
            Uri.parse(_url),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: json.encode({'query': query, 'variables': variables}),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 429 && attempt < 2) {
        final wait = int.tryParse(r.headers['retry-after'] ?? '') ?? 5;
        await Future<void>.delayed(Duration(seconds: wait.clamp(1, 60)));
        continue;
      }
      final body = json.decode(r.body);
      final errors = body is Map ? body['errors'] : null;
      if (r.statusCode != 200 || (errors is List && errors.isNotEmpty)) {
        final message = errors is List && errors.isNotEmpty
            ? '${(errors.first as Map)['message']}'
            : 'HTTP ${r.statusCode}';
        throw AniListException(message);
      }
      return (body as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    }
  }

  /// The title's ids and names, with the start date and format the servers
  /// match on.
  static Future<Anime> details(int id) =>
      _details[id] ??= query(_detailsQuery, {'id': id})
          .then((d) => Anime.fromJson(d['Media'] as Map<String, dynamic>))
          .catchError((Object e) {
            _details.remove(id);
            throw e;
          });

  static final _byMal = <int, Future<Anime?>>{};

  /// The title AniList keeps for a MyAnimeList id, or null when it has none
  /// (a film, a special the sources don't carry).
  static Future<Anime?> byMalId(int malId) => _byMal[malId] ??= _one(
    'query (\$m: Int) { Media(idMal: \$m, type: ANIME) { $_fields } }',
    {'m': malId},
  ).catchError((Object _) => null);

  static final _byTitle = <String, Future<Anime?>>{};

  /// The AniList title that best matches [title], as AniList's own search
  /// ranks it. Null when nothing matches.
  static Future<Anime?> searchOne(String title) {
    final key = title.trim().toLowerCase();
    if (key.isEmpty) return Future.value(null);
    return _byTitle[key] ??= _one(
      'query (\$s: String) { Page(perPage: 1) '
      '{ media(search: \$s, type: ANIME) { $_fields } } }',
      {'s': title},
    ).catchError((Object _) => null);
  }

  static Future<Anime?> _one(String q, Map<String, dynamic> variables) async {
    final data = await query(q, variables);
    final media = data['Page'] is Map
        ? ((data['Page'] as Map)['media'] as List?)?.firstOrNull
        : data['Media'];
    if (media is! Map) return null;
    return Anime.fromJson(media.cast<String, dynamic>());
  }

  static const _fields =
      'id idMal title { romaji english native } synonyms '
      'format seasonYear startDate { year month day } isAdult';

  static const _detailsQuery = '''
query (\$id: Int) {
  Media(id: \$id) {
    id
    idMal
    title { romaji english native }
    synonyms
    format
    seasonYear
    startDate { year month day }
    isAdult
  }
}''';
}
