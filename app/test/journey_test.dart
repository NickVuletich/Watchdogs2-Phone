import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/operations.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/core/services/prefs.dart';
import 'package:halftone/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

/// The first evening with the phone, by touch, and then a restart.
void main() {
  testWidgets('introduction, first two jobs, delivery, restart', (t) async {
    final p = await Phone.start(t, docs: {'prefs': {}});
    await p.settle();
    await p.shot('intro');
    await p.tap('Pick it up');
    await t.enterText(find.byType(TextField), 'Ada L');
    await p.tap('That is me');
    await p.shot('intro_setup');
    await p.tap('Switch it on');
    await p.settle();
    expect(p.container.read(prefsProvider).handle, 'ada.l');

    // The home screen points at the job, the job points at the app.
    await p.tap('Wake the Kiosks');
    expect(find.text('Wake the Kiosks'), findsWidgets);
    await p.open('/app/crew/pica');
    await p.tap('What do you need?');
    await p.wait(const Duration(seconds: 2));
    await p.open('/app/ops/targets/kiosk12');
    await p.tap(find.textContaining('Scan').last);
    await p.wait(const Duration(seconds: 3));
    await p.tap(find.textContaining('Link').last);
    await p.wait(const Duration(seconds: 3));
    expect(p.world.opsDone.keys, contains('op_wake'), reason: 'done by touch alone');
    expect(p.world.points, greaterThan(1));
    await p.open('/app/ops');
    await p.shot('journey_ops');

    // The job brought new messages, and Crew shows them.
    expect(p.world.notices.where((n) => n.app == 'crew').length, greaterThan(2));
    await p.open('/app/crew');
    expect(find.textContaining('every node you link'), findsOneWidget);

    for (final a in ['tr_eyes', 'tr_siphon']) {
      await p.open('/app/research/$a');
      await p.hold(find.byType(HoldButton));
    }
    expect(p.world.unlocked, contains('tr_siphon'));
    await p.wait(const Duration(minutes: 5));
    await p.open('/app/ops/targets/kiosk12');
    await p.tap(find.textContaining('Siphon').last);
    await p.wait(const Duration(seconds: 3));
    await p.open('/app/scout/feed/new');
    await t.enterText(find.byType(TextField), 'Check your change.');
    await p.settle();
    await p.tap('Post');
    expect(p.world.opsDone.keys, contains('op_change'));
    expect(p.world.currentStep(operationById['op_change']!), isNull);
    await p.open('/');
    await p.shot('journey_home');

    // Restart: a new app on the same database.
    final w = p.world, store = p.container.read(storeProvider);
    late Boot boot;
    await t.runAsync(() async => boot = await Boot.load(store));
    final again = Game.replay(boot.events);
    expect(
      (again.signal, again.scrip, again.points, again.reach, again.opsDone.length),
      (w.signal, w.scrip, w.points, w.reach, w.opsDone.length),
    );
    expect(again.unlocked, w.unlocked);
    final q = await Phone.start(t, events: boot.events, docs: boot.docs);
    await q.settle();
    expect(q.world.opsDone.keys, containsAll(['op_wake', 'op_change']));
    expect(q.container.read(prefsProvider).name, 'Ada L');
    expect(find.text('Pick it up'), findsNothing, reason: 'the introduction is shown once');
  });
}
