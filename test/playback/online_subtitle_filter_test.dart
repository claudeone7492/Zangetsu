import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/online_subtitle_search.dart';

void main() {
  group('online subtitle language filter', () {
    // Sources answer in whatever they have: OpenSubtitles.org sends ISO-639-2
    // ("chi"), SubtitleCat sends ISO-639-1 ("zh"), some send English names.
    // A plain prefix test against the iso1 preference kept only English, so a
    // Chinese drama searched in Chinese returned nothing at all.
    test('matches ISO-639-2 codes the sources actually send', () {
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'chi'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'zho'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('es', 'spa'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('fr', 'fre'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('de', 'ger'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('ja', 'jpn'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('ko', 'kor'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('ar', 'ara'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('hi', 'hin'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('pt', 'por'), isTrue);
    });

    test('matches ISO-639-1 codes and regional variants', () {
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'zh'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'zh-CN'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('pt', 'pt-BR'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('en', 'en'), isTrue);
    });

    test('matches English language names', () {
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'Chinese'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'Chinese (Simplified)'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('es', 'Spanish'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('ar', 'Arabic'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('pt', 'Português'), isTrue);
    });

    test('rejects other languages', () {
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'eng'), isFalse);
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'English'), isFalse);
      expect(OnlineSubtitleSearch.matchesLanguage('zh', 'Persian'), isFalse);
      expect(OnlineSubtitleSearch.matchesLanguage('en', 'Chinese'), isFalse);
      expect(OnlineSubtitleSearch.matchesLanguage('en', ''), isFalse);
    });

    test('an empty preference keeps everything', () {
      expect(OnlineSubtitleSearch.matchesLanguage('', 'chi'), isTrue);
      expect(OnlineSubtitleSearch.matchesLanguage('', ''), isTrue);
    });
  });
}
