import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/dailies.dart';
import 'package:halftone/core/content/vehicles.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';

import '../test/phone.dart';

/// Events that finish [d] at once.
Iterable<Draft> _finish(Daily d) => [
  for (var i = 0; i < (d.sum == null ? d.goal : 1); i++)
    Draft(d.on, {
      ...d.where,
      if (d.sum != null) d.sum!: d.goal,
      if (d.on == Ev.breakerSolved) 'level': 1,
      if (d.on == Ev.placeVisited) 'place': i.isEven ? 'ferry' : 'coit',
    }),
];

void main() {
  test('three a day, from three apps, the same on every phone', () {
    final seen = <String>{};
    for (var i = 0; i < 60; i++) {
      final day = DateTime(2026, 6, 1 + i), three = dailiesOf(day);
      expect(three.map((d) => d.app).toSet(), hasLength(3));
      expect(
        [for (final d in dailiesOf(day.add(const Duration(hours: 23)))) d.id],
        [for (final d in three) d.id],
      );
      expect(weekliesOf(day), hasLength(3));
      seen.addAll(three.map((d) => d.id));
    }
    expect(seen, hasLength(greaterThan(9)));
    expect(weekKey(DateTime(2026, 6, 7)), 'w2026-06-01');
    expect(vehicles, isNotEmpty);
  });

  testWidgets('finish, collect, and keep a row', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/tasks');
    await p.shot('tasks_new');
    for (var day = 0; day < 3; day++) {
      final now = p.game.now, three = dailiesOf(now);
      for (final d in three) {
        for (final e in _finish(d)) {
          await p.game.perform(e);
        }
      }
      await p.settle(5000);
      expect(p.game.dailiesReady, greaterThanOrEqualTo(3));
      if (day == 1) await p.shot('tasks_ready');
      for (final d in three) {
        await p.tap(d.name);
        final paid = p.world.recent.lastWhere((e) => e.type == Ev.dailyDone), had = p.world.scrip;
        expect((paid.str('daily'), paid.reward.scrip), (d.id, (d.scrip * (1 + day * .1)).round()));
        await p.tap(d.name);
        expect(p.world.scrip, had, reason: 'it pays once');
      }
      expect(p.world.streak(now), day + 1);
      if (day < 2) await p.wait(const Duration(days: 1));
    }
    expect(p.world.earned, contains('r_streak'));
    await p.settle(5000);
    await p.shot('tasks');
    await p.wait(const Duration(days: 2));
    expect(p.world.streak(p.game.now), 0);
  });
}
