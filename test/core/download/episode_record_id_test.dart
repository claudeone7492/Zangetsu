import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/download/download_manager.dart';
import 'package:watch_app/core/download/download_record.dart';
import 'package:watch_app/core/models/episode.dart';

DownloadRecord record({
  required String id,
  required String episodeId,
  required String episodeUrl,
  double? number,
  int? season,
  int? malId,
  DownloadStatus status = DownloadStatus.queued,
}) => DownloadRecord(
  id: id,
  sourceId: 'cs',
  showId: 'better-call-saul',
  showTitle: 'Better Call Saul',
  showUrl: 'https://example.test/show',
  episodeId: episodeId,
  episodeUrl: episodeUrl,
  episodeNumber: number,
  episodeSeason: season,
  episodeTitle: 'Episode ${number ?? 0}',
  category: 'sub',
  quality: '720p',
  malId: malId,
  status: status,
  createdAt: 0,
);

String keyFor(Episode ep, [Map<String, DownloadRecord> records = const {}]) =>
    DownloadManager.episodeRecordId(
      sourceId: 'cs',
      showId: 'better-call-saul',
      ep: ep,
      records: records,
    );

void main() {
  group('episodeRecordId', () {
    test('keeps the plain key when nothing else claims it', () {
      // Existing records use this key; changing it would orphan every download
      // people already have.
      const ep = Episode(
        id: 'S1E1',
        title: 'Episode 1',
        number: 1,
        url: 'src://1/1',
        season: 1,
      );

      expect(keyFor(ep), 'cs_better-call-saul_S1E1');
    });

    test('two seasons sharing a source id get their own records', () {
      // A provider that numbers episodes without a season hands out S0E1 for
      // every opener. Both used to land on one key, so the second download
      // replaced the first and the library showed a single file.
      const s1 = Episode(
        id: 'S0E1',
        title: 'Episode 1',
        number: 1,
        url: 'src://1/1',
        season: 1,
      );
      const s5 = Episode(
        id: 'S0E1',
        title: 'Episode 1',
        number: 1,
        url: 'src://5/1',
        season: 5,
      );

      final first = keyFor(s1);
      final records = {
        first: record(
          id: first,
          episodeId: 'S0E1',
          episodeUrl: 'src://1/1',
          number: 1,
          season: 1,
        ),
      };
      final second = keyFor(s5, records);

      expect(second, isNot(first));
      expect(second, contains('s5e1'));
    });

    test('an episode stored under the qualified key keeps it', () {
      const s5 = Episode(
        id: 'S0E1',
        title: 'Episode 1',
        number: 1,
        url: 'src://5/1',
        season: 5,
      );
      const s1 = Episode(
        id: 'S0E1',
        title: 'Episode 1',
        number: 1,
        url: 'src://1/1',
        season: 1,
      );

      final qualified = keyFor(s5);
      final records = {
        qualified: record(
          id: qualified,
          episodeId: 'S0E1',
          episodeUrl: 'src://5/1',
          number: 1,
          season: 5,
        ),
      };

      // Re-downloading season 5 must update its own record, not start a second
      // one now that season 1's record has gone.
      expect(keyFor(s5, records), qualified);
      expect(keyFor(s1, records), isNot(qualified));
    });

    test('the same episode always resolves to the same key', () {
      const ep = Episode(
        id: 'S0E2',
        title: 'Episode 2',
        number: 2,
        url: 'src://3/2',
        season: 3,
      );

      final first = keyFor(ep);
      final records = {
        first: record(
          id: first,
          episodeId: 'S0E2',
          episodeUrl: 'src://3/2',
          number: 2,
          season: 3,
        ),
      };

      expect(keyFor(ep, records), first);
    });

    test('a distinct url under an already-qualified key still gets one', () {
      // Same id, same season, same number, different video: the qualified key
      // is taken too, so the url decides.
      const ep = Episode(
        id: 'S0E1',
        title: 'Episode 1',
        number: 1,
        url: 'src://1/1-alt',
        season: 1,
      );
      final plain = keyFor(ep);
      final withPlainTaken = {
        plain: record(
          id: plain,
          episodeId: 'S0E1',
          episodeUrl: 'src://other/1',
          number: 1,
          season: 1,
        ),
      };
      final qualified = keyFor(ep, withPlainTaken);
      final records = {
        ...withPlainTaken,
        qualified: record(
          id: qualified,
          episodeId: 'S0E1',
          episodeUrl: 'src://another/1',
          number: 1,
          season: 1,
        ),
      };

      final key = keyFor(ep, records);

      expect(key, isNot(plain));
      expect(key, isNot(qualified));
      // Stable across runs, unlike hashCode.
      expect(keyFor(ep, records), key);
    });

    test('sources without a url fall back to the id and number', () {
      const ep = Episode(id: 'ep-3', title: 'Episode 3', number: 3, url: '');

      final plain = keyFor(ep);
      final records = {
        plain: record(id: plain, episodeId: 'ep-3', episodeUrl: '', number: 9),
      };

      expect(keyFor(ep, records), isNot(plain));
    });
  });

  group('finishedCandidates', () {
    List<DownloadRecord> candidates({
      String? url,
      int? malId,
      double? number,
      required List<DownloadRecord> records,
    }) => DownloadManager.finishedCandidates(
      records: records,
      episodeUrl: url,
      malId: malId,
      episodeNumber: number,
    );

    test('the same url wins over everything else', () {
      final records = [
        record(
          id: 'a',
          episodeId: 'S1E1',
          episodeUrl: 'src://1/1',
          number: 1,
          season: 1,
          malId: 1,
          status: DownloadStatus.done,
        ),
        record(
          id: 'b',
          episodeId: 'S5E1',
          episodeUrl: 'src://5/1',
          number: 1,
          season: 5,
          malId: 1,
          status: DownloadStatus.done,
        ),
      ];

      final out = candidates(
        url: 'src://5/1',
        malId: 1,
        number: 1,
        records: records,
      );

      expect(out.first.episodeUrl, 'src://5/1');
    });

    test('a MAL id and number that span seasons match nothing', () {
      // Both seasons restart at episode 1 under one MAL id: either file could
      // be "episode 1", so neither is offered.
      final records = [
        record(
          id: 'a',
          episodeId: 'S1E1',
          episodeUrl: 'src://1/1',
          number: 1,
          season: 1,
          malId: 1,
          status: DownloadStatus.done,
        ),
        record(
          id: 'b',
          episodeId: 'S5E1',
          episodeUrl: 'src://5/1',
          number: 1,
          season: 5,
          malId: 1,
          status: DownloadStatus.done,
        ),
      ];

      expect(candidates(malId: 1, number: 1, records: records), isEmpty);
    });

    test('one season is unambiguous', () {
      final records = [
        record(
          id: 'a',
          episodeId: 'S2E3',
          episodeUrl: 'src://2/3',
          number: 3,
          season: 2,
          malId: 1,
          status: DownloadStatus.done,
        ),
        record(
          id: 'b',
          episodeId: 'S2E4',
          episodeUrl: 'src://2/4',
          number: 4,
          season: 2,
          malId: 1,
          status: DownloadStatus.done,
        ),
      ];

      final out = candidates(malId: 1, number: 3, records: records);

      expect(out.map((r) => r.id), ['a']);
    });

    test('unfinished records are never offered', () {
      final records = [
        record(
          id: 'a',
          episodeId: 'S1E1',
          episodeUrl: 'src://1/1',
          number: 1,
          season: 1,
          malId: 1,
        ),
      ];

      expect(
        candidates(url: 'src://1/1', malId: 1, number: 1, records: records),
        isEmpty,
      );
    });
  });
}
