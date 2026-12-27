import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/metadata/content_warning.dart';
import 'package:watch_app/features/player/content_warning_overlay.dart';

Map<String, Object?> _category(
  String name,
  Map<String, int> votes,
) => {
  'category': name,
  'severityBreakdowns': [
    for (final e in votes.entries)
      {'severityLevel': e.key, 'voteCount': e.value},
  ],
};

void main() {
  group('IMDb parents guide', () {
    test('the level most people voted is the one shown', () {
      final items = ContentWarning.fromGuide({
        'parentsGuide': [
          _category('Violence', {'None': 2, 'Mild': 9, 'Moderate': 3}),
          _category('Profanity', {'Mild': 1, 'Moderate': 4, 'Severe': 2}),
        ],
      });

      expect(items, [
        (WarningKind.profanity, WarningLevel.moderate),
        (WarningKind.violence, WarningLevel.mild),
      ]);
    });

    test('a category more people called "none" is left out', () {
      final items = ContentWarning.fromGuide({
        'parentsGuide': [
          _category('Violence', {'None': 12, 'Severe': 2}),
        ],
      });

      expect(items, isEmpty);
    });

    test('an answer with no votes at all is not an answer', () {
      expect(ContentWarning.fromGuide({'parentsGuide': []}), isNull);
      expect(ContentWarning.fromGuide(const {}), isNull);
    });

    test('sexual content counts as nudity; unknown categories are skipped', () {
      final items = ContentWarning.fromGuide({
        'parentsGuide': [
          _category('Sexual_Content', {'Mild': 5}),
          _category('Something_New', {'Severe': 9}),
        ],
      });

      expect(items, [(WarningKind.nudity, WarningLevel.mild)]);
    });
  });

  group('what the boards say', () {
    test('South Africa writes single letters', () {
      expect(
        ContentWarning.judge(['V', 'L', 'H'], 'PG'),
        [
          (WarningKind.violence, WarningLevel.mild),
          (WarningKind.profanity, WarningLevel.mild),
          (WarningKind.fear, WarningLevel.mild),
        ],
      );
    });

    test('a stronger word lifts a teen rating to severe', () {
      expect(
        ContentWarning.judge(['Strong violence'], 'PG-13'),
        [(WarningKind.violence, WarningLevel.severe)],
      );
    });

    test('without a strong word a teen rating stays moderate', () {
      expect(
        ContentWarning.judge(['Violence, Language'], 'PG-13'),
        [
          (WarningKind.violence, WarningLevel.moderate),
          (WarningKind.profanity, WarningLevel.moderate),
        ],
      );
    });

    test('an adults-only rating is severe whatever the board said', () {
      expect(
        ContentWarning.judge(['Drugs'], 'NC-17'),
        [(WarningKind.drugs, WarningLevel.severe)],
      );
    });

    test('horror is frightening by definition', () {
      expect(
        ContentWarning.judge(const [], 'PG-13', horror: true),
        [(WarningKind.fear, WarningLevel.moderate)],
      );
    });

    test('no rating and no strong word is never more than mild', () {
      expect(
        ContentWarning.judge(['Violence'], null),
        [(WarningKind.violence, WarningLevel.mild)],
      );
    });
  });

  group('ratings', () {
    test('known ratings map to a tier', () {
      expect(ContentWarning.ratingTier('G'), 0);
      expect(ContentWarning.ratingTier('pg-13'), 2);
      expect(ContentWarning.ratingTier(' TV-MA '), 3);
      expect(ContentWarning.ratingTier('NC-17'), 4);
    });

    test('an unknown, empty or "NR" rating has no tier', () {
      expect(ContentWarning.ratingTier(null), isNull);
      expect(ContentWarning.ratingTier(''), isNull);
      expect(ContentWarning.ratingTier('NR'), isNull);
      expect(ContentWarning.ratingTier('XYZ'), isNull);
    });
  });

  group('TMDB answer', () {
    test('a film takes the US certification and every board descriptor', () {
      final w = ContentWarning.fromTmdb({
        'release_dates': {
          'results': [
            {
              'iso_3166_1': 'US',
              'release_dates': [
                {'certification': 'PG-13'},
              ],
            },
            {
              'iso_3166_1': 'DE',
              'release_dates': [
                {
                  'certification': '12',
                  'descriptors': ['Violence', 'Language'],
                },
              ],
            },
          ],
        },
        'genres': [
          {'id': 27, 'name': 'Horror'},
        ],
      }, tv: false);

      expect(w.rating, 'PG-13');
      expect(w.items.map((e) => e.$1), contains(WarningKind.fear));
      expect(w.items.map((e) => e.$1), contains(WarningKind.violence));
      expect(w.isEmpty, isFalse);
    });

    test('a show takes its US content rating', () {
      final w = ContentWarning.fromTmdb({
        'content_ratings': {
          'results': [
            {
              'iso_3166_1': 'US',
              'rating': 'TV-MA',
              'descriptors': ['Strong violence'],
            },
          ],
        },
      }, tv: true);

      expect(w.rating, 'TV-MA');
      expect(w.items, [(WarningKind.violence, WarningLevel.severe)]);
    });

    test('"NR" counts as no rating, and an empty answer is empty', () {
      final w = ContentWarning.fromTmdb({
        'release_dates': {
          'results': [
            {
              'iso_3166_1': 'US',
              'release_dates': [
                {'certification': 'NR'},
              ],
            },
          ],
        },
      }, tv: false);

      expect(w.rating, isNull);
      expect(w.isEmpty, isTrue);
      expect(const ContentWarning().isEmpty, isTrue);
    });
  });

  group('the overlay', () {
    Future<void> pump(WidgetTester tester, ContentWarning w) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned(
                left: 20,
                top: 20,
                child: ContentWarningOverlay(warning: w, scale: 1.4),
              ),
            ],
          ),
        ),
      ),
    );

    testWidgets('shows the rating, then up to four items', (tester) async {
      await pump(
        tester,
        const ContentWarning(
          rating: 'PG-13',
          items: [
            (WarningKind.violence, WarningLevel.severe),
            (WarningKind.profanity, WarningLevel.moderate),
          ],
        ),
      );

      expect(find.text('PG-13'), findsOneWidget);
      expect(find.textContaining('VIOLENCE'), findsOneWidget);
      expect(find.textContaining('severe'), findsOneWidget);
      expect(find.textContaining('PROFANITY'), findsOneWidget);
    });

    testWidgets('takes no taps', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => tapped = true,
                    child: const SizedBox.expand(),
                  ),
                ),
                const Positioned(
                  left: 20,
                  top: 20,
                  child: ContentWarningOverlay(
                    warning: ContentWarning(
                      rating: 'R',
                      items: [(WarningKind.drugs, WarningLevel.mild)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tapAt(const Offset(40, 40));
      expect(tapped, isTrue);
    });
  });
}
