import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/dash/course.dart';
import 'package:halftone/apps/dash/walk.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/position.dart';
import 'package:halftone/core/services/routes.dart';
import 'package:material_ui/material_ui.dart';

import '../test/phone.dart';

void main() {
  final streets = Streets(File('assets/map/roads.bin').readAsBytesSync().buffer.asByteData());

  test('every course can be run, and choices matter', () {
    for (final c in courses) {
      final town = Town(streets, (lat: c.lat, lon: c.lon));
      expect(town.out[town.home].length, greaterThanOrEqualTo(3), reason: c.id);
      var lazy = 0, keen = 0;
      for (var seed = 0; seed < 4; seed++) {
        for (final play in [false, true]) {
          final run = Run(town, seed);
          expect(run.drops.where((d) => d.kind == Loot.chip).length, greaterThan(200), reason: c.id);
          double worth(Lane l, Run run) {
            var n = 0.0;
            for (final d in run.drops) {
              if (d.taken) continue;
              for (var m = 4.0; m < l.length - 4; m += 6) {
                final p = l.at(m);
                if ((p.x - d.at.x).abs() + (p.y - d.at.y).abs() > 6) continue;
                n += const {Loot.chip: 1.0, Loot.time: 8.0, Loot.bad: -6.0}[d.kind]!;
                break;
              }
            }
            return n;
          }

          for (var i = 0; !run.over && i < 60 * 400; i++) {
            if (play && i % 20 == 0) {
              // Looks which way out of the next corner has the most on it.
              var best = -1.0;
              var pick = 0;
              for (final wish in const [0, -1, 1]) {
                run.wish = wish;
                final n = worth(town.lanes[run.choice?.lane ?? 0], run);
                if (n > best) (best, pick) = (n, wish);
              }
              run.wish = pick;
            }
            run.step(1 / 60);
            expect(run.along, inInclusiveRange(0, run.lane.length));
          }
          expect(run.over, isTrue);
          expect(run.metres, greaterThan(1700));
          play ? keen += run.score : lazy += run.score;
        }
      }
      expect(keen, greaterThan(lazy), reason: c.id);
      debugPrint('${c.id}: straight on ${lazy ~/ 4}, looking ${keen ~/ 4}');
    }
  });

  test('turning round and dead ends', () {
    final town = Town(streets, (lat: courses.last.lat, lon: courses.last.lon));
    final run = Run(town, 3)..step(.5);
    final before = run.at;
    run.turnBack();
    expect((run.at.x - before.x).abs() + (run.at.y - before.y).abs(), lessThan(.01));
  });

  test('a loop on foot has the length it promises', () {
    for (var seed = 0; seed < 12; seed++) {
      const from = (lat: 37.76, lon: -122.42);
      final pts = Loop.plan(from, 2500, 8, math.Random(seed), seed.isEven ? streets : null);
      expect(pts, hasLength(8));
      expect(pts.last, from);
      var len = metresBetween(from.lat, from.lon, pts.first.lat, pts.first.lon);
      for (var i = 1; i < pts.length; i++) {
        len += metresBetween(pts[i - 1].lat, pts[i - 1].lon, pts[i].lat, pts[i].lon);
      }
      expect(len, inInclusiveRange(1900, 3300));
    }
  });

  testWidgets('a run from the list to the result', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['dash']!);
    await p.open('/app/dash');
    await p.settle();
    await p.shot('dash');
    await p.tap('Mission Grid');
    await p.settle();
    await p.shot('dash_ready');
    await p.tap('Run');
    for (var i = 0; i < 280; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await p.tap(find.bySemanticsLabel('Turn right'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await p.shot('dash_play');
    for (var i = 0; i < 4000 && p.world.runs.isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 40));
      if (i % 50 == 0) await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    }
    await p.settle();
    expect(p.world.runs, hasLength(1));
    expect(p.world.runs.single.integer('metres'), greaterThan(1500));
    await p.shot('dash_done');
    await p.open('/app/dash/log');
    expect(find.text('Mission Grid'), findsOneWidget);
  });

  testWidgets('on foot, with a position that moves', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['dash']!);
    final pos = p.container.read(positionProvider.notifier);
    void at(Spot s) => pos.state = pos.state.copy(fix: (lat: s.lat, lon: s.lon, accuracy: 6, course: null));
    at((lat: 37.76, lon: -122.42));
    await p.open('/app/dash/walk');
    await p.shot('dash_walk');
    await p.tap('Start here');
    final loop = p.container.read(loopProvider)!;
    expect(loop.points, hasLength(5));
    for (final (i, s) in loop.points.indexed) {
      if (i == 2) await p.tap('Skip this one');
      if (i == 2) continue;
      at(s);
      await p.settle();
      if (i == 1) await p.shot('dash_under');
    }
    expect((loop.done.length, loop.skipped.length, loop.next), (4, 1, null));
    await p.tap('Finish');
    expect(p.world.runs.single.flag('real'), isTrue);
    expect(p.world.earned, contains('r_run2'));
    await p.shot('dash_log');
  });
}
