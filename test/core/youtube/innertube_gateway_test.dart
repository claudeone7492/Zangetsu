import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/youtube/innertube_gateway.dart';

/// A slice of a real innertube search response, trimmed to the nodes the parser
/// cares about plus the noise it must survive: a channel row, a playlist row,
/// an item with no id, a duplicate, and the continuation token.
Map<String, dynamic> _response() => {
  'contents': {
    'twoColumnSearchResultsRenderer': {
      'primaryContents': {
        'sectionListRenderer': {
          'contents': [
            {
              'itemSectionRenderer': {
                'contents': [
                  {
                    'videoRenderer': {
                      'videoId': 'sfnNVf8-zIM',
                      'title': {
                        'runs': [
                          {'text': 'Waking Up After 100 Years '},
                          {'text': 'Full Movie'},
                        ],
                      },
                      'ownerText': {
                        'runs': [
                          {
                            'text': 'KANO USA',
                            'navigationEndpoint': {'clickTrackingParams': 'x'},
                          },
                        ],
                      },
                      'lengthText': {'simpleText': '2:52:31'},
                      'publishedTimeText': {'simpleText': '3 years ago'},
                      'descriptionSnippet': {
                        'runs': [
                          {'text': 'All episodes in one video.'},
                        ],
                      },
                      'thumbnail': {
                        'thumbnails': [
                          {'url': 'https://i.ytimg.com/vi/sfn/small.jpg'},
                          {'url': 'https://i.ytimg.com/vi/sfn/hq.jpg'},
                        ],
                      },
                    },
                  },
                  {
                    'channelRenderer': {
                      'channelId': 'UC123',
                      'title': {'simpleText': 'KANO USA'},
                    },
                  },
                  {
                    'playlistRenderer': {
                      'playlistId': 'PL1',
                      'title': {'simpleText': 'A playlist'},
                    },
                  },
                  {
                    'videoRenderer': {
                      'title': {'simpleText': 'No id here'},
                    },
                  },
                  {
                    'videoRenderer': {
                      'videoId': 'sfnNVf8-zIM',
                      'title': {'simpleText': 'Duplicate'},
                    },
                  },
                  {
                    'videoRenderer': {
                      'videoId': 'FLXH91eopvY',
                      'title': {'simpleText': 'A live stream'},
                      'shortBylineText': {
                        'runs': [
                          {'text': 'Live Channel'},
                        ],
                      },
                    },
                  },
                ],
              },
            },
            {
              'continuationItemRenderer': {
                'continuationEndpoint': {
                  'continuationCommand': {'token': 'CAUQAA'},
                },
              },
            },
          ],
        },
      },
    },
  },
};

void main() {
  test('reads videos out of the JSON and ignores everything else', () {
    final parsed = InnertubeGateway.parseSearchResponse(_response());

    expect(parsed.items.map((i) => i.id), ['sfnNVf8-zIM', 'FLXH91eopvY']);
    final first = parsed.items.first;
    expect(first.title, 'Waking Up After 100 Years Full Movie');
    expect(first.author, 'KANO USA');
    expect(first.duration, const Duration(hours: 2, minutes: 52, seconds: 31));
    expect(first.published?.year, DateTime.now().year - 3);
    expect(first.description, 'All episodes in one video.');
    expect(first.thumbnail, 'https://i.ytimg.com/vi/sfn/hq.jpg');
  });

  test('falls back through the byline shapes YouTube uses', () {
    final parsed = InnertubeGateway.parseSearchResponse(_response());

    final live = parsed.items.last;
    expect(live.author, 'Live Channel');
    // No lengthText on a live stream: zero, which the UI reads as "unknown".
    expect(live.duration, Duration.zero);
    expect(live.thumbnail, 'https://i.ytimg.com/vi/FLXH91eopvY/hqdefault.jpg');
  });

  test('the continuation token comes back for paging', () {
    expect(InnertubeGateway.parseSearchResponse(_response()).token, 'CAUQAA');
  });

  test('an empty or unrecognised body is empty, not an error', () {
    expect(InnertubeGateway.parseSearchResponse(const {}).items, isEmpty);
    expect(InnertubeGateway.parseSearchResponse(const {}).token, isNull);
    expect(
      InnertubeGateway.parseSearchResponse({
        'contents': [
          {
            'shelfRenderer': {
              'title': {'simpleText': 'Shorts'},
            },
          },
        ],
      }).items,
      isEmpty,
    );
  });
}
