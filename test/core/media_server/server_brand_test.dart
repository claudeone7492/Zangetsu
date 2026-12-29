// Every server family looks like itself: its own palette, its own mark, its
// own name — the same three VyseTV ships.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/core/media_server/server_brand.dart';

void main() {
  test('each kind maps to its own brand', () {
    expect(ServerBrand.of(MediaServerKind.jellyfin).name, 'Jellyfin');
    expect(ServerBrand.of(MediaServerKind.emby).name, 'Emby');
    expect(ServerBrand.of(MediaServerKind.plex).name, 'Plex');
  });

  test('the palettes are VyseTV’s', () {
    expect(ServerBrand.jellyfin.colors, const [
      Color(0xFFAA5CC3),
      Color(0xFF00A4DC),
    ]);
    expect(ServerBrand.emby.colors, const [
      Color(0xFF52B54B),
      Color(0xFF2F8F3A),
    ]);
    expect(ServerBrand.plex.colors, const [
      Color(0xFFEBAF00),
      Color(0xFFCC7B19),
    ]);
  });

  test('no two families share a colour, a mark or a name', () {
    final brands = MediaServerKind.values.map(ServerBrand.of).toList();
    expect(brands.map((b) => b.name).toSet(), hasLength(brands.length));
    expect(brands.map((b) => b.mark).toSet(), hasLength(brands.length));
    expect(brands.map((b) => b.colors.first).toSet(), hasLength(brands.length));
  });

  test('the gradient runs from the family’s first colour to its last', () {
    final g = ServerBrand.plex.gradient;
    expect(g.colors.first, ServerBrand.plex.colors.first);
    expect(g.colors.last, ServerBrand.plex.accent);
  });

  testWidgets('the mark draws on a tile at the size it is given', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: ServerBrandMark(MediaServerKind.emby, size: 40)),
      ),
    );
    expect(find.text('E'), findsOneWidget);
    expect(tester.getSize(find.byType(ServerBrandMark)), const Size(40, 40));
  });
}
