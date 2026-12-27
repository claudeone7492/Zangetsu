import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/player/shader_presets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ShaderUpscaler', () {
    test('off is the fallback for an unknown id', () {
      expect(ShaderUpscaler.byId('nonsense').id, 'none');
      expect(ShaderUpscaler.byId('nonsense').isOff, isTrue);
      expect(ShaderUpscaler.off.asset, isNull);
    });

    test('every offered upscaler has a distinct id and a bundle asset', () {
      final ids = ShaderUpscaler.all.map((u) => u.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final u in ShaderUpscaler.all.where((u) => !u.isOff)) {
        expect(u.asset, startsWith('assets/shaders/neural/'));
        expect(u.asset, endsWith('.glsl'));
      }
    });

    test('the three neural files are the ones upstream ships', () {
      expect(ShaderUpscaler.byId('artcnn').asset, endsWith('ArtCNN_C4F16.glsl'));
      expect(
        ShaderUpscaler.byId('artcnn_hq').asset,
        endsWith('ArtCNN_C4F32.glsl'),
      );
      expect(ShaderUpscaler.byId('nvscaler').asset, endsWith('NVScaler.glsl'));
    });
  });

  group('bundled shaders', () {
    test('each file is registered and non-empty', () async {
      for (final u in ShaderUpscaler.all.where((u) => !u.isOff)) {
        final data = await rootBundle.load(u.asset!);
        expect(data.lengthInBytes, greaterThan(1000), reason: u.id);
      }
    });

    test('Off yields no shader path, so mpv clears the chain', () async {
      expect(await ShaderPresets.upscalerValue('none'), '');
    });
  });
}
