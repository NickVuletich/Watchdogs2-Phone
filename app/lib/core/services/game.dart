import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../model/events.dart';
import '../model/rules.dart';
import '../model/world.dart';

/// Loaded before the app starts. Overridden in main and in tests.
final storeProvider = Provider<Store>((_) => throw UnimplementedError('store'));
final bootProvider = Provider<Boot>((_) => throw UnimplementedError('boot'));

/// What was on disk at launch.
class Boot {
  Boot(this.events, this.docs);
  final List<GameEvent> events;
  final Map<String, Map<String, Json>> docs;

  static Future<Boot> load(Store s) async => Boot(await s.events(), await s.docs());
}

/// The current time. Overridden in tests.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Rebuilds its watchers once a second, for countdowns and meters.
final tickProvider = NotifierProvider<Tick, DateTime>(Tick.new);

class Tick extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = ref.watch(clockProvider);
    final t = Timer.periodic(const Duration(seconds: 1), (_) => state = now());
    ref.onDispose(t.cancel);
    return now();
  }
}

/// Events as they happen, for side effects such as sounds and system alerts.
final eventStreamProvider = Provider<Stream<GameEvent>>((ref) => ref.watch(worldProvider.notifier).stream);

final worldProvider = NotifierProvider<Game, World>(Game.new);

/// The only way to change the simulation. Saves first, then applies.
class Game extends Notifier<World> {
  final _out = StreamController<GameEvent>.broadcast();
  Future<void> _queue = Future.value();
  static final _random = Random.secure();

  Stream<GameEvent> get stream => _out.stream;
  DateTime get now => ref.read(clockProvider)();
  World get world => state;

  @override
  World build() {
    ref.onDispose(_out.close);
    return replay(ref.read(bootProvider).events);
  }

  // The world is changed in place, so every event counts as a change.
  @override
  bool updateShouldNotify(World previous, World next) => true;

  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${_random.nextInt(1 << 32).toRadixString(36)}';

  /// Saves and applies [d] and everything that follows from it.
  /// Returns the event, or null if it had already happened or saving failed.
  Future<GameEvent?> perform(Draft d) {
    final done = Completer<GameEvent?>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await _run(d));
      } on Object catch (e, s) {
        FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'game'));
        done.complete(null);
      }
    });
    return done.future;
  }

  Future<GameEvent?> _run(Draft d) async {
    final first = await _commit(d);
    if (first == null) return null;
    final pending = [...consequences(state, first)];
    while (pending.isNotEmpty) {
      final e = await _commit(pending.removeAt(0));
      if (e != null) pending.addAll(consequences(state, e));
    }
    return first;
  }

  Future<GameEvent?> _commit(Draft d) async {
    final e = GameEvent(d.type, d.data, id: d.id ?? newId(), at: now);
    if (!await ref.read(storeProvider).append(e)) return null;
    if (!ref.mounted) return null;
    state.apply(e);
    state = state;
    if (!_out.isClosed) _out.add(e);
    return e;
  }

  Future<void> startIfNew() async {
    if (state.count(Ev.gameStarted.name) == 0) {
      await perform(
        const Draft(Ev.gameStarted, {
          'reward': {'points': 1, 'scrip': 300},
        }, 'start'),
      );
    }
  }

  /// Wipes the simulation. Photos, music and preferences stay.
  Future<void> reset() async {
    await _queue;
    await ref.read(storeProvider).clearEvents();
    state = World();
    await startIfNew();
  }

  static World replay(List<GameEvent> events) {
    final w = World();
    for (final e in events) {
      w.apply(e);
    }
    return w;
  }

  /// Replaces everything with a backup, in the database first.
  Future<void> restore(List<GameEvent> events, Map<String, Map<String, Json>> docs) async {
    await _queue;
    await ref.read(storeProvider).restore(events, docs);
    ref.read(bootProvider).docs
      ..clear()
      ..addAll(docs);
    ref.invalidate(docsProvider);
    state = replay(events);
  }
}

/// Saved things, one collection at a time: `ref.watch(docsProvider('photos'))`.
final docsProvider = NotifierProvider.family<Docs, Map<String, Json>, String>(Docs.new);

class Docs extends Notifier<Map<String, Json>> {
  Docs(this.collection);
  final String collection;

  @override
  Map<String, Json> build() => {...?ref.read(bootProvider).docs[collection]};

  Future<void> put(String id, Json data) async {
    await ref.read(storeProvider).putDoc(collection, id, data);
    state = {...state, id: data};
  }

  Future<void> remove(String id) async {
    await ref.read(storeProvider).removeDoc(collection, id);
    state = {...state}..remove(id);
  }
}
