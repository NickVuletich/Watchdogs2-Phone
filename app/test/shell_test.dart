import 'package:flutter_test/flutter_test.dart';

import 'package:halftone/core/services/prefs.dart';
import 'package:halftone/design/art.dart';

import 'package:material_ui/material_ui.dart';

import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';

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

  testWidgets('the keyboard replaces the bottom rail and can be put away', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/chorus/new');
    expect(find.text('Home'), findsOneWidget);
    await p.tap(find.byType(TextField));
    t.view.viewInsets = const FakeViewPadding(bottom: 640);
    addTearDown(t.view.resetViewInsets);
    await p.settle();
    expect(find.text('Home'), findsNothing);
    expect(FocusManager.instance.primaryFocus?.context?.widget, isA<Focus>());
    bool typing() => t.testTextInput.hasAnyClients;
    expect(typing(), isTrue);
    await t.tapAt(const Offset(220, 122));
    await p.settle();
    expect(typing(), isFalse);
  });

  testWidgets('a form in a sheet stays whole above the keyboard', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['relay']!);
    await p.open('/app/relay');
    await p.tap(find.bySemanticsLabel('Connect your home'));
    t.view.viewInsets = FakeViewPadding(bottom: 346 * t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await p.settle();
    final keyboard = t.view.physicalSize.height / t.view.devicePixelRatio - 346;
    final button = t.getRect(find.text('Connect'));
    expect(button.bottom, lessThan(keyboard));
    expect(keyboard - button.bottom, lessThan(70), reason: 'the sheet sits on the keyboard');
    expect(t.getRect(find.text('Your Home Assistant')).top, greaterThan(100));
    await p.shot('keyboard_sheet');
  });

  testWidgets('a search result opens while the keyboard is up', (t) async {
    final p = await Phone.start(t);
    await p.tap('Search');
    t.view.viewInsets = FakeViewPadding(bottom: 346 * t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.enterText(find.byType(TextField), 'breaker');
    await p.settle();
    await p.tap('In Depot');
    t.view.resetViewInsets();
    await p.settle();
    expect(find.text('Install'), findsOneWidget);
  });

  testWidgets('an alert opens although a banner came in meanwhile', (t) async {
    final p = await Phone.start(t);
    await p.settle(9000);
    await t.tapAt(const Offset(60, 84)); // the level strip
    await p.settle();
    expect(find.text('Alerts'), findsWidgets);
    await p.game.perform(
      const Draft(Ev.testGrant, {
        'reward': {'signal': 900},
      }),
    );
    await p.settle(400);
    await p.tap(find.textContaining('Level ').last);
    await p.settle();
    expect(find.text('Alerts'), findsNothing);
    expect(find.text('Research'), findsWidgets);
    expect(t.takeException(), isNull);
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
