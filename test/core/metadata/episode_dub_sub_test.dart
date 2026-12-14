import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/metadata/episode_dub_sub.dart';
import 'package:watch_app/core/models/episode.dart';

Episode ep(String id, String title, int n) =>
    Episode(id: id, title: title, number: n.toDouble(), url: 'u$n');

void main() {
  test('reads the audio tag and strips it from the name', () {
    expect(EpisodeDubSub.kindOf('Episode 1 (Dub)'), AudioKind.dub);
    expect(EpisodeDubSub.kindOf('Episode 1 [Sub]'), AudioKind.sub);
    expect(EpisodeDubSub.kindOf('Episode 1'), isNull);
    expect(EpisodeDubSub.baseName('Episode 1 (Dub)'), 'Episode 1');
    expect(EpisodeDubSub.baseName('Episode 1 [Legendado]'), 'Episode 1');
  });

  test('merges dub and sub rows into one', () {
    final out = EpisodeDubSub.merge([
      ep('a', 'Episode 1 (Dub)', 1),
      ep('b', 'Episode 1 (Sub)', 1),
      ep('c', 'Episode 2', 2),
    ]);
    expect(out, hasLength(2));
    expect(out.first.title, 'Episode 1 (Dub)');
    expect(out.last.title, 'Episode 2');
  });

  test('keeps the same number in different seasons apart', () {
    // Better Call Saul shape: six seasons, each restarting at episode 1 with
    // the same generic names. Keying the merge on number+name alone folded
    // season 5's episode 1 into season 1's row and dropped its URL.
    Episode row(String id, String title, int n, int season, String url) =>
        Episode(id: id, title: title, number: n.toDouble(), url: url,
            season: season);

    final out = EpisodeDubSub.merge([
      row('s1e1dub', 'Episode 1 (Dub)', 1, 1, 's1-1-dub'),
      row('s1e1sub', 'Episode 1 (Sub)', 1, 1, 's1-1-sub'),
      row('s5e1dub', 'Episode 1 (Dub)', 1, 5, 's5-1-dub'),
      row('s5e2', 'Episode 2', 2, 5, 's5-2'),
    ]);

    expect(out.map((e) => e.url), ['s1-1-dub', 's5-1-dub', 's5-2']);
    expect(out.map((e) => e.season), [1, 5, 5]);
  });

  test('orders the merged list by season, then episode', () {
    Episode row(String id, String title, int n, int season) =>
        Episode(id: id, title: title, number: n.toDouble(), url: id,
            season: season);

    final out = EpisodeDubSub.merge([
      row('s5e1', 'Episode 1 (Dub)', 1, 5),
      row('s1e1', 'Episode 1 (Sub)', 1, 1),
      row('s1e1b', 'Episode 1 (Dub)', 1, 1),
      row('s1e2', 'Episode 2', 2, 1),
    ]);

    expect(out.map((e) => e.id), ['s1e1b', 's1e2', 's5e1']);
  });

  test('leaves an already-unique list untouched', () {
    final rows = [ep('a', 'Pilot', 1), ep('b', 'Second', 2)];
    expect(identical(EpisodeDubSub.merge(rows), rows), isTrue);
  });
}
