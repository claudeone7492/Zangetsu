import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_download_store.dart';
import 'package:watch_app/features/music/music_downloads_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  DownloadItem item(String id, {String? path, DownloadStatus? status}) {
    final it = DownloadItem(
      id: 'music:$id',
      title: 'Nikes $id',
      url: id,
      kind: DownloadKind.music,
      detail: 'Frank Ocean',
      path: path,
    );
    if (status != null) it.status = status;
    return it;
  }

  Future<void> pump(
    WidgetTester tester, {
    required List<DownloadItem> items,
    void Function(List<DownloadItem>, int)? onPlay,
    Future<void> Function(DownloadItem)? onDelete,
    Future<void> Function(DownloadItem)? onRetry,
    Future<void> Function()? onClearFinished,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicDownloadsScreen(
          items: items,
          onPlay: onPlay,
          onDelete: onDelete,
          onRetry: onRetry,
          onClearFinished: onClearFinished,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an empty queue explains itself with no list', (tester) async {
    await pump(tester, items: const []);

    expect(find.textContaining('offline'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('every queue state renders its own affordance', (tester) async {
    await pump(
      tester,
      items: [
        item('a', path: '/tmp/a.m4a'),
        item('b', status: DownloadStatus.running)..total = 100..received = 40,
        item('c', status: DownloadStatus.queued),
        item('d', status: DownloadStatus.failed),
      ],
    );

    expect(find.byType(ListTile), findsNWidgets(4));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('1/4'), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
  });

  testWidgets('tapping a row hands the list and index to the player hook', (
    tester,
  ) async {
    List<DownloadItem>? got;
    int? at;
    await pump(
      tester,
      items: [item('a'), item('b', path: '/tmp/b.m4a')],
      onPlay: (items, index) {
        got = items;
        at = index;
      },
    );

    await tester.tap(find.text('Nikes b'));
    await tester.pump();

    expect(got, hasLength(2));
    expect(at, 1);
  });

  testWidgets('deleting a row asks the store, not the widget', (tester) async {
    final deleted = <String>[];
    await pump(
      tester,
      items: [item('a'), item('b')],
      onDelete: (i) async => deleted.add(i.url),
    );

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pump();

    expect(deleted, ['a']);
  });

  testWidgets('a failed row retries through the store', (tester) async {
    final retried = <String>[];
    await pump(
      tester,
      items: [item('a', status: DownloadStatus.failed)],
      onRetry: (i) async => retried.add(i.url),
    );

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();

    expect(retried, ['a']);
  });
}
