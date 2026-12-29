import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Something the Seerr instance refused or couldn't answer, with a message fit
/// to show as-is.
class SeerrException implements Exception {
  const SeerrException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// One row of the instance's request list.
@immutable
class SeerrRequest {
  const SeerrRequest({
    required this.id,
    required this.mediaId,
    required this.mediaType,
    required this.status,
    this.title = '',
    this.posterPath,
  });

  /// The request's own id (what `/request/{id}` takes), not the media's.
  final int id;

  /// The TMDB id the request is for.
  final int mediaId;

  /// `movie` or `tv`.
  final String mediaType;

  /// The request's status code as the instance sends it.
  final int status;

  /// Named by a follow-up call to the title endpoint; empty when that failed,
  /// which still leaves a row worth showing.
  final String title;
  final String? posterPath;

  /// The request codes both products agree on: 1 pending, 2 approved,
  /// 3 declined, 4 failed, 5 completed.
  String get statusLabel => switch (status) {
    1 => 'Pending approval',
    2 => 'Approved',
    3 => 'Declined',
    4 => 'Failed',
    5 => 'Available',
    _ => 'Requested',
  };

  bool get isOpen => status == 1 || status == 2;

  SeerrRequest withTitle(String t, String? poster) => SeerrRequest(
    id: id,
    mediaId: mediaId,
    mediaType: mediaType,
    status: status,
    title: t,
    posterPath: poster,
  );

  static SeerrRequest? fromJson(Object? j) {
    if (j is! Map) return null;
    final media = j['media'];
    if (media is! Map) return null;
    final id = (j['id'] as num?)?.toInt();
    final mediaId = (media['tmdbId'] as num?)?.toInt();
    final type = '${media['mediaType'] ?? ''}';
    if (id == null || mediaId == null || mediaId == 0) return null;
    if (type != 'movie' && type != 'tv') return null;
    return SeerrRequest(
      id: id,
      mediaId: mediaId,
      mediaType: type,
      status: (j['status'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One hit of the search box: what a request can be made for.
@immutable
class SeerrResult {
  const SeerrResult({
    required this.mediaId,
    required this.mediaType,
    required this.title,
    this.year = '',
    this.posterPath,
  });

  /// The TMDB id, which is what `/request` posts.
  final int mediaId;
  final String mediaType;
  final String title;
  final String year;
  final String? posterPath;

  static SeerrResult? fromJson(Object? j) {
    if (j is! Map) return null;
    final type = '${j['mediaType'] ?? ''}';
    // People and collections come back from the same endpoint and cannot be
    // requested, so they are dropped rather than shown as dead rows.
    if (type != 'movie' && type != 'tv') return null;
    final id = (j['id'] as num?)?.toInt();
    if (id == null || id == 0) return null;
    final title = '${j['title'] ?? j['name'] ?? ''}'.trim();
    if (title.isEmpty) return null;
    final released = '${j['releaseDate'] ?? j['firstAirDate'] ?? ''}';
    return SeerrResult(
      mediaId: id,
      mediaType: type,
      title: title,
      year: released.length >= 4 ? released.substring(0, 4) : '',
      posterPath: '${j['posterPath'] ?? ''}'.startsWith('/')
          ? '${j['posterPath']}'
          : null,
    );
  }
}

/// Overseerr and Jellyseerr speak the same API, so one client covers both.
///
/// This talks to the instance with an API key, which the user makes in the
/// instance's own settings page: the key is what can list every request and
/// make one, where a browser session would need the password flow VyseTV
/// carries (Plex, Jellyfin, local, quick connect).
class SeerrClient {
  SeerrClient({required String baseUrl, required this.apiKey, Dio? dio})
    : baseUrl = normalize(baseUrl),
      _dio = dio ?? Dio();

  final String baseUrl;
  final String apiKey;
  final Dio _dio;

  /// The titles fetched for request rows, so a list of twenty costs at most
  /// twenty follow-ups once and none after a refresh.
  final Map<String, (String, String?)> _titles = {};

  /// A base URL as the instance expects it: a scheme when the user typed a
  /// bare host, and no trailing slash.
  static String normalize(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return s;
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /// The instance's own poster proxy, or null when the row has no artwork.
  String? posterUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    return '$baseUrl/image/tmdb$path';
  }

  Map<String, String> get _headers => {
    'X-Api-Key': apiKey,
    'Accept': 'application/json',
  };

  /// Whether the address and key work: the request list needs both, so one
  /// item read is the cheapest honest check.
  Future<void> ping() async => requests(take: 1);

  /// The instance's requests, newest first, with each title filled in.
  Future<List<SeerrRequest>> requests({int take = 20}) async {
    final body = await _get(
      '/api/v1/request',
      query: {'take': take, 'sort': 'added', 'filter': 'all'},
    );
    final results = body['results'];
    if (results is! List) return const [];
    final out = <SeerrRequest>[];
    for (final raw in results) {
      final r = SeerrRequest.fromJson(raw);
      if (r == null) continue;
      final (title, poster) = await _title(r.mediaId, r.mediaType);
      out.add(r.withTitle(title, poster));
    }
    return out;
  }

  /// Titles matching [query], requestable ones only.
  Future<List<SeerrResult>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final body = await _get(
      '/api/v1/search',
      query: {'query': q, 'page': 1, 'language': 'en'},
    );
    final results = body['results'];
    if (results is! List) return const [];
    return [
      for (final raw in results) ?SeerrResult.fromJson(raw),
    ];
  }

  /// Asks for [mediaId]. Every season is asked for by default, which is what
  /// a "request this show" button means to someone tapping it.
  Future<int> request({
    required int mediaId,
    required String mediaType,
    bool allSeasons = true,
  }) async {
    final body = await _post('/api/v1/request', {
      'mediaType': mediaType,
      'mediaId': mediaId,
      if (mediaType == 'tv') 'seasons': allSeasons ? 'all' : [1],
    });
    final id = (body['id'] as num?)?.toInt();
    if (id == null) throw const SeerrException('The instance did not confirm the request.');
    return id;
  }

  Future<(String, String?)> _title(int tmdbId, String mediaType) async {
    final key = '$mediaType:$tmdbId';
    if (_titles[key] case final hit?) return hit;
    try {
      final body = await _get(
        '/api/v1/${mediaType == 'tv' ? 'tv' : 'movie'}/$tmdbId',
      );
      final title = '${mediaType == 'tv' ? body['name'] ?? body['title'] : body['title'] ?? body['name'] ?? ''}'.trim();
      final poster = '${body['posterPath'] ?? ''}'.startsWith('/')
          ? '${body['posterPath']}'
          : null;
      final made = (title.isEmpty ? 'TMDB #$tmdbId' : title, poster);
      _titles[key] = made;
      return made;
    } on SeerrException {
      // A missing title is not a missing request: the row still shows.
      final made = ('TMDB #$tmdbId', null);
      _titles[key] = made;
      return made;
    }
  }

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, Object?>? query,
  }) async {
    try {
      final res = await _dio.getUri<Object?>(
        Uri.parse('$baseUrl$path').replace(queryParameters: {
          if (query != null)
            for (final e in query.entries) e.key: '${e.value}',
        }),
        options: Options(
          headers: _headers,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      return _decode(res.statusCode, res.data);
    } on DioException catch (e) {
      throw SeerrException(_networkMessage(e));
    }
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, Object?> body) async {
    try {
      final res = await _dio.postUri<Object?>(
        Uri.parse('$baseUrl$path'),
        data: body,
        options: Options(
          headers: {..._headers, 'Content-Type': 'application/json'},
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      return _decode(res.statusCode, res.data);
    } on DioException catch (e) {
      throw SeerrException(_networkMessage(e));
    }
  }

  Map<String, dynamic> _decode(int? status, Object? data) {
    final text = data is String ? data : (data == null ? '' : jsonEncode(data));
    Map<String, dynamic> body = const {};
    if (text.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) body = Map<String, dynamic>.from(decoded);
      } catch (_) {
        // A non-JSON answer means the address is not a Seerr instance.
        if (status != null && status >= 200 && status < 300) {
          throw const SeerrException(
            'That address answered, but not like Overseerr or Jellyseerr.',
          );
        }
      }
    }
    if (status == 401 || status == 403) {
      throw const SeerrException('The API key was refused.');
    }
    if (status != null && (status < 200 || status >= 300)) {
      final message = body['message'];
      throw SeerrException(
        message is String && message.trim().isNotEmpty
            ? message.trim()
            : 'The instance answered $status.',
      );
    }
    return body;
  }

  String _networkMessage(DioException e) => switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout => "That instance didn't answer in time.",
    DioExceptionType.connectionError => "Couldn't reach that instance.",
    _ => 'That instance could not be reached.',
  };
}
