import 'package:flutter/widgets.dart';

import 'media_server_models.dart';

/// A server family's own colours and name — the thing that makes a Jellyfin
/// row look like Jellyfin and a Plex row look like Plex.
///
/// Ported from VyseTV's `screens/servers/server_widgets.dart`
/// (`brandColors` / `brandName` / `BrandMark`): the same three palettes, the
/// same gradient treatment. The marks are drawn here rather than shipped as
/// bitmaps, so a TV at 3 metres gets a crisp tile at any density.
@immutable
class ServerBrand {
  const ServerBrand({
    required this.name,
    required this.colors,
    required this.mark,
  });

  /// The family's name, for a row that has to say which server it is.
  final String name;

  /// Two stops: the tile's gradient, and its accent.
  final List<Color> colors;

  /// The lettering on the mark.
  final String mark;

  Color get accent => colors.last;

  LinearGradient get gradient => LinearGradient(
    colors: colors,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const jellyfin = ServerBrand(
    name: 'Jellyfin',
    colors: [Color(0xFFAA5CC3), Color(0xFF00A4DC)],
    mark: 'J',
  );

  static const emby = ServerBrand(
    name: 'Emby',
    colors: [Color(0xFF52B54B), Color(0xFF2F8F3A)],
    mark: 'E',
  );

  static const plex = ServerBrand(
    name: 'Plex',
    colors: [Color(0xFFEBAF00), Color(0xFFCC7B19)],
    mark: 'P',
  );

  static ServerBrand of(MediaServerKind kind) => switch (kind) {
    MediaServerKind.jellyfin => jellyfin,
    MediaServerKind.emby => emby,
    MediaServerKind.plex => plex,
  };
}

/// The family's mark on a rounded gradient tile.
class ServerBrandMark extends StatelessWidget {
  const ServerBrandMark(this.kind, {super.key, this.size = 32});

  final MediaServerKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final brand = ServerBrand.of(kind);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: brand.gradient,
        borderRadius: BorderRadius.circular(size * .28),
      ),
      alignment: Alignment.center,
      child: Text(
        brand.mark,
        style: TextStyle(
          color: const Color(0xFFFFFFFF),
          fontSize: size * .5,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}
