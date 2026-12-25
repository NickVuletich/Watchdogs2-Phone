import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/ghosts/hunt.dart';
import 'package:halftone/apps/ghosts/scene.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:material_ui/material_ui.dart';

import '../test/phone.dart';

void main() {
  test('what is aimed at is where it is drawn', () {
    for (final (y, p, r) in [(.0, .0, .0), (2.9, .3, .2), (-3.0, -.4, -.3)]) {
      final v = Gaze(const Size(400, 800), y, p, r);
      for (final at in const [Offset(200, 400), Offset(30, 90), Offset(380, 700)]) {
        final (a, b) = v.aim(at);
        final back = v.place(a, b)!;
        expect((back - at).distance, lessThan(.01));
      }
      expect(v.place(y + math.pi, 0), isNull);
    }
  });

  test('nobody survives standing still, a good hunter gets far', () {
    final lazy = Hunt(1);
    for (var i = 0; !lazy.over && i < 60 * 300; i++) {
      lazy.step(1 / 60);
    }
    expect((lazy.over, lazy.score, lazy.wave), (true, 0, 1));

    final h = Hunt(2), r = math.Random(4);
    for (var i = 0; !h.over && i < 60 * 600; i++) {
      h.step(1 / 60);
      if (i % 26 != 0) continue;
      final near = [
        for (final p in h.phantoms)
          if (!p.caught) p,
      ]..sort((a, b) => a.far.compareTo(b.far));
      if (near.isEmpty) continue;
      h.fire(near.first.yaw + (r.nextDouble() - .5) * .16, near.first.pitch);
    }
    debugPrint('debug: wave ${h.wave}, score ${h.score}, ${h.total} caught in ${h.time.round()} s, $h');
    expect(h.wave, greaterThan(4));
    expect(h.caught[Kind.howler] ?? 0, greaterThan(0));
  });

  testWidgets('a hunt from the first page to the result', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['ghosts']!);
    await p.open('/app/ghosts');
    await p.shot('ghosts');
    await p.tap('Start the hunt');
    for (var i = 0; i < 130; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    await p.shot('ghosts_play');
    // Drag round, then tap everywhere.
    await t.dragFrom(const Offset(300, 500), const Offset(-200, 0));
    for (var i = 0; i < 40; i++) {
      await t.tapAt(Offset(60.0 + i % 8 * 45, 300.0 + i % 5 * 60));
      await t.pump(const Duration(milliseconds: 90));
    }
    await p.shot('ghosts_play2');
    for (var i = 0; i < 3000 && p.world.hunts.isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 45));
      if (i % 40 == 0) await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    }
    await p.settle();
    expect(p.world.hunts, hasLength(1));
    await p.shot('ghosts_done');
    await p.tap('Leave');
    await p.shot('ghosts_after');
  });
}
