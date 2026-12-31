import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/design/icons.dart';

/// The supplied pictures: used as they are, and nothing missing goes unnoticed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the background is the supplied file, untouched', () {
    expect(
      File('assets/backgrounds/home.png').readAsBytesSync(),
      File('../references/main-assets/wd2_phone_back.png').readAsBytesSync(),
    );
  });

  test('every icon is square, sharp and see-through around its outline', () async {
    for (final f in appIcons.values) {
      final bytes = await rootBundle.load('assets/icons/$f.png');
      final img = (await (await ui.instantiateImageCodec(bytes.buffer.asUint8List())).getNextFrame()).image;
      final raw = (await img.toByteData())!;
      expect(img.width, img.height, reason: f);
      expect(img.width, greaterThanOrEqualTo(300), reason: f);
      int alpha(int x, int y) => raw.getUint8((y * img.width + x) * 4 + 3);
      expect(alpha(0, 0), 0, reason: f);
      expect(alpha(img.width ~/ 2, img.height ~/ 2), 255, reason: f);
    }
  });

  test('every app has its own supplied icon, as listed in docs/ASSET_INVENTORY.md', () {
    expect(appIcons.keys.toSet().difference(asideApps), appById.keys.toSet());
    expect(appIcons.values.toSet().length, appIcons.length, reason: 'no icon stands for two apps');
    expect(appIcons['driver'], 'arrow', reason: 'the D belongs to the driving service');
    expect(appIcons['wheels'], 'ring');
    final doc = File('../docs/ASSET_INVENTORY.md').readAsStringSync();
    for (final a in catalogue) {
      expect(doc, contains('| ${a.name} | `${appIcons[a.id]}.png` |'), reason: a.name);
    }
  });

  test('the map can write curly quotes, or it drops every label that has one', () {
    expect(File('assets/map/glyphs/NotoSans/8192-8447.pbf').lengthSync(), greaterThan(500));
  });
}
