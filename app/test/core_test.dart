import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/content/entities.dart';
import 'package:halftone/core/content/lessons.dart';
import 'package:halftone/core/content/operations.dart';
import 'package:halftone/core/content/people.dart';
import 'package:halftone/core/content/places.dart';
import 'package:halftone/core/content/research.dart';
import 'package:halftone/core/content/vehicles.dart';
import 'package:halftone/core/data/db.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/model/modifiers.dart';
import 'package:halftone/core/model/world.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/game.dart';

import 'support.dart';

/// Totals that must match after a replay.
List<Object?> summary(World w) => [
  w.signal,
  w.scrip,
  w.keys,
  w.reach,
  w.points,
  w.level,
  w.tracked,
  w.unlocked,
  w.nodes.keys.toList(),
  w.opsDone.keys.toList(),
  w.garage,
  w.visited.keys.toList(),
  w.earned,
  w.installed,
  w.notices.length,
];

/// Plays like a sensible person: waits for cycles, spends points on what a
/// step needs, and does side work when stuck.
class Player {
  Player(this.t);
  final TestGame t;
  Game get g => t.game;
  World get w => t.world;

  Future<void> act(String entity, String action) async {
    final e = entityById[entity]!;
    if (action != 'scan' && !w.scanned.contains(entity)) await act(entity, 'scan');
    for (var i = 0; i < 400; i++) {
      final no = await g.trace(e, action);
      if (no == null) return;
      if (no == 'Already scanned' || no == 'Already in your botnet') return;
      if (no.startsWith('Needs level')) {
        fail('$entity/$action: $no at level ${w.level}');
      }
      if (no.contains('botnet holds')) {
        final next = entities.firstWhere(
          (n) => n.linkable && !w.nodes.containsKey(n.id) && n.level <= w.level,
          orElse: () => fail('$entity/$action: $no and nothing left to link'),
        );
        await act(next.id, 'link');
        continue;
      }
      if (no.startsWith('Unlock')) fail('$entity/$action: $no');
      t.wait(const Duration(minutes: 1));
    }
    fail('$entity/$action never worked: ${g.traceBlock(e, action)}');
  }

  Future<void> research(String id) async {
    final a = abilityById[id]!;
    if (w.unlocked.contains(id)) return;
    for (final n in a.needs) {
      await research(n);
    }
    if (a.lesson != null) await g.perform(Draft(Ev.lessonDone, {'lesson': a.lesson}));
    expect(await g.unlock(a), isNull, reason: '${a.name}: ${w.points} points, ${w.keys} keys');
  }

  Future<void> deliver(String place) async {
    final p = placeById[place]!;
    expect(await g.requestDelivery(vehicleById['gnat']!, dest: place, lat: p.lat, lon: p.lon), isNull);
    t.wait(const Duration(minutes: 5));
    await g.settleDeliveries();
  }

  Future<void> step(OpStep s) async {
    switch (s.on) {
      case Ev.messageReplied:
        await g.perform(
          Draft(Ev.messageReplied, {
            'thread': s.where['thread'],
            'message': '${s.where['thread']}1',
            'choice': 0,
          }),
        );
      case Ev.traceAction:
        if (s.where['entity'] case final String e) {
          await act(e, s.where['action']! as String);
        } else {
          for (final e in entities.where((e) => e.linkable && e.level <= w.level)) {
            await act(e.id, 'link');
          }
        }
      case Ev.researchUnlocked:
        await research(s.where['ability']! as String);
      case Ev.placeVisited:
        await g.visit(placeById[s.where['place']]!, sim: true);
      case Ev.deliveryArrived:
        await deliver(s.where['dest'] as String? ?? 'dolores');
      case Ev.posted:
        await g.post('hello');
      case Ev.lessonDone:
        await g.perform(Draft(Ev.lessonDone, {'lesson': s.where['lesson']}));
      case Ev.photoTaken:
        await g.perform(const Draft(Ev.photoTaken, {'photo': 'x', 'filter': 'halftone'}));
      case Ev.challengeDone:
        await g.perform(const Draft(Ev.photoTaken, {'photo': 'y', 'filter': 'xerox'}));
      case Ev.breakerSolved:
        await g.perform(Draft(Ev.breakerSolved, {'level': w.breakerSolved + 1, 'stars': 2}));
      default:
        await g.perform(Draft(s.on, {...s.where, 'title': 't'}));
    }
  }

  Future<void> finish(Operation o) async {
    for (var i = 0; i < 40 && !w.opsDone.containsKey(o.id); i++) {
      final s = w.currentStep(o);
      expect(s, isNotNull, reason: '${o.id} has no step and is not done');
      await step(s!);
    }
    expect(w.opsDone, contains(o.id));
  }
}

void main() {
  test('every operation can be finished, in order, with what the game pays', () async {
    final t = await TestGame.start();
    final p = Player(t);
    final waited = t.now;
    var left = [...operations];
    // Side and field work first when open, as Ops suggests.
    while (left.isNotEmpty) {
      final o = left.firstWhere(
        (o) => t.world.opAvailable(o),
        orElse: () => fail('stuck with ${left.map((o) => o.id)}'),
      );
      await p.finish(o);
      left = [...left]..remove(o);
    }
    expect(t.world.opsDone.length, operations.length);
    // ignore: avoid_print
    print(
      'Finished at level ${t.world.level}, ${t.world.scrip} scrip, ${t.world.reach} reach, '
      '${t.now.difference(waited).inMinutes} simulated minutes of waiting',
    );

    final again = await TestGame.start(store: t.store, at: t.now, begin: false);
    expect(summary(again.world), summary(t.world), reason: 'a restart must rebuild the same world');
  });

  test('the story alone is enough to reach the end', () async {
    final t = await TestGame.start();
    final p = Player(t);
    for (final o in operations.where((o) => o.kind == OpKind.story)) {
      await p.finish(o);
    }
    expect(t.world.opsDone, contains('op_halo'));
  });

  test('an event with the same id only counts once', () async {
    final t = await TestGame.start();
    const d = Draft(Ev.placeVisited, {
      'place': 'coit',
      'reward': {'signal': 10},
    }, 'same');
    expect(await t.game.perform(d), isNotNull);
    final before = t.world.signal;
    expect(await t.game.perform(d), isNull);
    expect(t.world.signal, before);
  });

  test('a lost reaction is not paid twice after a restart', () async {
    final t = await TestGame.start();
    await Player(t).finish(operations.first);
    final scrip = t.world.scrip;
    final again = await TestGame.start(store: t.store, at: t.now);
    await again.game.perform(const Draft(Ev.photoDeleted));
    expect(again.world.scrip, scrip);
    expect(again.world.opsDone.length, 1);
  });

  test('cycles run out, come back and never pass the cap', () async {
    final t = await TestGame.start();
    expect(t.world.cycles(t.now), 40);
    await t.game.trace(entityById['kiosk12']!, 'scan');
    expect(t.world.cycles(t.now), closeTo(37, .01));
    t.wait(const Duration(hours: 3));
    expect(t.world.cycles(t.now), t.world.cycleCap);
    expect(t.world.heat(t.now), 0);
  });

  test('research changes the simulation', () async {
    final t = await TestGame.start();
    final cap = t.world.cycleCap;
    expect(await t.game.unlock(abilityById['sw_root']!), isNull);
    expect(t.world.cycleCap, cap + 10);
    expect(await t.game.unlock(abilityById['sw_choir']!), contains('Needs'));
    final v = vehicleById['courier']!;
    final before = t.world.priceOf(v);
    await t.game.perform(const Draft(Ev.researchUnlocked, {'ability': 'mo_haggle'}));
    expect(t.world.priceOf(v), lessThan(before));
    expect(t.world.mods[Mod.dealerDiscount], .15);
  });

  test('a delivery arrives once, even after the app was closed', () async {
    final t = await TestGame.start();
    final p = placeById['ferry']!;
    await t.game.requestDelivery(vehicleById['gnat']!, dest: 'ferry', lat: p.lat, lon: p.lon);
    expect(t.game.deliveryBlock(vehicleById['gnat']!, p.lat, p.lon), 'One delivery at a time');
    final again = await TestGame.start(store: t.store, at: t.now.add(const Duration(hours: 1)));
    await again.game.settleDeliveries();
    await again.game.settleDeliveries();
    expect(again.world.deliveries.single.arrived, isTrue);
    expect(again.world.count('deliveryArrived'), 1);
  });

  test('cancelling a delivery refunds the fee', () async {
    final t = await TestGame.start();
    final p = placeById['ferry']!, scrip = t.world.scrip;
    await t.game.requestDelivery(vehicleById['gnat']!, dest: 'ferry', lat: p.lat, lon: p.lon);
    expect(t.world.scrip, lessThan(scrip));
    await t.game.cancelDelivery(t.world.activeDelivery!);
    expect(t.world.scrip, scrip);
    expect(t.world.activeDelivery, isNull);
  });

  test('apps are paid for once and can be removed and brought back', () async {
    final t = await TestGame.start();
    final deck = appById['deck']!, scrip = t.world.scrip;
    expect(await t.game.install(deck), isNull);
    expect(t.world.scrip, scrip - deck.price);
    await t.game.perform(const Draft(Ev.moduleRemoved, {'app': 'deck'}));
    expect(t.world.canOpen('deck'), isFalse);
    expect(await t.game.install(deck), isNull);
    expect(t.world.scrip, scrip - deck.price);
  });

  test('reset starts over, and a backup brings everything back', () async {
    final t = await TestGame.start();
    await Player(t).finish(operations.first);
    final events = await t.store.events(), before = summary(t.world);
    await t.game.reset();
    expect(t.world.opsDone, isEmpty);
    await t.store.restore(events, {
      'pins': {
        'a': {'name': 'Home'},
      },
    });
    final again = await TestGame.start(store: t.store, at: t.now, begin: false);
    expect(summary(again.world), before);
    expect(again.container.read(docsProvider('pins')), {
      'a': {'name': 'Home'},
    });
  });

  test('content has no broken references', () {
    for (final a in abilities) {
      for (final n in a.needs) {
        expect(abilityById, contains(n));
      }
      if (a.lesson != null) expect(lessonById, contains(a.lesson));
      if (a.action != null) expect(actionCost, contains(a.action));
      expect(a.effect, isNotEmpty);
    }
    for (final e in entities) {
      expect(placeById, contains(e.place), reason: e.id);
      for (final l in e.links) {
        expect(entityById, contains(l), reason: e.id);
      }
      for (final x in e.actions) {
        expect(actionCost, contains(x));
      }
    }
    for (final o in operations) {
      for (final n in o.needs) {
        expect(operationById, contains(n));
      }
      for (final s in o.steps) {
        final app = Uri.parse(s.route!).pathSegments[1];
        expect(appById, contains(app), reason: '${o.id}: ${s.route}');
        if (s.place != null) expect(placeById, contains(s.place));
        if (s.where['entity'] case final String id)
          expect(entityById[id]!.actions, contains(s.where['action']));
      }
    }
    for (final m in threads.values.expand((m) => m)) {
      expect(m.answers.length, m.choices.length);
      if (m.after != null) expect(operationById, contains(m.after));
    }
    for (final p in posts) {
      expect(personById, contains(p.author));
      if (p.after != null) expect(operationById, contains(p.after));
    }
    for (final a in articles) {
      if (a.app != null) expect(appById, contains(a.app));
    }
    expect(Store, isNotNull);
  });
}
