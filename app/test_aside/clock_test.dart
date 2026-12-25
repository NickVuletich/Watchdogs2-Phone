import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/clock/world.dart';
import 'package:halftone/core/services/clockwork.dart';
import 'package:halftone/core/services/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' show timeZoneDatabase;

import '../test/phone.dart';

void main() {
  test('when an alarm rings next', () {
    // A Wednesday.
    final now = DateTime(2026, 6, 3, 21, 41);
    const a = Alarm(id: 'a', hour: 7, minute: 30);
    expect(a.after(now), DateTime(2026, 6, 4, 7, 30));
    expect(a.copy(hour: 21, minute: 41).after(now), DateTime(2026, 6, 4, 21, 41));
    expect(a.copy(hour: 22).after(now), DateTime(2026, 6, 3, 22, 30));
    expect(a.copy(days: {3}).after(now), DateTime(2026, 6, 10, 7, 30));
    expect(a.copy(days: {1, 6}).after(now), DateTime(2026, 6, 6, 7, 30));
    expect(
      Alarm.of('a', a.copy(days: {5, 1}, tone: 'copper').toJson()).toJson(),
      containsPair('days', [1, 5]),
    );
    expect(
      newUuid(),
      matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')),
    );
  });

  test('every city has a zone', () {
    tz.initializeTimeZones();
    expect(worldCities.values.where((z) => !timeZoneDatabase.locations.containsKey(z)), isEmpty);
  });

  testWidgets('set an alarm, let it ring, snooze it', (t) async {
    tz.initializeTimeZones();
    final p = await Phone.start(t), bell = p.container.read(bellProvider) as QuietBell;
    await p.open('/app/clock');
    await p.tap('Set an alarm');
    await p.shot('clock_edit');
    await p.tap('Copper');
    expect(bell.now, 'copper');
    await p.tap('Save');
    expect(bell.now, isNull);
    expect(find.text('Rings in 9 h 19 min'), findsOneWidget);
    await p.shot('clock');
    await p.wait(const Duration(hours: 9, minutes: 18, seconds: 30));
    expect(bell.now, isNull);
    await p.wait(const Duration(seconds: 35));
    expect(bell.now, 'copper');
    await p.shot('ringing');
    await p.tap('Nine more minutes');
    expect(bell.now, isNull);
    expect(p.container.read(alarmsProvider).single.on, isFalse, reason: 'it was for one day');
    await p.wait(const Duration(minutes: 9, seconds: 2));
    expect(bell.now, 'copper');
    await p.tap('Stop');
    expect((bell.now, p.container.read(timersProvider).length), (null, 0));
  });

  testWidgets('timers, stopwatch and other cities', (t) async {
    final p = await Phone.start(t), bell = p.container.read(bellProvider) as QuietBell;
    await p.open('/app/clock/timer');
    await p.tap('10');
    await p.tap('Start');
    expect(find.text('10:00'), findsOneWidget);
    await p.wait(const Duration(minutes: 4));
    await p.tap(find.bySemanticsLabel('Pause'));
    await p.wait(const Duration(hours: 1));
    expect(bell.now, isNull);
    await p.tap(find.bySemanticsLabel('One more minute'));
    await p.tap(find.bySemanticsLabel('Go on'));
    final left = p.container.read(timersProvider).single.remaining(p.container.read(clockProvider)());
    expect(left.inSeconds, closeTo(420, 3));
    await p.shot('clock_timer');
    await p.open('/app/clock/watch');
    await p.tap('Start');
    await p.wait(const Duration(seconds: 42));
    await p.tap('Lap');
    await p.wait(const Duration(seconds: 31));
    await p.tap('Lap');
    await p.tap('Stop');
    expect(find.text('Fastest'), findsOneWidget);
    await p.shot('clock_watch');
    await p.open('/app/clock/world');
    expect(find.text('Tokyo'), findsOneWidget);
    await p.shot('clock_world');
    await p.tap('Add a city');
    await t.enterText(find.byType(EditableText), 'zag');
    await p.settle();
    await p.tap('Zagreb');
    expect(find.text('Zagreb'), findsOneWidget);
  });

  testWidgets('the alarm service of the system gets every alarm', (t) async {
    const channel = MethodChannel('halftone/alarms');
    final sent = <MethodCall>[], m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(channel, (c) async {
      sent.add(c);
      return c.method == 'ask' ? 'yes' : true;
    });
    addTearDown(() => m.setMockMethodCallHandler(channel, null));
    final p = await Phone.start(t), work = p.container.read(clockworkProvider.notifier);
    final a = Alarm(id: newUuid(), hour: 6, minute: 5, days: const {1, 3});
    await t.runAsync(() => work.save(a));
    await p.settle();
    final args = sent.lastWhere((c) => c.method == 'set').arguments as Map;
    expect((args['hour'], args['minute'], args['id']), (6, 5, a.id));
    expect(args['days'], [1, 3]);
    await t.runAsync(() => work.remove(a.id));
    expect(sent.last.method, 'cancel');
  });
}
