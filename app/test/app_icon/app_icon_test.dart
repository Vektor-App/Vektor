import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/ui/palettes.dart';

void main() {
  // AC-210. The `href` itself is checked in a browser, by `tool/web_check`.
  for (final (palette, icon, background) in const [
    (AppPalette.warmRoad, '/favicon.png', Color(0xFF6D2460)),
    (AppPalette.sea, '/favicon-sea.png', Color(0xFF0F4C75)),
    (AppPalette.forest, '/favicon-forest.png', Color(0xFF34552F)),
    (AppPalette.graphite, '/favicon-graphite.png', Color(0xFF2A2A31)),
  ]) {
    test('S-34d: the tab of ${palette.name} has a PNG of its colour', () async {
      expect(palette.tabIcon, icon);

      final codec = await instantiateImageCodec(
        File('web$icon').readAsBytesSync(),
      );
      final image = (await codec.getNextFrame()).image;
      final pixels = (await image.toByteData())!;
      expect((image.width, image.height), (48, 48));

      // Above the road.
      final rgba = pixels.getUint32((4 * 48 + 24) * 4);
      expect(Color(rgba >> 8 | 0xFF000000), background);
    });
  }
}
