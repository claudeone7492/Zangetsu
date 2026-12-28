import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/party/party_feed.dart';
import 'package:watch_app/core/party/party_social.dart';

FeedPost post(
  String id, {
  String from = 'install-1',
  String body = 'watching',
  String? title,
  String? cover,
  DateTime? at,
}) => FeedPost(
  id: id,
  from: from,
  fromName: 'Ada',
  body: body,
  at: at ?? ago(hours: 2),
  title: title,
  cover: cover,
);

/// Posts are only kept for [feedLifetime], so a fixed date in the past would
/// expire before the test looked at it. Everything is relative to now.
final now = DateTime.now();
DateTime ago({int hours = 0, int minutes = 0}) =>
    now.subtract(Duration(hours: hours, minutes: minutes));

DateTime again(int minutes) => ago(minutes: minutes);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PartySocial.me.value = null;
    await PartySocial.load();
  });

  group('a post on the wire', () {
    test('survives the round trip, title and all', () {
      final original = post(
        'p1',
        title: 'Dune: Part Two',
        cover: 'https://c/x.jpg',
      );
      final back = FeedPost.fromJson(original.toJson())!;
      expect(back.id, original.id);
      expect(back.from, original.from);
      expect(back.fromName, original.fromName);
      expect(back.body, original.body);
      expect(back.title, 'Dune: Part Two');
      expect(back.cover, 'https://c/x.jpg');
      expect(back.at.millisecondsSinceEpoch, original.at.millisecondsSinceEpoch);
    });

    test('a note with no title leaves the fields out entirely', () {
      final json = post('p1').toJson();
      expect(json.containsKey('title'), isFalse);
      expect(json.containsKey('cover'), isFalse);
    });

    test('an empty body or a missing sender is not a post', () {
      expect(
        FeedPost.fromJson({'id': 'x', 'from': 'a', 'body': '  ', 'at': 1}),
        isNull,
      );
      expect(FeedPost.fromJson({'id': 'x', 'body': 'hi', 'at': 1}), isNull);
      expect(FeedPost.fromJson('nonsense'), isNull);
    });
  });

  group('the log', () {
    test('keeps the newest first and refuses the same post twice', () {
      final log = FeedLog('AB12CD');
      final early = post('p1', at: ago(hours: 5));
      final late = post('p2', at: ago(hours: 1));
      expect(log.add(early), isTrue);
      expect(log.add(late), isTrue);
      expect(log.add(late), isFalse);
      expect(log.posts.map((p) => p.id), ['p2', 'p1']);
    });

    test('a post older than two days is not remembered', () {
      final log = FeedLog('AB12CD');
      final old = post('old', at: ago(hours: 60));
      expect(log.add(old, now: now), isFalse);
      expect(log.posts, isEmpty);
    });

    test('pruning drops what has aged out and says whether it did', () {
      final log = FeedLog('AB12CD');
      // Both are inside the window when written; two hours later one is not.
      log.add(post('old', at: ago(hours: 47)), now: now);
      log.add(post('new', at: ago(hours: 1)), now: now);
      final later = now.add(const Duration(hours: 2));
      expect(log.prune(now: later), isTrue);
      expect(log.posts.map((p) => p.id), ['new']);
      expect(log.prune(now: later), isFalse);
    });

    test('fifty posts are kept, the freshest ones', () {
      final log = FeedLog('AB12CD');
      for (var i = 0; i < 60; i++) {
        log.add(post('p$i', at: ago(minutes: 60 - i)));
      }
      expect(log.posts, hasLength(feedKeep));
      expect(log.posts.first.id, 'p59');
      expect(log.posts.any((p) => p.id == 'p0'), isFalse);
    });

    test('a lounge keeps its own feed: codes do not share a key', () {
      expect(FeedLog.keyFor('ab12cd'), FeedLog.keyFor(' AB12CD '));
      expect(FeedLog.keyFor('ab12cd'), isNot(FeedLog.keyFor('ab12ce')));
    });

    test('what was saved is what comes back, after a restart', () async {
      final log = FeedLog('AB12CD');
      log.add(post('p1', title: 'Dune', at: DateTime.now()));
      await log.save();

      final again = FeedLog('AB12CD');
      await again.load();
      expect(again.posts.single.id, 'p1');
      expect(again.posts.single.title, 'Dune');
    });

    test('an unreadable stored feed empties instead of throwing', () async {
      SharedPreferences.setMockInitialValues({
        'party.feed.AB12CD': '{not json',
      });
      final log = FeedLog('AB12CD');
      await log.load();
      expect(log.posts, isEmpty);
    });
  });

  group('the channel', () {
    test('is named by the lounge code, normalised', () {
      expect(PartyFeed.channelFor('ab12cd'), 'feed:AB12CD');
      expect(PartyFeed.channelFor(' AB12CD '), 'feed:AB12CD');
    });
  });
}
