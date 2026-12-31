import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/position.dart';
import 'package:halftone/core/services/prefs.dart';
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
    await p.open('/app/scout');
    await p.shot('scout');
  });

  testWidgets('a real position far from the city: the map says so and offers a way on', (t) async {
    final p = await Phone.start(
      t,
      docs: {
        'prefs': {
          'main': <String, Object?>{'motion': 'calm', 'intro': true, 'realPosition': true},
        },
      },
      more: [positionProvider.overrideWith(() => _Real((lat: 40.71, lon: -74.0, accuracy: 9, course: null)))],
    );
    await p.open('/app/atlas');
    expect(find.text('You are outside this map'), findsOneWidget);
    await p.shot('atlas_away');
    await p.tap('You are outside this map');
    await p.shot('atlas_away_sheet');
    await p.tap('Walk the story city');
    expect(p.container.read(prefsProvider).realPosition, isFalse);
    expect(find.text('You are outside this map'), findsNothing);
    await p.settle(3000);
  });

  testWidgets('an approximate position is named as one', (t) async {
    final p = await Phone.start(
      t,
      docs: {
        'prefs': {
          'main': <String, Object?>{'motion': 'calm', 'intro': true, 'realPosition': true},
        },
      },
      more: [
        positionProvider.overrideWith(() => _Real((lat: 37.77, lon: -122.42, accuracy: 2400, course: 90))),
      ],
    );
    await p.open('/app/atlas');
    expect(find.text('Your position is only approximate'), findsOneWidget);
    await p.shot('atlas_rough');
  });
}

/// A phone that knows where it is.
class _Real extends PositionService {
  _Real(this.fix);
  final Fix fix;
  @override
  Position build() => super.build().copy(fix: fix);
  @override
  Future<bool> startReal() async => true;
}
