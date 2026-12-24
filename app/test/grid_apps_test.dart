import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/breaker/puzzle.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/content/entities.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

void main() {
  test('every circuit starts broken and can be solved', () {
    for (var l = 1; l <= 24; l++) {
      final p = Puzzle(l);
      expect(p.solved, isFalse, reason: 'level $l');
      while (p.hint() != null) {}
      expect(p.solved, isTrue, reason: 'level $l');
    }
  });

  testWidgets('scan, link, research and follow the job', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/ops/op_wake');
    await p.shot('ops_job');
    await p.open('/app/ops');
    await p.shot('ops');
    await p.open('/app/trace/kiosk12');
    await p.shot('trace_new');
    await p.tap('Scan');
    expect(p.world.scanned, contains('kiosk12'));
    await p.tap('Link node');
    expect(p.world.nodes, contains('kiosk12'));
    for (final id in ['cam_park', 'vend4', 'mira']) {
      await p.game.trace(entityById[id]!, 'scan');
    }
    await p.settle(3000);
    await p.shot('trace');
    await p.open('/app/swarm');
    await p.shot('swarm');
    await p.open('/app/research/sw_root');
    await p.shot('research_pick');
    await p.hold(find.byType(HoldButton));
    expect(p.world.unlocked, contains('sw_root'));
    await p.open('/app/research');
    await p.shot('research');
  });

  testWidgets('a circuit can be played to the end', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['breaker']!);
    await p.open('/app/breaker');
    await p.shot('breaker');
    await p.tap('1');
    final model = Puzzle(1);
    await p.shot('breaker_play');
    for (var i = 0; i < model.tiles.length; i++) {
      while (model.tiles[i] != model.solution[i]) {
        model.turn(i);
        final n = model.size, box = t.getRect(find.byType(GridView));
        await t.tapAt(box.topLeft + Offset((i % n + .5) * box.width / n, (i ~/ n + .5) * box.height / n));
        await t.pump(const Duration(milliseconds: 20));
      }
    }
    await p.settle();
    expect(p.world.breakerStars[1], isNotNull);
    await p.shot('breaker_won');
  });
}
