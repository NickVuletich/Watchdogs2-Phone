import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/vehicles.dart';
import 'package:halftone/core/data/db.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/game.dart';

import 'support.dart';

/// The same storage the real app uses: a database file, opened again and again.
void main() {
  late Directory dir;
  late File file;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('store');
    file = File('${dir.path}/phone.sqlite');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Object facts(TestGame g) => (g.world.scrip, g.world.signal, g.world.points, g.world.notices.length);

  test('progress in the file survives closing the app', () async {
    final a = await TestGame.start(store: Store.file(file));
    await a.game.perform(
      const Draft(Ev.testGrant, {
        'reward': {'scrip': 5000, 'signal': 400, 'points': 3},
      }),
    );
    await a.game.requestDelivery(vehicleById['gnat']!, dest: 'ferry', lat: 37.7955, lon: -122.3937);
    await a.store.putDoc('pins', 'one', {'name': 'Corner café', 'lat': 37.76});
    final before = facts(a);
    expect(a.world.activeDelivery, isNotNull);
    a.container.dispose();
    await a.store.close();

    final b = await TestGame.start(store: Store.file(file));
    expect(facts(b), before);
    expect(b.world.activeDelivery, isNotNull);
    expect((await b.store.docs())['pins']!['one'], {'name': 'Corner café', 'lat': 37.76});
    b.container.dispose();
    await b.store.close();
  });

  test('nothing saved is lost when the app is killed', () async {
    final a = await TestGame.start(store: Store.file(file));
    for (var i = 0; i < 20; i++) {
      await a.game.perform(
        const Draft(Ev.testGrant, {
          'reward': {'scrip': 10},
        }),
      );
    }
    // Copied while still open, as a killed app would leave it.
    final left = Directory('${dir.path}/left')..createSync();
    for (final f in dir.listSync().whereType<File>()) {
      f.copySync('${left.path}/${f.uri.pathSegments.last}');
    }
    final b = await TestGame.start(store: Store.file(File('${left.path}/phone.sqlite')));
    expect(facts(b), facts(a));
    for (final g in [a, b]) {
      g.container.dispose();
      await g.store.close();
    }
  });

  test('a damaged file is reported and left alone', () async {
    final bytes = List.generate(8192, (i) => i * 7 % 251);
    file.writeAsBytesSync(bytes);
    final s = Store.file(file);
    await expectLater(Boot.load(s), throwsA(anything));
    await s.close().catchError((_) {});
    expect(file.readAsBytesSync(), bytes);
  });
}
