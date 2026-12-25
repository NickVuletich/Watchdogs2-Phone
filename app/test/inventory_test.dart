import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/design/icons.dart';
import 'package:halftone/shell/home.dart';

import 'phone.dart';

GameEvent _e(int i, Ev type, [Map<String, Object?> data = const {}]) =>
    GameEvent(type, data, id: 'e$i', at: DateTime(2026, 6, 1, 20, i));

/// The agreed list of apps, and saves from before it.
void main() {
  test('the phone has the agreed apps and no others', () {
    expect(
      {for (final a in catalogue) a.name},
      {
        'Maps', 'Operations', 'Research', 'Car Delivery', 'Driver', 'App Shop', 'Music', //
        'Camera', 'Gallery', 'Photo Scout', 'Guide', 'Contacts', 'Settings', //
        // Added in version 0.3, from the brief of 24 December 2026.
        'Clock', 'Challenges', 'Director', 'Rivals', 'Phantoms', 'Street Run',
      },
    );
    expect(movedApps.keys.where(appById.containsKey), isEmpty);
    expect([for (final m in movedApps.values) m.app], everyElement(isIn(appById.keys)));
  });

  test('old links keep their place, their page and their question', () {
    String? to(String s) => movedLink(Uri.parse(s));
    expect(to('/app/trace/kiosk12'), '/app/ops/targets/kiosk12');
    expect(to('/app/chorus/new?photo=p1'), '/app/scout/feed/new?photo=p1');
    expect(to('/app/earshot'), '/app/deck/find');
    expect(to('/app/ops/op_wake'), isNull);
    expect(to('/'), isNull);
  });

  test('a save with the old apps opens without them and loses nothing', () {
    final w = Game.replay([
      _e(0, Ev.gameStarted, {
        'reward': {'points': 1, 'scrip': 300},
      }),
      _e(1, Ev.traceAction, {'entity': 'kiosk12', 'action': 'scan', 'cost': 5, 'heat': 1}),
      _e(2, Ev.traceAction, {'entity': 'kiosk12', 'action': 'link', 'cost': 5, 'heat': 1}),
      for (final (i, a) in ['breaker', 'earshot', 'scope', 'mirror', 'relay', 'records'].indexed)
        _e(3 + i, Ev.moduleInstalled, {'app': a, 'spend': 10}),
      _e(20, Ev.moduleToggled, {'app': 'chorus', 'on': false}),
      _e(21, Ev.moduleRemoved, {'app': 'trace'}),
      _e(22, Ev.breakerSolved, {'level': 1, 'stars': 3}),
      _e(23, Ev.recordEarned, {'record': 'r_first', 'name': 'First Impression'}),
    ]);
    expect(w.installed.difference(appById.keys.toSet()), isEmpty);
    expect(w.paused, isEmpty);
    expect(w.canOpen('deck'), isTrue, reason: 'Song Finder was paid for and lives in Music');
    expect((w.scrip, w.nodes.keys.single, w.breakerStars[1]), (240, 'kiosk12', 3));
    expect(w.earned, {'r_first'});
    for (final n in w.notices) {
      expect(appById, contains(n.app));
      expect(movedLink(Uri.parse(n.route!)), isNull);
    }
  });

  testWidgets('home shows named apps with icons, old layouts and links still work', (t) async {
    final p = await Phone.start(
      t,
      docs: {
        'layout': {
          'home': {
            'dock': ['cam', 'trace', 'crew', 'settings'],
            'grid': ['swarm', 'ops', 'chorus', 'atlas'],
          },
        },
      },
    );
    final l = p.container.read(layoutProvider);
    expect(l.dock, ['cam', 'crew', 'settings']);
    expect(l.grid.take(2), ['ops', 'atlas']);
    expect({...l.dock, ...l.grid}, p.world.installed);
    expect(find.byType(AppIcon), findsWidgets);
    for (final (old, now, text) in [
      ('/app/trace/kiosk12', '/app/ops/targets/kiosk12', 'Parking Kiosk 12'),
      ('/app/swarm', '/app/research/botnet', 'Botnet'),
      ('/app/chorus/moth', '/app/scout/feed/moth', '@m0th'),
      ('/app/records', '/app/ops/awards', 'Awards'),
      ('/app/relay', '/app/settings/home', 'Home control'),
      ('/app/scope', '/app/settings/sensors', 'Sensors'),
      ('/app/mirror', '/app/settings/check', 'Privacy check'),
      ('/app/breaker', '/app/ops/circuits', 'Circuits'),
      // Music is not installed yet, so its page in App Shop opens.
      ('/app/earshot', '/app/depot/deck', 'Install for §80'),
    ]) {
      await p.open(old);
      expect(p.router.state.uri.path, now);
      expect(find.text(text), findsWidgets, reason: old);
    }
  });
}
