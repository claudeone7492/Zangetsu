import 'package:dio/dio.dart';

import 'debrid_provider.dart';
import 'debrid_result.dart';
import 'magnet_hash.dart';

/// AllDebrid REST API (`https://api.alldebrid.com`).
///
/// Every endpoint answers `{status: 'success'|'error', data: {...}}` and takes
/// the aPIN as `Authorization: Bearer <key>`. Torrent state is a numeric
/// `statusCode` where 4 means ready and anything above it is dead.
class AllDebridClient implements DebridClient {
  AllDebridClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: kBase,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  static const kBase = 'https://api.alldebrid.com';
  static const _name = 'AllDebrid';
  static const _agent = 'watch_app';

  final Dio _dio;

  @override
  DebridService get service => DebridService.allDebrid;

  Options _auth(String token) => Options(
    headers: {'Authorization': 'Bearer $token'},
    contentType: Headers.formUrlEncodedContentType,
  );

  @override
  Future<bool> validateToken(String token) async {
    try {
      final r = await _dio.get<Map<String, dynamic>>(
        '/v4/user',
        queryParameters: {'agent': _agent, 'apikey': token},
      );
      return _data(r)['user'] is Map;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) return false;
      // A 200 carrying `{status: error}` still means "this key is no good".
      if (e.response?.data is Map &&
          (e.response!.data as Map)['status'] == 'error') {
        return false;
      }
      throw DebridException.fromDio(e, _name);
    } on DebridException {
      return false;
    }
  }

  @override
  Future<DebridResolved> resolve(
    String uri, {
    required String token,
    required Duration timeout,
    bool requireCached = false,
    void Function(String phase)? onPhase,
  }) async {
    onPhase?.call(service.phaseLabel);
    final hash = parseMagnetHash(uri);

    if (requireCached && hash != null && !await _isInstant(hash, token)) {
      throw const DebridException(
        DebridFailure.notCached,
        'Not cached on AllDebrid.',
        serviceName: _name,
      );
    }

    final magnetId = await _upload(uri, token);
    final deadline = DateTime.now().add(timeout);
    var status = '';
    while (DateTime.now().isBefore(deadline)) {
      final mag = await _status(magnetId, token);
      status = (mag['status'] as String?) ?? '';
      final code = (mag['statusCode'] as num?)?.toInt() ?? -1;
      if (code == 4) break;
      if (code >= 5) {
        throw DebridException(
          DebridFailure.error,
          'AllDebrid could not fetch this torrent: $status.',
          serviceName: _name,
        );
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    final links = await _files(magnetId, token);
    final pick = pickLargestVideo(links);
    if (pick == null) {
      throw const DebridException(
        DebridFailure.unsupported,
        'No video file in this torrent.',
        serviceName: _name,
      );
    }
    final url = await _unlock(pick.id, token);
    return DebridResolved(url: url, filename: pick.name, bytes: pick.bytes);
  }

  /// An instant-check is AllDebrid's cache probe: one call for the hash, no
  /// torrent upload.
  Future<bool> _isInstant(String hash, String token) async {
    try {
      final r = await _dio.get<Map<String, dynamic>>(
        '/v4/magnet/instant',
        queryParameters: {'agent': _agent, 'apikey': token, 'magnets[]': hash},
      );
      final mags = _data(r)['magnets'];
      if (mags is! List) return false;
      for (final m in mags) {
        if (m is Map && m['instant'] == true) return true;
      }
      return false;
    } on DioException catch (e) {
      throw DebridException.fromDio(e, _name);
    }
  }

  Future<String> _upload(String uri, String token) async {
    try {
      final r = looksLikeTorrentFileUrl(uri)
          ? await _uploadFile(uri, token)
          : await _dio.post<Map<String, dynamic>>(
              '/v4/magnet/upload',
              data: {'magnets[]': uri, 'agent': _agent},
              options: _auth(token),
            );
      final mags = _data(r)['magnets'];
      if (mags is! List || mags.isEmpty || mags.first is! Map) {
        throw const DebridException(
          DebridFailure.error,
          'AllDebrid accepted the magnet but returned no id.',
          serviceName: _name,
        );
      }
      final first = Map<String, dynamic>.from(mags.first as Map);
      final err = first['error'];
      if (err is Map) {
        throw DebridException(
          DebridFailure.error,
          'AllDebrid: ${err['code']} ${err['message'] ?? ''}'.trim(),
          serviceName: _name,
        );
      }
      final id = first['id'];
      if (id == null) {
        throw const DebridException(
          DebridFailure.error,
          'AllDebrid returned no magnet id.',
          serviceName: _name,
        );
      }
      return '$id';
    } on DebridException {
      rethrow;
    } on DioException catch (e) {
      throw DebridException.fromDio(e, _name);
    }
  }

  Future<Response<Map<String, dynamic>>> _uploadFile(
    String uri,
    String token,
  ) async {
    final file = await _dio.get<List<int>>(
      uri,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = file.data;
    if (bytes == null || bytes.isEmpty) {
      throw const DebridException(
        DebridFailure.unsupported,
        'Empty .torrent file.',
        serviceName: _name,
      );
    }
    return _dio.post<Map<String, dynamic>>(
      '/v4/magnet/upload/file',
      data: FormData.fromMap({
        'files[]': MultipartFile.fromBytes(bytes, filename: 'file.torrent'),
        'agent': _agent,
      }),
      options: _auth(token),
    );
  }

  Future<Map<String, dynamic>> _status(String id, String token) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/v4.1/magnet/status',
        data: {'id': id},
        options: _auth(token),
      );
      final mags = _data(r)['magnets'];
      if (mags is List) {
        if (mags.isEmpty || mags.first is! Map) return const {};
        return Map<String, dynamic>.from(mags.first as Map);
      }
      if (mags is Map) return Map<String, dynamic>.from(mags);
      return const {};
    } on DioException catch (e) {
      throw DebridException.fromDio(e, _name);
    }
  }

  Future<List<DebridFile>> _files(String id, String token) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/v4/magnet/files',
        data: {'id[]': id},
        options: _auth(token),
      );
      final mags = _data(r)['magnets'];
      if (mags is! List || mags.isEmpty || mags.first is! Map) return const [];
      final tree = (mags.first as Map)['files'];
      if (tree is! List) return const [];
      final flat = <DebridFile>[];
      _flatten(tree, '', flat);
      return flat;
    } on DioException catch (e) {
      throw DebridException.fromDio(e, _name);
    }
  }

  /// Their file tree nests folders under `e` and leaves files as `{n,s,l}`.
  void _flatten(List<dynamic> nodes, String prefix, List<DebridFile> out) {
    for (final node in nodes) {
      if (node is! Map) continue;
      final name = (node['n'] as String?) ?? '';
      final path = prefix.isEmpty ? name : '$prefix/$name';
      final children = node['e'];
      if (children is List) {
        _flatten(children, path, out);
      } else {
        final link = (node['l'] as String?) ?? '';
        if (link.isEmpty) continue;
        out.add(
          DebridFile(
            id: link,
            path: path,
            bytes: (node['s'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    }
  }

  Future<String> _unlock(String link, String token) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/v4/link/unlock',
        data: {'link': link},
        options: _auth(token),
      );
      final data = _data(r);
      final url = data['link'] as String?;
      if (url == null || url.isEmpty) {
        throw const DebridException(
          DebridFailure.error,
          'AllDebrid returned no download link.',
          serviceName: _name,
        );
      }
      return url;
    } on DioException catch (e) {
      throw DebridException.fromDio(e, _name);
    }
  }

  /// Unwraps the `{status, data}` envelope; an `error` becomes a
  /// [DebridException] carrying AllDebrid's own code and message.
  Map<String, dynamic> _data(Response<Map<String, dynamic>> r) {
    final body = r.data ?? const <String, dynamic>{};
    if (body['status'] == 'error' || body['error'] != null) {
      final err = body['error'];
      final detail = err is Map
          ? '${err['code'] ?? ''} ${err['message'] ?? ''}'.trim()
          : '$err';
      final kind = err is Map && '${err['code']}'.contains('AUTH')
          ? DebridFailure.auth
          : DebridFailure.error;
      throw DebridException(kind, 'AllDebrid: $detail', serviceName: _name);
    }
    final data = body['data'];
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }
}
