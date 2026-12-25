/// Caption file a vendored source hands back with one of its links.
/// Mirrors VyseTV's `SubtitleTrack`; the adapter converts it to the app's
/// `Subtitle` model.
class SubtitleTrack {
  const SubtitleTrack({
    required this.id,
    required this.provider,
    required this.lang,
    required this.language,
    required this.release,
    required this.url,
    this.format = 'srt',
    this.translated = false,
    this.headers = const {},
  });

  final String id;
  final String provider;
  final String lang;
  final String language;
  final String release;
  final String url;
  final String format;
  final bool translated;
  final Map<String, String> headers;
}

const _streamId = 'stream-';

/// A source's own caption file for one of its links. [rawLang] as the source
/// gives it; when it says nothing ("und"), the language is read from the
/// file's name ("albanian.vtt").
SubtitleTrack streamSubtitle(
  int n,
  String provider,
  String rawLang,
  String url, {
  String format = 'vtt',
  String release = '',
  Map<String, String> headers = const {},
}) {
  var lang = rawLang.trim();
  if (lang.isEmpty || lang.toLowerCase() == 'und') {
    final name =
        Uri.tryParse(url)?.pathSegments.where((p) => p.isNotEmpty).lastOrNull ??
        '';
    lang = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
  }
  return _track(
    '$_streamId$n',
    provider,
    lang,
    url,
    release: release,
    format: format,
    headers: headers,
  );
}

/// It came with the link playing ([streamSubtitle]).
bool fromStream(SubtitleTrack t) => t.id.startsWith(_streamId);

SubtitleTrack _track(
  String id,
  String provider,
  String rawLang,
  String url, {
  String release = '',
  String format = 'srt',
  bool translated = false,
  Map<String, String> headers = const {},
}) {
  final code = rawLang.trim().toLowerCase();
  return SubtitleTrack(
    id: id,
    provider: provider,
    lang: code,
    language: code.isEmpty ? 'und' : code,
    release: release,
    url: url,
    format: format,
    translated: translated,
    headers: headers,
  );
}

/// VyseTV's `subtitleTrack` (data/subtitles/subtitles.dart), which its anime
/// servers call to build a track from a file they were given.
SubtitleTrack subtitleTrack(
  String id,
  String provider,
  String rawLang,
  String url, {
  String release = '',
  String format = 'srt',
  Map<String, String> headers = const {},
}) => _track(
  id,
  provider,
  rawLang,
  url,
  release: release,
  format: format,
  headers: headers,
);
