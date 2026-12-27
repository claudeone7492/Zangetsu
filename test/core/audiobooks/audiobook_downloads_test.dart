import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/audiobooks/audiobook_downloads.dart';
import 'package:watch_app/core/audiobooks/audiobook_model.dart';

/// Real sockets: the test binding otherwise answers every request with a 400.
class _Real extends HttpOverrides {}

/// Serves sound for every chapter except the one with `gone` in its path, which
/// answers with a page — as a dead link on a scraper really does.
Future<HttpServer> soundServer() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((req) async {
    final gone = req.uri.path.contains('gone');
    req.response
      ..headers.contentType = gone
          ? ContentType.html
          : ContentType('audio', 'mpeg')
      ..add(gone ? '<html>gone</html>'.codeUnits : List.filled(4000, 7));
    await req.response.close();
  });
  return server;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late HttpServer server;
  late AudiobookDownloads downloads;

  final book = Audiobook(
    uuid: 'u1',
    audioBookId: 'a1',
    dynamicSlugId: 's1',
    title: 'He Who: Fights?',
    coverImage: '',
    source: 'x',
    pageUrl: 'https://books.test/1',
  );

  List<AudiobookChapter> chapters(String at) => [
    AudiobookChapter(title: 'Opening', url: '$at/1.mp3'),
    AudiobookChapter(title: 'Two / Three', url: '$at/2.M4B?t=9'),
    AudiobookChapter(title: 'Lost', url: '$at/gone'),
    AudiobookChapter(title: 'Last', url: '$at/4.mp3'),
  ];

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('books');
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  setUp(() async {
    HttpOverrides.global = _Real();
    server = await soundServer();
    AudiobookDownloads.debugBaseDir = dir.path;
    if (Hive.isBoxOpen(AudiobookDownloads.boxName)) {
      await Hive.box<Map>(AudiobookDownloads.boxName).clear();
    }
    downloads = AudiobookDownloads(maxAttempts: 1);
    AudiobookDownloads.instance = downloads;
    await downloads.initialize();
  });

  tearDown(() async {
    await server.close(force: true);
    AudiobookDownloads.debugBaseDir = null;
  });

  Future<void> settle() async {
    for (var i = 0; i < 400; i++) {
      final busy = downloads.items.any(
        (d) =>
            d.state == AudiobookDownloadState.queued ||
            d.state == AudiobookDownloadState.running,
      );
      if (!busy) return;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    fail('the queue never emptied');
  }

  test('a chapter is one numbered file in the book folder', () async {
    final at = 'http://127.0.0.1:${server.port}';
    expect(await downloads.downloadBook(book, chapters(at), which: [0, 1]), 2);
    await settle();

    final saved = downloads.savedBooks()['u1']!;
    expect([for (final s in saved) s.chapter], [0, 1]);
    final names = [
      for (final s in saved) s.path.split(Platform.pathSeparator).last,
    ];
    expect(names[0], '01 - Opening.mp3');
    expect(names[1], allOf(startsWith('02 - Two'), endsWith('.m4b')));
    expect(File(saved.first.path).lengthSync(), 4000);
    expect(File(saved.first.path).parent.path, File(saved[1].path).parent.path);
    expect(File(saved.first.path).parent.parent.path, endsWith('Audiobooks'));
    expect(saved[0].state, AudiobookDownloadState.done);
  });

  test('the same chapter is never asked for twice', () async {
    final at = 'http://127.0.0.1:${server.port}';
    expect(await downloads.downloadBook(book, chapters(at), which: [0]), 1);
    await settle();

    expect(await downloads.downloadBook(book, chapters(at), which: [0]), 0);
  });

  test('a dead chapter fails with the reason, and only that one', () async {
    final at = 'http://127.0.0.1:${server.port}';
    await downloads.downloadBook(book, chapters(at), which: [0, 2]);
    await settle();

    final saved = downloads.savedBooks()['u1']!;
    final lost = saved.firstWhere((s) => s.chapter == 2);
    expect(saved.firstWhere((s) => s.chapter == 0).done, isTrue);
    expect(lost.state, AudiobookDownloadState.failed);
    expect(lost.error, contains('chapter 3'));
    expect(lost.path, isEmpty);
  });

  test(
    'a book lists every chapter, here or not, so next keeps walking',
    () async {
      final at = 'http://127.0.0.1:${server.port}';
      await downloads.downloadBook(book, chapters(at), which: [0, 1]);
      await settle();

      final list = downloads.chaptersOf(downloads.savedBooks()['u1']!);
      expect(list, hasLength(4));
      expect(
        [list[0].title, list[3].title, list[3].url],
        ['Opening', 'Chapter 4', ''],
      );
      expect(list[0].url, endsWith('01 - Opening.mp3'));
    },
  );

  test(
    'the book survives its chapters, so it reopens with no network',
    () async {
      final at = 'http://127.0.0.1:${server.port}';
      await downloads.downloadBook(book, chapters(at), which: [0]);
      await settle();

      final reopened = AudiobookDownloads(maxAttempts: 1);
      AudiobookDownloads.instance = reopened;
      await reopened.initialize();
      final saved = reopened.savedBooks()['u1']!.first;
      expect(reopened.bookOf(saved)?.title, 'He Who: Fights?');
      expect(saved.state, AudiobookDownloadState.done);
    },
  );

  test('removing the last chapter removes the folder it made', () async {
    final at = 'http://127.0.0.1:${server.port}';
    await downloads.downloadBook(book, chapters(at), which: [0]);
    await settle();
    final saved = downloads.savedBooks()['u1']!.first;
    final folder = File(saved.path).parent;
    expect(folder.existsSync(), isTrue);

    await downloads.remove(saved);

    expect(downloads.savedBooks(), isEmpty);
    expect(folder.existsSync(), isFalse);
    expect(File(saved.path).existsSync(), isFalse);
  });

  test(
    'a chapter interrupted by a kill is asked for again, not called done',
    () async {
      await Hive.box<Map>(AudiobookDownloads.boxName).put('u1#0', {
        'book': 'u1',
        'chapter': 0,
        'chapters': 1,
        'title': 'Opening',
        'url': 'http://127.0.0.1:1/0.mp3',
        'state': AudiobookDownloadState.running.name,
      });

      final reopened = AudiobookDownloads(maxAttempts: 1);
      AudiobookDownloads.instance = reopened;
      await reopened.initialize();

      final item = reopened.items.single;
      expect(item.state, AudiobookDownloadState.failed);
      expect(item.error, 'interrupted');
    },
  );
}
