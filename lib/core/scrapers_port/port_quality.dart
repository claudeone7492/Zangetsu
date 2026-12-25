/// Named by width so widescreen films (1920x800) still read as 1080p.
/// Vendored from VyseTV's `stream_proxy.dart`.
String qualityLabel(int width, int height) {
  if (width >= 3200 || height >= 2000) return '4K';
  if (width >= 2500 && height >= 1300) return '1440p';
  if (width >= 1700 || height >= 1000) return '1080p';
  if (width >= 1200 || height >= 700) return '720p';
  if (width >= 800 || height >= 460) return '480p';
  if (width > 0) return '360p';
  return 'Auto';
}
