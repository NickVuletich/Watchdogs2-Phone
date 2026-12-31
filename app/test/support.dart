import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:halftone/core/data/db.dart';
import 'package:halftone/core/model/world.dart';
import 'package:halftone/core/services/game.dart';

/// A game with an in-memory database and a clock the test controls.
class TestGame {
  TestGame._(this.store, this.container, this._now);
  final Store store;
  final ProviderContainer container;
  final List<DateTime> _now;

  static Future<TestGame> start({Store? store, DateTime? at, bool begin = true}) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final s = store ?? Store.memory();
    final now = [at ?? DateTime(2026, 6, 1, 12)];
    final c = ProviderContainer(
      overrides: [
        storeProvider.overrideWithValue(s),
        bootProvider.overrideWithValue(await Boot.load(s)),
        clockProvider.overrideWithValue(() => now.first),
      ],
    );
    final t = TestGame._(s, c, now);
    if (begin) await t.game.startIfNew();
    return t;
  }

  Game get game => container.read(worldProvider.notifier);
  World get world => game.world;
  DateTime get now => _now.first;
  void wait(Duration d) => _now[0] = _now.first.add(d);
}
