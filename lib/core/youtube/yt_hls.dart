/// Parses YouTube's HLS master playlist and picks one rendition from it.
///
/// This is the piece that makes a trailer play. Asking `/player` for formats
/// yields per-format URLs that googlevideo refuses on its own (403, no body);
/// the same response also carries `hlsManifestUrl`, and *that* is served to
/// ordinary requests — master playlist, variant playlist and segments — as long
/// as the player sends the identity the URLs were issued to.
///
/// A player handed the master playlist picks a rendition itself, which mpv
/// takes its time over (it probes every one). Narrowing to a single variant
/// playlist first is what keeps the trailer's first frame prompt.
class YtHls {
  const YtHls._();

  /// One `#EXT-X-STREAM-INF` entry: what it is called and how big it is.
  static List<({String url, int height, int bandwidth})> variants(
    String master,
    Uri base,
  ) {
    final lines = master.split(RegExp(r'\r?\n'));
    final found = <({String url, int height, int bandwidth})>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (!line.startsWith('#EXT-X-STREAM-INF')) continue;
      final uri = _nextUri(lines, i + 1);
      if (uri == null) continue;
      final resolution = RegExp(
        r'RESOLUTION=(\d+)x(\d+)',
      ).firstMatch(line);
      final bandwidth = RegExp(r'BANDWIDTH=(\d+)').firstMatch(line);
      found.add((
        url: base.resolve(uri).toString(),
        height: int.tryParse(resolution?.group(2) ?? '') ?? 0,
        bandwidth: int.tryParse(bandwidth?.group(1) ?? '') ?? 0,
      ));
    }
    return found;
  }

  /// The rendition to play: the tallest one that fits [maxHeight]. When the
  /// ladder has nothing that small, the *lightest* one wins — the cap is a
  /// ceiling on what a banner should stream, not a target to overshoot.
  static ({String url, int height, int bandwidth})? pick(
    List<({String url, int height, int bandwidth})> variants, {
    required int maxHeight,
  }) {
    if (variants.isEmpty) return null;
    final fits = variants.where((v) => v.height <= maxHeight).toList();
    if (fits.isEmpty) {
      return variants.reduce((a, b) => b.height < a.height ? b : a);
    }
    return fits.reduce((a, b) {
      if (b.height != a.height) return b.height > a.height ? b : a;
      return b.bandwidth > a.bandwidth ? b : a;
    });
  }

  static String? _nextUri(List<String> lines, int from) {
    for (var i = from; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#')) continue;
      return line;
    }
    return null;
  }
}
