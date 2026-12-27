import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/live/xtream_api.dart';

void main() {
  group('XtreamSeriesInfo.fromBody', () {
    test('reads the seasons the panel keyed by number', () {
      final info = XtreamSeriesInfo.fromBody({
        'seasons': [
          {'season_number': 1},
          {'season_number': 2},
        ],
        'info': {'cover': 'https://p/cover.jpg', 'plot': 'A plot'},
        'episodes': {
          '1': [
            {'id': '101', 'episode_num': 2, 'title': 'Second', 'season': 1},
            {'id': '100', 'episode_num': 1, 'title': 'First', 'season': 1},
          ],
          '2': [
            {
              'id': 201,
              'episode_num': '1',
              'title': '',
              'container_extension': 'mkv',
            },
          ],
        },
      });

      expect(info.cover, 'https://p/cover.jpg');
      expect(info.plot, 'A plot');
      expect(info.seasons.map((s) => s.number), [1, 2]);
      // Out-of-order panels still read in episode order.
      expect(info.seasons.first.episodes.map((e) => e.id), ['100', '101']);
      final second = info.seasons.last.episodes.single;
      expect(second.id, '201');
      expect(second.container, 'mkv');
      expect(second.label, 'Episode 1'); // no title, so the number speaks
    });

    test('reads a flat episode list as one season', () {
      final info = XtreamSeriesInfo.fromBody({
        'episodes': [
          {'id': '500', 'episode_num': 1, 'title': 'Pilot'},
          {'id': '501', 'episode_num': 2, 'title': 'Two'},
        ],
      });
      expect(info.seasons, hasLength(1));
      expect(info.seasons.single.number, 1);
      expect(info.seasons.single.episodes.map((e) => e.label), [
        'E1 · Pilot',
        'E2 · Two',
      ]);
    });

    test('skips entries without an id rather than inventing one', () {
      final info = XtreamSeriesInfo.fromBody({
        'episodes': {
          '1': [
            {'id': '', 'title': 'No id'},
            {'id': '7', 'title': 'Has id'},
          ],
        },
      });
      expect(info.seasons.single.episodes.single.id, '7');
    });

    test('a panel that answers nothing gives no seasons, not an exception', () {
      final info = XtreamSeriesInfo.fromBody({'user_info': {'auth': 1}});
      expect(info.seasons, isEmpty);
      expect(info.cover, '');
    });
  });
}
