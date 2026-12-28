// AES-256-CBC decoder for paste.sh blobs, which some IPTV portals hand out in
// place of a plain playlist URL.
//
// paste.sh stores ciphertext as `Salted__` + 8-byte salt + ciphertext, base64.
// Key/IV are derived from `id + serverkey + clientkey + "https://paste.sh"`
// with PBKDF2-HMAC-SHA512 (one iteration -> 32-byte key + 16-byte IV); older
// pastes use OpenSSL EVP_BytesToKey (MD5). Both are tried, in that order.
//
// Ported from VyseTV 1.1.8 (`services/iptv/pastesh_decryptor.dart`), logic
// intact. The fetch is injectable so the crypto is testable on its own.

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as cr;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pointycastle/export.dart' as pc;

const String _pasteShSaltSuffix = 'https://paste.sh';

const String _userAgent =
    'Mozilla/5.0 (Linux; Android 11) AppleWebKit/537.36 (KHTML, like Gecko)';

/// Whether [url] is a paste.sh link this may be able to open: a paste URL
/// carrying its `#clientkey` fragment.
bool isPasteShUrl(String url) {
  final at = url.indexOf('#');
  if (at <= 0) return false;
  return Uri.tryParse(url.substring(0, at))?.host == 'paste.sh';
}

/// Fetches the paste's text, or null when it cannot be read.
typedef PasteFetch = Future<String?> Function(String url);

abstract final class PasteShDecryptor {
  /// [urlWithHash] must include the `#clientkey` fragment. Answers the
  /// decrypted plaintext, or '' on any failure.
  static Future<String> decrypt(String urlWithHash, {PasteFetch? fetch}) async {
    final hashIdx = urlWithHash.indexOf('#');
    if (hashIdx <= 0) return '';
    final baseUrl = urlWithHash.substring(0, hashIdx);
    final clientKey = urlWithHash.substring(hashIdx + 1);
    final id = baseUrl.substring(baseUrl.lastIndexOf('/') + 1);
    return decryptPasteUrl(
      baseUrl: baseUrl,
      id: id,
      clientKey: clientKey,
      fetch: fetch ?? _httpGetText,
    );
  }

  /// The same, with the pieces supplied instead of parsed.
  static Future<String> decryptPasteUrl({
    required String baseUrl,
    required String id,
    required String clientKey,
    required PasteFetch fetch,
  }) async {
    final raw = await fetch('$baseUrl.txt');
    if (raw == null || raw.isEmpty) return '';
    return decryptBlob(
      pasteText: raw,
      id: id,
      clientKey: clientKey,
    );
  }

  /// Decrypts [pasteText] (its first line the server key, the rest the base64
  /// blob), given the paste's [id] and [clientKey].
  static String decryptBlob({
    required String pasteText,
    required String id,
    required String clientKey,
  }) {
    final lines = pasteText.split('\n');
    if (lines.isEmpty) return '';
    final serverKey = lines.first.trim();
    final b64 = lines.skip(1).join().trim();
    if (b64.isEmpty) return '';

    final Uint8List cipherBytes;
    try {
      cipherBytes = base64.decode(b64);
    } catch (_) {
      return '';
    }
    if (cipherBytes.length < 17) return '';

    final salt = cipherBytes.sublist(8, 16);
    final ct = cipherBytes.sublist(16);
    final passBytes = utf8.encode('$id$serverKey$clientKey$_pasteShSaltSuffix');

    try {
      final keyIv = _pbkdf2HmacSha512(passBytes, salt);
      final out = _aesCbcDecrypt(ct, keyIv.sublist(0, 32), keyIv.sublist(32, 48));
      if (out.isNotEmpty) return out;
    } catch (e) {
      debugPrint('paste.sh: PBKDF2 path failed: $e');
    }

    try {
      final pair = _evpBytesToKey(passBytes, salt);
      final out = _aesCbcDecrypt(ct, pair.$1, pair.$2);
      if (out.isNotEmpty) return out;
    } catch (e) {
      debugPrint('paste.sh: EVP path failed: $e');
    }

    return '';
  }

  static String _aesCbcDecrypt(Uint8List ct, Uint8List key, Uint8List iv) {
    final params =
        pc.PaddedBlockCipherParameters<pc.ParametersWithIV<pc.KeyParameter>, Null>(
          pc.ParametersWithIV(pc.KeyParameter(key), iv),
          null,
        );
    final cipher = pc.PaddedBlockCipher('AES/CBC/PKCS7')..init(false, params);
    return utf8.decode(cipher.process(ct), allowMalformed: true);
  }

  static Uint8List _pbkdf2HmacSha512(Uint8List password, Uint8List salt) {
    final pbkdf2 = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA512Digest(), 128))
      ..init(pc.Pbkdf2Parameters(salt, 1, 48));
    return pbkdf2.process(password);
  }

  static (Uint8List, Uint8List) _evpBytesToKey(
    Uint8List password,
    Uint8List salt,
  ) {
    final out = BytesBuilder();
    var prev = const <int>[];
    while (out.length < 48) {
      prev = cr.md5.convert([...prev, ...password, ...salt]).bytes;
      out.add(prev);
    }
    final all = out.toBytes();
    return (
      Uint8List.fromList(all.sublist(0, 32)),
      Uint8List.fromList(all.sublist(32, 48)),
    );
  }

  static Future<String?> _httpGetText(String url) async {
    try {
      final r = await Dio().get<String>(
        url,
        options: Options(
          responseType: ResponseType.plain,
          headers: {'User-Agent': _userAgent},
          receiveTimeout: const Duration(seconds: 12),
        ),
      );
      final body = r.data;
      return body == null || body.isEmpty ? null : body;
    } catch (e) {
      debugPrint('paste.sh: GET failed: $e');
      return null;
    }
  }
}
