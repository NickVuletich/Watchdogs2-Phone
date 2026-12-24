import 'package:flutter_test/flutter_test.dart';

import 'package:halftone/core/services/prefs.dart';
import 'package:halftone/design/art.dart';

import 'phone.dart';

void main() {
  testWidgets('home, search and alerts', (t) async {
    final p = await Phone.start(t);
    await p.shot('home');
    expect(find.text('Wake the Kiosks'), findsOneWidget);
    await p.tap('Search');
    await p.shot('drawer');
    await t.tapAt(const Offset(200, 40));
    await p.settle();
  });

  testWidgets('moving artwork can be switched off and on again', (t) async {
    final p = await Phone.start(
      t,
      docs: {
        'prefs': {
          'main': {'motion': 'full'},
        },
      },
    );
    await p.tap('Pick it up');
    await p.tap('That is me');
    for (var i = 0; i < 4; i++) {
      await p.tap('Moving wallpaper');
    }
    await p.tap('Switch it on');
    for (final app in ['', 'app/swarm', 'app/trace', 'app/research']) {
      await p.open('/$app');
      for (final motion in ['calm', 'full', 'off', 'full']) {
        await p.container.read(prefsProvider.notifier).set('motion', motion);
        await p.settle();
      }
    }
  });

  test('a stopped clock carries on where it was', () {
    final clock = ArtClock(const TestVSync(), start: 2)..running = true;
    clock
      ..running = false
      ..running = true
      ..running = true;
    expect(clock.value, 2);
    clock.dispose();
  });
}
