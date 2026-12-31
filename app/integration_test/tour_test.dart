import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/audio.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/core/services/prefs.dart';
import 'package:halftone/core/content/vehicles.dart';
import 'package:halftone/main.dart' as app;
import 'package:halftone/shell/app.dart';
import 'package:halftone/shell/router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the real app: real database file, map engine, audio and network.
/// flutter test integration_test/tour_test.dart -d macos
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tour', (t) async {
    final root = Directory.systemTemp.createTempSync('tour');
    final shots = Directory('${Directory.systemTemp.path}/tour_shots')..createSync(recursive: true);
    debugPrint('SHOTS ${shots.path}');
    final key = GlobalKey();
    Future<void> wait(int ms) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> shot(String name) async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('${shots.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    }

    await t.pumpWidget(RepaintBoundary(key: key, child: await app.boot(root)));
    await wait(1500);
    await shot('01_intro');
    final c = ProviderScope.containerOf(t.element(find.byType(PhoneApp)));
    await c.read(prefsProvider.notifier).set('intro', true);
    await wait(2500);
    await shot('02_home');
    final g = c.read(worldProvider.notifier), router = c.read(routerProvider);
    await g.perform(
      const Draft(Ev.testGrant, {
        'reward': {'scrip': 90000, 'signal': 9000, 'points': 40},
      }),
    );
    for (final a in catalogue) {
      if (!g.world.isInstalled(a.id)) expect(await g.install(a), isNull);
    }
    Future<void> open(String route, String name, [int ms = 1500]) async {
      router.go(route);
      await wait(ms);
      await shot(name);
    }

    await open('/app/atlas', '03_atlas', 5000);
    await open('/app/atlas?place=ferry', '04_atlas_place', 4000);

    // A delivery on the real map.
    await g.requestDelivery(vehicleById['gnat']!, dest: 'ferry', lat: 37.7955, lon: -122.3937);
    await wait(6000);
    await open('/app/wheels', '05_wheels', 4000);
    await open('/app/scout', '06_scout', 2500);

    // Real sound: the position has to move by itself.
    await c.read(playerProvider.notifier).playAll(['night_print', 'halflight']);
    await wait(3000);
    expect(c.read(playerProvider).problem, isNull);
    expect(c.read(playheadProvider).inMilliseconds, greaterThan(1000));
    await open('/app/deck/now', '07_deck', 1500);
    await c.read(playerProvider.notifier).next();
    await wait(1500);
    expect(c.read(playerProvider).id, 'halflight');
    await c.read(playerProvider.notifier).pause();

    for (final (i, r) in [
      '/app/ops', '/app/ops/targets', '/app/research/botnet', '/app/research', '/app/crew',
      '/app/scout/feed', '/app/ops/circuits', '/app/settings/sensors', '/app/settings/check',
      '/app/settings/home', '/app/ops/awards', '/app/depot', '/app/settings', '/app/driver', '/app/cam', //
    ].indexed) {
      await open(r, '${i + 10}_${r.split('/').last}');
    }
    await open('/', '30_home', 2000);
    debugPrint('SIZE ${c.read(worldProvider).count('moduleInstalled')}');

    // How long frames take while apps open and close.
    final times = <ui.FrameTiming>[];
    void keep(List<ui.FrameTiming> l) => times.addAll(l);
    WidgetsBinding.instance.addTimingsCallback(keep);
    await wait(3000);
    for (final r in ['/app/ops', '/', '/app/research', '/', '/app/atlas', '/']) {
      router.go(r);
      await wait(900);
    }
    WidgetsBinding.instance.removeTimingsCallback(keep);
    int pct(Iterable<Duration> d, double q) {
      final s = d.map((e) => e.inMicroseconds).toList()..sort();
      return s.isEmpty ? 0 : s[(s.length * q).floor().clamp(0, s.length - 1)];
    }

    debugPrint(
      'FRAMES ${times.length} build p50 ${pct(times.map((e) => e.buildDuration), .5)} p95 ${pct(times.map((e) => e.buildDuration), .95)} '
      'raster p50 ${pct(times.map((e) => e.rasterDuration), .5)} p95 ${pct(times.map((e) => e.rasterDuration), .95)} us',
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
