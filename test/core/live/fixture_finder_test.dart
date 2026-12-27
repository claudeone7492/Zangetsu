import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/live/fixture_finder.dart';
import 'package:watch_app/core/live/sports_catalog.dart';
import 'package:watch_app/core/live/xmltv_parser.dart';

EpgProgramme show(
  String title, {
  String channelId = 'bein2.ar',
  required DateTime start,
  Duration length = const Duration(hours: 2),
  String description = '',
}) => EpgProgramme(
  channelId: channelId,
  title: title,
  start: start,
  stop: start.add(length),
  description: description,
);

final kickOff = DateTime.utc(2026, 3, 14, 20);

SportsFixture fixture(String title, {String league = 'premier-league'}) =>
    SportsFixture(
      title: title,
      league: kSportsLeagues.firstWhere((l) => l.id == league),
      start: kickOff,
    );

void main() {
  group('teams', () {
    test('a fixture names two sides when it has a "vs"', () {
      final sides = FixtureFinder.sidesOf(fixture('Arsenal vs Chelsea'));
      expect(sides, [
        ['arsenal'],
        ['chelsea'],
      ]);
    });

    test('"v" and "versus" read the same as "vs"', () {
      for (final title in [
        'Arsenal v Chelsea',
        'Arsenal versus Chelsea',
        'ARSENAL VS CHELSEA',
      ]) {
        expect(FixtureFinder.sidesOf(fixture(title)), [
          ['arsenal'],
          ['chelsea'],
        ], reason: title);
      }
    });

    test('club words every side shares are not worth matching on', () {
      expect(FixtureFinder.tokens('Manchester United'), ['manchester']);
      expect(FixtureFinder.tokens('Norwich City'), ['norwich']);
      // A name made only of generic words leaves nothing to match on.
      expect(FixtureFinder.tokens('FC Real City'), isEmpty);
      expect(FixtureFinder.tokens('Sporting Club'), isEmpty);
    });

    test('accents fold, so Atlético is Atletico', () {
      expect(FixtureFinder.fold('Atlético Madrid'), 'atletico madrid');
      expect(FixtureFinder.tokens('Atlético Madrid'), ['madrid']);
    });

    test('a title with no sides falls back to the league name', () {
      final sides = FixtureFinder.sidesOf(fixture('Champions League Final'));
      expect(sides.first, isNotEmpty);
      expect(sides.length, 2);
    });
  });

  group('best entry', () {
    test('the show naming both sides wins over one naming one', () {
      final guide = [
        show('Premier League: Arsenal v Chelsea', start: kickOff),
        show('Arsenal TV: Classic Matches', start: kickOff),
        show('Chelsea Weekly', start: kickOff),
      ];
      final best = FixtureFinder.bestEntry(
        fixture: fixture('Arsenal vs Chelsea'),
        guide: guide,
      );
      expect(best?.title, 'Premier League: Arsenal v Chelsea');
      expect(
        FixtureFinder.scoreOf(
          fixture: fixture('Arsenal vs Chelsea'),
          programme: guide.first,
        ),
        2,
      );
    });

    test('the description counts, since guides often put teams there', () {
      final guide = [
        show(
          'Live Football',
          start: kickOff,
          description: 'Arsenal entertain Chelsea at the Emirates.',
        ),
      ];
      expect(
        FixtureFinder.bestEntry(
          fixture: fixture('Arsenal vs Chelsea'),
          guide: guide,
        ),
        isNotNull,
      );
    });

    test('a show outside the kick-off window is not the match', () {
      final guide = [
        show(
          'Arsenal v Chelsea: The Rewind',
          start: kickOff.subtract(const Duration(days: 1)),
        ),
      ];
      expect(
        FixtureFinder.bestEntry(
          fixture: fixture('Arsenal vs Chelsea'),
          guide: guide,
        ),
        isNull,
      );
    });

    test('build-up before kick-off and analysis after both count', () {
      final buildUp = show(
        'Arsenal v Chelsea build-up',
        start: kickOff.subtract(const Duration(minutes: 45)),
        length: const Duration(minutes: 60),
      );
      final analysis = show(
        'Arsenal v Chelsea reaction',
        start: kickOff.add(const Duration(hours: 2)),
        length: const Duration(minutes: 30),
      );
      final f = fixture('Arsenal vs Chelsea');
      expect(FixtureFinder.bestEntry(fixture: f, guide: [buildUp]), isNotNull);
      expect(FixtureFinder.bestEntry(fixture: f, guide: [analysis]), isNotNull);
    });

    test("a generic word alone doesn't pick a show", () {
      final guide = [show('United We Stand', start: kickOff)];
      final f = fixture('Leeds United vs Norwich City');
      expect(FixtureFinder.bestEntry(fixture: f, guide: guide), isNull);
    });

    test('a fixture with no kick-off time still matches on teams', () {
      final guide = [show('Arsenal v Chelsea', start: kickOff)];
      final f = SportsFixture(
        title: 'Arsenal vs Chelsea',
        league: kSportsLeagues.first,
      );
      expect(FixtureFinder.bestEntry(fixture: f, guide: guide), isNotNull);
    });

    test('an empty guide answers null rather than throwing', () {
      expect(
        FixtureFinder.bestEntry(fixture: fixture('A vs B'), guide: const []),
        isNull,
      );
    });
  });

  group('across channels', () {
    test('the channel showing both sides comes first', () {
      final guide = <String, List<EpgProgramme>>{
        'sky.sports.main': [
          show(
            'Arsenal v Chelsea',
            start: kickOff,
            channelId: 'sky.sports.main',
          ),
        ],
        'chelsea.tv': [
          show(
            'Chelsea TV: Blues News',
            start: kickOff,
            channelId: 'chelsea.tv',
          ),
        ],
        'music.box': [show('Top 40', start: kickOff, channelId: 'music.box')],
      };
      final hits = FixtureFinder.channelsShowing(
        fixture: fixture('Arsenal vs Chelsea'),
        guide: guide,
      );
      expect(hits.map((h) => h.channelId), ['sky.sports.main', 'chelsea.tv']);
      expect(hits.first.score, 2);
      expect(hits.last.score, 1);
    });

    test('a guide with no match answers an empty list', () {
      final hits = FixtureFinder.channelsShowing(
        fixture: fixture('Arsenal vs Chelsea'),
        guide: {
          'music.box': [show('Top 40', start: kickOff)],
        },
      );
      expect(hits, isEmpty);
    });
  });
}
