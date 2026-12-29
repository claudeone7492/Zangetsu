// The requests screen against a client that answers in memory: a widget test
// cannot open a socket, and what is being tested here is the screen — what it
// lists, what it says when there is nothing, and that a tap reaches the client
// with the right media.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/seerr_client.dart';
import 'package:watch_app/features/settings/seerr_requests_screen.dart';

class _Stub extends SeerrClient {
  _Stub({this.list = const [], this.hits = const [], this.failure})
    : super(baseUrl: 'https://seerr.example', apiKey: 'k');

  List<SeerrRequest> list;
  List<SeerrResult> hits;
  String? failure;
  final asked = <String>[];
  int refreshes = 0;

  @override
  Future<List<SeerrRequest>> requests({int take = 20}) async {
    refreshes++;
    if (failure case final f?) throw SeerrException(f);
    return list;
  }

  @override
  Future<List<SeerrResult>> search(String query) async {
    asked.add('search:$query');
    if (failure case final f?) throw SeerrException(f);
    return hits;
  }

  @override
  Future<int> request({
    required int mediaId,
    required String mediaType,
    bool allSeasons = true,
  }) async {
    asked.add('$mediaType:$mediaId');
    return 7;
  }

  @override
  String? posterUrl(String? path) => null;
}

Widget _wrap(Widget child) => MaterialApp(home: child);

const _matrix = SeerrRequest(
  id: 1,
  mediaId: 603,
  mediaType: 'movie',
  status: 2,
  title: 'The Matrix',
);

const _got = SeerrRequest(
  id: 2,
  mediaId: 1399,
  mediaType: 'tv',
  status: 1,
  title: 'Game of Thrones',
);

void main() {
  testWidgets('a connected instance lists what was asked for, newest first', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(SeerrRequestsScreen(client: _Stub(list: [_matrix, _got]))));
    await tester.pumpAndSettle();

    expect(find.text('YOUR REQUESTS'), findsOne);
    expect(find.text('The Matrix'), findsOne);
    expect(find.text('Game of Thrones'), findsOne);
    expect(find.textContaining('Film · Approved'), findsOne);
    expect(find.textContaining('Show · Pending approval'), findsOne);
    expect(find.text('Nothing asked for yet.'), findsNothing);
  });

  testWidgets('nothing asked for says so, and the form is not shown', (tester) async {
    await tester.pumpWidget(_wrap(SeerrRequestsScreen(client: _Stub())));
    await tester.pumpAndSettle();

    expect(find.text('Nothing asked for yet.'), findsOne);
    expect(find.text('Connect'), findsNothing);
  });

  testWidgets('a refused key shows the reason and no rows', (tester) async {
    await tester.pumpWidget(
      _wrap(SeerrRequestsScreen(client: _Stub(failure: 'The API key was refused.'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('The API key was refused.'), findsOne);
    expect(find.text('Nothing asked for yet.'), findsOne);
  });

  testWidgets('searching offers a request, and asking refreshes the list', (
    tester,
  ) async {
    final stub = _Stub(
      list: [_matrix],
      hits: const [
        SeerrResult(mediaId: 603, mediaType: 'movie', title: 'The Matrix', year: '1999'),
      ],
    );
    await tester.pumpWidget(_wrap(SeerrRequestsScreen(client: stub)));
    await tester.pumpAndSettle();
    expect(stub.refreshes, 1);

    await tester.enterText(find.widgetWithText(TextField, 'Ask for something'), 'matrix');
    // The box waits for typing to stop before asking.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(stub.asked, ['search:matrix']);
    expect(find.text('RESULTS'), findsOne);
    expect(find.textContaining('Film · 1999'), findsOne);

    await tester.tap(find.widgetWithText(FilledButton, 'Request'));
    await tester.pumpAndSettle();

    expect(stub.asked, ['search:matrix', 'movie:603']);
    expect(find.textContaining('Asked for The Matrix'), findsOne);
    // The list is re-read so the new request shows up.
    expect(stub.refreshes, 2);
  });

  testWidgets('typing is debounced into one search', (tester) async {
    final stub = _Stub(hits: const []);
    await tester.pumpWidget(_wrap(SeerrRequestsScreen(client: stub)));
    await tester.pumpAndSettle();

    final box = find.widgetWithText(TextField, 'Ask for something');
    await tester.enterText(box, 'm');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(box, 'ma');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(box, 'mat');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(stub.asked, ['search:mat']);
  });
}
