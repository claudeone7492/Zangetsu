import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/metadata/episode_dub_sub.dart';
import 'package:watch_app/core/models/episode.dart';
import 'package:watch_app/core/models/episode_title.dart';
import 'package:watch_app/features/detail/cubit/detail_cubit.dart'
    show episodesInSeason, seasonOf, seasonsOf;

/// Better Call Saul: six seasons, ten episodes each, every season restarting at
/// episode 1. The whole pipeline has to keep those sixty rows apart — the bug
/// this guards against had season 1's rows carrying season 5's name, thumbnail
/// and season, so "S1 E1" downloaded and played a season 5 episode.
Episode sourceRow(int season, int n) => Episode(
  id: 'S${season}E$n',
  title: 'Episode $n',
  number: n.toDouble(),
  url: 'src://$season/$n',
  season: season,
);

Episode catalogueRow(int season, int n) => Episode(
  id: 'cat-$season-$n',
  title: 'S$season E$n',
  number: n.toDouble(),
  url: 'cat://$season/$n',
  season: season,
  metaTitle: 'S$season E$n name',
  thumbnail: 'thumb-$season-$n',
);

List<Episode> show(int seasons, Episode Function(int, int) row) => [
  for (var s = 1; s <= seasons; s++)
    for (var n = 1; n <= 10; n++) row(s, n),
];

void main() {
  test('a six-season list survives dub/sub merge with every URL intact', () {
    final merged = EpisodeDubSub.merge(show(6, sourceRow));

    expect(merged, hasLength(60));
    expect(merged.map((e) => e.url).toSet(), hasLength(60));
    expect(merged.map((e) => e.season).toSet(), {1, 2, 3, 4, 5, 6});
    // Still one row per (season, episode) in order.
    for (var i = 0; i < merged.length; i++) {
      expect(merged[i].season, i ~/ 10 + 1);
      expect(merged[i].number, (i % 10 + 1).toDouble());
    }
  });

  test('catalogue names land on their own season, not the last one', () {
    final catalogue = show(6, catalogueRow);
    final merged = EpisodeDubSub.merge(show(6, sourceRow));
    final carried = carryEpisodeDisplayMeta(catalogue, merged);

    expect(carried, hasLength(60));
    for (final e in carried) {
      final season = e.season!;
      expect(e.metaTitle, 'S$season E${e.number!.toInt()} name');
      expect(e.thumbnail, 'thumb-$season-${e.number!.toInt()}');
      expect(e.url, 'src://$season/${e.number!.toInt()}');
    }
  });

  test('season 1 shows exactly season 1', () {
    final merged = EpisodeDubSub.merge(show(6, sourceRow));
    final carried = carryEpisodeDisplayMeta(show(6, catalogueRow), merged);

    expect(seasonsOf(carried), {1, 2, 3, 4, 5, 6});
    expect(episodesInSeason(carried, 1).map((e) => e.url), [
      for (var n = 1; n <= 10; n++) 'src://1/$n',
    ]);
    expect(episodesInSeason(carried, 5).first.url, 'src://5/1');
    expect(episodesInSeason(carried, 5).map(seasonOf).toSet(), {5});
  });

  test('a season-less source list never borrows a season it cannot prove', () {
    // The same show from a source that reports neither season nor an S-prefix.
    final flat = [
      for (var n = 1; n <= 10; n++)
        Episode(
          id: 'flat-$n',
          title: 'Episode $n',
          number: n.toDouble(),
          url: 'flat://$n',
        ),
    ];
    final carried = carryEpisodeDisplayMeta(show(6, catalogueRow), flat);

    expect(carried.map((e) => e.season), everyElement(isNull));
    expect(carried.map((e) => e.metaTitle), everyElement(isNull));
    expect(carried.map((e) => e.url), [
      for (var n = 1; n <= 10; n++) 'flat://$n',
    ]);
    // Grouping then treats them as one season rather than scattering them.
    expect(seasonsOf(carried), {1});
  });
}
