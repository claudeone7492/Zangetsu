import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/novels/novel_filters.dart';
import 'package:watch_app/features/novels/novel_filter_sheet.dart';

const _fields = [
  NovelFilterField(
    key: 'sort',
    label: 'Sort by',
    type: 'Picker',
    defaultValue: 'popular',
    options: [
      NovelFilterOption(label: 'Popular', value: 'popular'),
      NovelFilterOption(label: 'Newest', value: 'newest'),
    ],
  ),
  NovelFilterField(
    key: 'syosetu',
    label: 'Syosetu only',
    type: 'Switch',
    defaultValue: false,
  ),
];

/// The sheet sits on a pushed route, so Apply and Reset have somewhere to go
/// back to when they pop.
Future<void> _pump(WidgetTester tester, {String sourceId = 'lnr:a'}) async {
  final nav = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: nav,
      home: const Scaffold(body: SizedBox.shrink()),
    ),
  );
  // Not awaited: push completes when the route pops, which is the thing under
  // test, not a precondition.
  unawaited(
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: NovelFilterSheet(
            sourceId: sourceId,
            name: 'A site',
            fieldsLoader: () async => _fields,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // No Hive here: with no box open the store keeps its picks in memory, which
  // keeps these widget tests free of file I/O. Persistence has its own test in
  // test/core/novels/novel_filters_test.dart.
  setUp(() async {
    await NovelFilterStore.setFor('lnr:a', const {});
  });

  testWidgets('the sheet offers the choices the source declares', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Sort by'), findsOneWidget);
    expect(find.text('Popular'), findsOneWidget);
    expect(find.text('Newest'), findsOneWidget);
    expect(find.text('Syosetu only'), findsOneWidget);
  });

  testWidgets('picking a choice and applying keeps it for that source', (
    tester,
  ) async {
    await _pump(tester);

    await tester.tap(find.text('Newest'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(NovelFilterStore.valuesFor('lnr:a'), {'sort': 'newest'});
    expect(NovelFilterStore.anySet('lnr:a'), isTrue);
  });

  testWidgets('a switch that is turned on is sent as a value, not left out', (
    tester,
  ) async {
    await _pump(tester);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(NovelFilterStore.valuesFor('lnr:a'), {'syosetu': true});
    expect(
      novelFilterPayload(_fields, NovelFilterStore.valuesFor('lnr:a')),
      containsPair('syosetu', {'type': 'Switch', 'value': true}),
    );
  });

  testWidgets('Reset clears what was saved', (tester) async {
    await NovelFilterStore.setFor('lnr:a', const {'sort': 'newest'});
    await _pump(tester);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(NovelFilterStore.valuesFor('lnr:a'), isEmpty);
  });
}
