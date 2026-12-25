import 'package:dio/dio.dart';

import 'debrid_provider.dart';
import 'debrid_result.dart';
import 'magnet_hash.dart';

/// Premiumize REST API (`https://www.premiumize.me/api`).
///
/// Auth rides in the body (or query string) as `apikey`. A cached torrent is
/// resolved in one call by `transfer/directdl`; anything else has to become a
/// transfer, finish, and then be walked folder by folder.
class PremiumizeClient implements DebridClient {
  PremiumizeClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: kBase,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  static const kBase = 'https://www.premiumize.me/api';
  static const _name = 'Premiumize';

  final Dio _dio;

  Options get _form => Options(contentType: Headers.formUrlEncodedContentType);

  @override
  DebridService get service => DebridService.premiumize;

  @override
  Future<bool> validateToken(String token) async {
    try {
      final r = await _dio.get<Map<String, dynamic>>(
        '/account/info',
        queryParameters: {'apikey': token},
      );
      return r.data?['status'] == 'success';
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) return false;
      throw DebridException.fromDio(e, _name);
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

    if (requireCached && hash != null && !await _isCached(hash, token)) {
      throw const DebridException(
        DebridFailure.notCached,
        'Not cached on Premiumize.',
        serviceName: _name,
      );
    }

    final files = await _directDownload(uri, token);
    if (files.isNotEmpty) return _pick(files);

    final folderId = await _createTransfer(uri, token, timeout);
    final walked = <DebridFile>[];
    await _walkFolder(folderId, '', walked, token);
    if (walked.isEmpty) {
      throw const DebridException(
        DebridFailure.unsupported,
        'No video file in this torrent.',
        serviceName: _name,
      );
    }
    return _pick(walked);
  }

  DebridResolved _pick(List<DebridFile> files) {
    final pick = pickLargestVideo(files);
    if (pick == null) {
      throw const DebridException(
        DebridFailure.unsupported,
        'No video file in this torrent.',
        serviceName: _name,
      );
    }
    return DebridResolved(url: pick.id, filename: pick.name, bytes: pick.bytes);
  }

  Future<bool> _isCached(String hash, String token) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/cache/check',
        data: {'apikey': token, 'items[]': hash},
        options: _form,
      );
      final response = r.data?['response'];
      if (response is List) return response.contains(true);
      return false;
    } on DioException catch (e) {
      throw DebridException.fromDio(e, _name);
    }
  }

  /// Cached torrents come back whole, with a playable link per file.
  Future<List<DebridFile>> _directDownload(String uri, String token) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/transfer/directdl',
        data: {'apikey': token, 'src': uri},
        options: _form,
      );
      final body = r.data ?? const <String, dynamic>{};
      if (body['status'] != 'success') return const [];
      return _filesOf(body['content']);
    } on DioException catch (e) {
      // An uncached magnet is not an error here; the transfer path handles it.
      final code = e.response?.statusCode;
      if (code != null && code >= 500) {
        throw DebridException.fromDio(e, _name);
      }
      return const [];
    }
  }

  Future<String> _createTransfer(
    String uri,
    String token,
    Duration timeout,
  ) async {
    final created = await _post('/transfer/create', {
      'apikey': token,
      'src': uri,
    });
    final id = created['id'] as String?;
    if (id == null) {
      throw const DebridException(
        DebridFailure.error,
        'Premiumize accepted the magnet but returned no transfer id.',
        serviceName: _name,
      );
    }

    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final list = await _post('/transfer/list', {'apikey': token});
      final transfers = list['transfers'];
      if (transfers is! List) continue;
      Map<String, dynamic>? mine;
      for (final t in transfers) {
        if (t is Map && '${t['id']}' == id) {
          mine = Map<String, dynamic>.from(t);
          break;
        }
      }
      if (mine == null) {
        throw const DebridException(
          DebridFailure.error,
          'Premiumize lost the transfer.',
          serviceName: _name,
        );
      }
      final status = '${mine['status']}';
      if (status == 'finished' || status == 'seeding') {
        final folder = mine['folder_id'];
        if (folder == null) {
          throw const DebridException(
            DebridFailure.error,
            'Premiumize finished without a folder.',
            serviceName: _name,
          );
        }
        return '$folder';
      }
      if (status == 'error' || status == 'deleted' || status == 'banned') {
        throw DebridException(
          DebridFailure.error,
          'Premiumize could not fetch this torrent ($status).',
          serviceName: _name,
        );
      }
    }

    throw const DebridException(
      DebridFailure.timeout,
      'Premiumize timed out waiting for this torrent.',
      serviceName: _name,
    );
  }

  Future<void> _walkFolder(
    String folderId,
    String prefix,
    List<DebridFile> out,
    String token,
  ) async {
    final body = await _post('/folder/list', {'apikey': token, 'id': folderId});
    final content = body['content'];
    if (content is! List) return;
    for (final raw in content) {
      if (raw is! Map) continue;
      final node = Map<String, dynamic>.from(raw);
      final name = (node['name'] as String?) ?? '';
      final path = prefix.isEmpty ? name : '$prefix/$name';
      if ('${node['type']}' == 'folder') {
        await _walkFolder('${node['id']}', path, out, token);
      } else {
        final link = '${node['link'] ?? ''}';
        if (link.isEmpty) continue;
        out.add(
          DebridFile(
            id: link,
            path: path,
            bytes: (node['size'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    }
  }

  List<DebridFile> _filesOf(Object? content) {
    if (content is! List) return const [];
    final out = <DebridFile>[];
    for (final raw in content) {
      if (raw is! Map) continue;
      final node = Map<String, dynamic>.from(raw);
      final path = '${node['path'] ?? node['name'] ?? ''}'.replaceFirst(
        RegExp('^/'),
        '',
      );
      final stream = '${node['stream_link'] ?? ''}';
      final link = stream.startsWith('http') ? stream : '${node['link'] ?? ''}';
      if (path.isEmpty || !link.startsWith('http')) continue;
      out.add(
        DebridFile(
          id: link,
          path: path,
          bytes: (node['size'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    return out;
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        path,
        data: body,
        options: _form,
      );
      final data = r.data ?? const <String, dynamic>{};
      if (data['status'] != 'success') {
        throw DebridException(
          DebridFailure.error,
          'Premiumize: ${data['message'] ?? 'request failed'}',
          serviceName: _name,
        );
      }
      return data;
    } on DebridException {
      rethrow;
    } on DioException catch (e) {
      throw DebridException.fromDio(e, _name);
    }
  }
}
