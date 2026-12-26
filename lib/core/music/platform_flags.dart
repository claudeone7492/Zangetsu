/// `yt_audio` prefers AAC on TV shells. Zangetsu ships Android phone/TV only,
/// so the legacy webOS/tizen flags stay false and the port keeps its phone
/// behaviour (Opus first, AAC on request).
class TizenTv {
  static bool get isTv => false;
}

class WebOS {
  static bool get isTv => false;
}
