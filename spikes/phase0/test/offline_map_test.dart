import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart';
// ignore: implementation_imports, depend_on_referenced_packages
import 'package:maplibre_native/src/database.dart';
// ignore: implementation_imports, depend_on_referenced_packages
import 'package:maplibre_native/src/map_snapshotter.dart';
import 'package:phase0/main.dart';

/// Question 3: draw the region file in our style with the network off.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory cache;
  setUpAll(() {
    cache = Directory.systemTemp.createTempSync('phase0_map');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => cache.path,
        );
    MapLibreNetwork.offline = true;
  });
  tearDownAll(() => cache.deleteSync(recursive: true));

  for (final (name, zoom) in [('map_city', 12.0), ('map_street', 15.0)]) {
    test('$name draws offline', () async {
      // Asset URLs resolve only inside an app, so point labels at the file.
      final style =
          jsonEncode(buildMapStyle(File('assets/sf.pmtiles').absolute.path))
              .replaceFirst(
                'asset://assets',
                'file://${Directory('assets').absolute.path}',
              );
      expect(
        style,
        isNot(contains('http')),
        reason: 'nothing may use a server',
      );
      final watch = Stopwatch()..start();
      final png = await takeMapSnapshot(
        createRuntime: createRuntime,
        textLanguage: const ui.Locale('en'),
        timeout: const Duration(seconds: 25),
        style: MapStyle.json(style),
        size: const ui.Size(400, 580),
        pixelRatio: 2,
        camera: CameraUpdate.position(
          center: const Geographic(lon: -122.42, lat: 37.775),
          zoom: zoom,
        ),
      );
      // ignore: avoid_print
      print('$name ${watch.elapsedMilliseconds} ms');
      Directory('build/renders').createSync(recursive: true);
      File('build/renders/$name.png').writeAsBytesSync(png);
      expect(png.length, greaterThan(40000), reason: 'map looks empty');
    });
  }
}
