import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as cr;
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/export.dart' as pc;
import 'package:watch_app/core/live/pastesh_decryptor.dart';

/// Encrypts [plain] the way paste.sh's modern layout does, so the decryptor
/// is exercised against a blob it did not produce itself.
String _pasteBlob({
  required String id,
  required String serverKey,
  required String clientKey,
  required String plain,
  bool legacyEvp = false,
}) {
  final salt = Uint8List.fromList(List<int>.generate(8, (i) => i + 1));
  final password = utf8.encode('${id}${serverKey}${clientKey}https://paste.sh');
  final Uint8List key;
  final Uint8List iv;
  if (legacyEvp) {
    final out = BytesBuilder();
    var prev = const <int>[];
    while (out.length < 48) {
      prev = cr.md5.convert([...prev, ...password, ...salt]).bytes;
      out.add(prev);
    }
    final all = out.toBytes();
    key = Uint8List.fromList(all.sublist(0, 32));
    iv = Uint8List.fromList(all.sublist(32, 48));
  } else {
    final pbkdf2 = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA512Digest(), 128))
      ..init(pc.Pbkdf2Parameters(salt, 1, 48));
    final keyIv = pbkdf2.process(Uint8List.fromList(password));
    key = keyIv.sublist(0, 32);
    iv = keyIv.sublist(32, 48);
  }
  final cipher = pc.PaddedBlockCipher('AES/CBC/PKCS7')
    ..init(
      true,
      pc.PaddedBlockCipherParameters<pc.ParametersWithIV<pc.KeyParameter>, Null>(
        pc.ParametersWithIV(pc.KeyParameter(key), iv),
        null,
      ),
    );
  final ct = cipher.process(Uint8List.fromList(utf8.encode(plain)));
  final blob = base64.encode([...utf8.encode('Salted__'), ...salt, ...ct]);
  return '$serverKey\n$blob';
}

void main() {
  const id = 'abc123';
  const serverKey = 'srv-key';
  const clientKey = 'cli-key';
  const playlist = '#EXTM3U\n#EXTINF:-1,One\nhttp://stream.test/1.m3u8\n';

  group('isPasteShUrl', () {
    test('a paste.sh link with a client key is one', () {
      expect(isPasteShUrl('https://paste.sh/abc123#cli-key'), isTrue);
    });

    test('a link without the fragment, or another host, is not', () {
      expect(isPasteShUrl('https://paste.sh/abc123'), isFalse);
      expect(isPasteShUrl('https://example.test/abc123#k'), isFalse);
      expect(isPasteShUrl('nonsense'), isFalse);
    });
  });

  group('decryptBlob', () {
    test('a modern blob (PBKDF2-HMAC-SHA512) comes back whole', () {
      final blob = _pasteBlob(
        id: id,
        serverKey: serverKey,
        clientKey: clientKey,
        plain: playlist,
      );
      expect(
        PasteShDecryptor.decryptBlob(
          pasteText: blob,
          id: id,
          clientKey: clientKey,
        ),
        playlist,
      );
    });

    test('a legacy blob (EVP_BytesToKey) still opens', () {
      final blob = _pasteBlob(
        id: id,
        serverKey: serverKey,
        clientKey: clientKey,
        plain: playlist,
        legacyEvp: true,
      );
      expect(
        PasteShDecryptor.decryptBlob(
          pasteText: blob,
          id: id,
          clientKey: clientKey,
        ),
        playlist,
      );
    });

    test('the wrong client key does not produce the playlist', () {
      final blob = _pasteBlob(
        id: id,
        serverKey: serverKey,
        clientKey: clientKey,
        plain: playlist,
      );
      final out = PasteShDecryptor.decryptBlob(
        pasteText: blob,
        id: id,
        clientKey: 'wrong',
      );
      expect(out, isNot(playlist));
    });

    test('junk answers nothing rather than throwing', () {
      expect(
        PasteShDecryptor.decryptBlob(
          pasteText: 'key\nnot base64 at all!!',
          id: id,
          clientKey: clientKey,
        ),
        '',
      );
      expect(
        PasteShDecryptor.decryptBlob(
          pasteText: 'key\n',
          id: id,
          clientKey: clientKey,
        ),
        '',
      );
      expect(PasteShDecryptor.decryptBlob(pasteText: '', id: id, clientKey: clientKey), '');
    });
  });

  test('decrypt pieces a URL apart and fetches its .txt', () async {
    final blob = _pasteBlob(
      id: id,
      serverKey: serverKey,
      clientKey: clientKey,
      plain: playlist,
    );
    final asked = <String>[];
    final out = await PasteShDecryptor.decrypt(
      'https://paste.sh/$id#$clientKey',
      fetch: (url) async {
        asked.add(url);
        return blob;
      },
    );
    expect(asked, ['https://paste.sh/$id.txt']);
    expect(out, playlist);
  });

  test('an unreadable paste answers nothing', () async {
    expect(
      await PasteShDecryptor.decrypt(
        'https://paste.sh/$id#$clientKey',
        fetch: (_) async => null,
      ),
      '',
    );
  });
}
