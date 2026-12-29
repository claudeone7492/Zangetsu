import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/telegram/telegram_bridge.dart';
import 'package:watch_app/core/telegram/telegram_service.dart';
import 'package:watch_app/core/telegram/telegram_source.dart';
import 'package:watch_app/core/telegram/telegram_web.dart';
import 'package:watch_app/features/telegram/telegram_chat_page.dart';
import 'package:watch_app/l10n/app_localizations.dart';

TelegramStream _stream(int id, {String title = 'Video'}) => TelegramStream(
  title: title,
  url: 'https://cdn/$id.mp4',
  pageUrl: 'https://t.me/films/$id',
  messageId: id,
);

class _FakeBridge extends TelegramBridge {
  @override
  Future<bool> isAvailable() async => false;
}

class _PagedWeb extends TelegramWebClient {
  _PagedWeb(this.pages);

  final Map<int?, List<TelegramStream>> pages;
  final List<int?> befores = [];

  @override
  Future<List<TelegramStream>> browse(
    TelegramTarget target, {
    int? limit,
    int? before,
  }) async {
    befores.add(before);
    return pages[before] ?? const [];
  }
}

Future<void> _pump(WidgetTester tester, TelegramService service) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: TelegramChatPage(channel: '@films', service: service),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the first page of a channel as cards', (tester) async {
    final web = _PagedWeb({
      null: [_stream(2, title: 'First post'), _stream(1, title: 'Older post')],
    });
    await _pump(tester, TelegramService(bridge: _FakeBridge(), web: web));

    expect(find.text('First post'), findsOneWidget);
    expect(find.text('Older post'), findsOneWidget);
    expect(web.befores, [null]);
  });

  testWidgets('the search box asks the backend for the chat search', (
    tester,
  ) async {
    final web = _PagedWeb({
      null: [
        _stream(2, title: 'Dune part two'),
        _stream(1, title: 'Arrival'),
      ],
    });
    await _pump(tester, TelegramService(bridge: _FakeBridge(), web: web));

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'dune');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Dune part two'), findsOneWidget);
    expect(find.text('Arrival'), findsNothing);
  });

  testWidgets('an empty search says nothing matched', (tester) async {
    final web = _PagedWeb({
      null: [_stream(1, title: 'Arrival')],
    });
    await _pump(tester, TelegramService(bridge: _FakeBridge(), web: web));

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nothing here');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('No videos match that search'), findsOneWidget);
  });

  testWidgets('scrolling to the end reads the next page', (tester) async {
    final web = _PagedWeb({
      null: [for (var i = 30; i > 18; i--) _stream(i)],
      19: [_stream(10, title: 'Older than the first page')],
    });
    await _pump(tester, TelegramService(bridge: _FakeBridge(), web: web));
    expect(web.befores, [null]);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(web.befores, contains(19));
    expect(find.text('Older than the first page'), findsOneWidget);
  });
}
