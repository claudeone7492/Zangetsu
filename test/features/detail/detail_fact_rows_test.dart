// The details tab gained two rows no source provider can supply: the IMDb id
// and the title's own language. Both come from TMDB, so the tests pin what is
// drawn when TMDB knows them, and that nothing at all is drawn when it does
// not — an empty row with a label would read as a fact we lost.

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:watch_app/core/metadata/title_facts.dart';
import 'package:watch_app/features/detail/detail_rows.dart';
import 'package:watch_app/l10n/app_localizations.dart';

class _Tmdb implements HttpClientAdapter {
  _Tmdb(this.bodies);
  final Map<String, Map<String, Object?>> bodies;

  @override
  Future<ResponseBody> fetch(RequestOptions o, _, _) async {
    final body = bodies[o.uri.path.replaceFirst('/3/', '')];
    if (body == null) return ResponseBody.fromString('{}', 404);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _host(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  setUp(() {
    final dio = Dio()
      ..httpClientAdapter = _Tmdb({
        'movie/603': {
          'id': 603,
          'original_language': 'ko',
          'imdb_id': 'tt0133093',
        },
        'movie/9': {'id': 9},
      });
    GetIt.instance.registerSingleton<Dio>(dio);
    TitleFacts.reset();
  });

  tearDown(() async => GetIt.instance.reset());

  testWidgets('the IMDb id and the language are both shown', (t) async {
    await t.pumpWidget(
      _host(const DetailFactRows(tmdbId: 603, isTv: false)),
    );
    await t.pumpAndSettle();
    expect(find.text('IMDb'), findsOneWidget);
    expect(find.text('tt0133093'), findsOneWidget);
    expect(find.text('Language:'), findsOneWidget);
    expect(find.text('Korean'), findsOneWidget);
  });

  testWidgets('a title TMDB knows nothing about adds no rows', (t) async {
    await t.pumpWidget(_host(const DetailFactRows(tmdbId: 9, isTv: false)));
    await t.pumpAndSettle();
    expect(find.text('IMDb'), findsNothing);
    expect(find.text('Language:'), findsNothing);
  });
}
