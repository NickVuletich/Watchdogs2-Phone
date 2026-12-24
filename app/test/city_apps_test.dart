import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/position.dart';
import 'package:halftone/design/widgets.dart';

import 'phone.dart';

void main() {
  testWidgets('travel to a place and check in', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/atlas');
    await p.settle(2000);
    await p.shot('atlas');
    await p.open('/app/atlas?place=coit');
    await p.shot('atlas_place');
    await p.tap('Route');
    await p.shot('atlas_route');
    await p.tap(find.textContaining('Travel,'));
    expect(p.container.read(positionProvider).travel, isNotNull);
    await p.wait(const Duration(seconds: 3));
    await p.shot('atlas_travel');
    await p.wait(const Duration(seconds: 60));
    for (var i = 0; i < 62; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    await p.settle();
    expect(p.world.visited, contains('coit'));
  });

  testWidgets('buy, send and receive a vehicle', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['wheels']!);
    await p.game.perform(
      const Draft(Ev.sceneRun, {
        'reward': {'scrip': 3000, 'signal': 400},
      }),
    );
    await p.open('/app/wheels');
    await p.shot('wheels');
    await p.open('/app/wheels/courier');
    await p.shot('wheels_one');
    await p.hold(find.byType(HoldButton));
    expect(p.world.garage, contains('courier'));
    await p.tap('Send it somewhere');
    await p.tap('Coit Tower');
    await p.shot('wheels_confirm');
    await p.hold(find.byType(HoldButton));
    expect(p.world.activeDelivery, isNotNull);
    await p.wait(const Duration(seconds: 20));
    await p.shot('wheels_live');
    await p.wait(const Duration(minutes: 5));
    expect(p.world.activeDelivery, isNull);
    expect(p.world.riding, 'courier');
    await p.game.install(appById['scout']!);
    await p.open('/app/scout');
    await p.shot('scout');
  });
}
