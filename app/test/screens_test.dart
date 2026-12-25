import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/settings/sensors.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

const _routes = [
  '/', '/app/ops', '/app/ops/op_wake', '/app/ops/targets', '/app/ops/circuits', '/app/ops/awards',
  '/app/atlas', '/app/atlas?place=ferry', '/app/atlas?place=sim_tower', '/app/research',
  '/app/research/sw_root', '/app/research/botnet', '/app/crew', '/app/crew/pica', '/app/crew/new',
  '/app/crew/a1', '/app/crew/a1/edit', '/app/scout', '/app/scout/feed', '/app/scout/feed/new',
  '/app/scout/feed/moth', '/app/cam', '/app/roll', '/app/wheels', '/app/wheels/gnat', '/app/driver',
  '/app/driver/history', '/app/deck', '/app/deck/now', '/app/deck/find', '/app/guide',
  '/app/guide/heat', '/app/guide/start', '/app/depot', '/app/depot/deck', '/app/settings',
  '/app/film',
  '/app/rivals',
  '/app/rivals/same',
  '/app/rivals/kern',
  '/app/ghosts',
  '/app/ghosts/hunt',
  '/app/dash',
  '/app/dash/mission',
  '/app/dash/walk',
  '/app/dash/log',
  '/app/tasks',
  '/app/clock',
  '/app/clock/timer',
  '/app/clock/watch',
  '/app/clock/world', //
  '/app/settings/you',
  '/app/settings/weather',
  '/app/settings/look',
  '/app/settings/alerts',
  '/app/settings/privacy',
  '/app/settings/check', '/app/settings/sensors', '/app/settings/home', '/app/settings/storage',
  '/app/settings/about', '/app/settings/reset', //
];

/// Every screen on a small phone with large text, on a tablet, and at the
/// normal size. Overflow is an error in tests, so opening them is the check.
void main() {
  for (final (name, size, scale) in [
    ('small phone, large text', const Size(320, 568), 1.35),
    ('large phone', const Size(440, 956), 1.0),
    ('tablet', const Size(834, 1112), 1.0),
  ]) {
    testWidgets('every screen fits: $name', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final p = await Phone.start(
        t,
        size: size,
        docs: {
          'contacts': {
            'a1': {
              'name': 'Alexandrina Featherstonehaugh',
              'phone': '+1 415 555 0100',
              'email': 'alexandrina.featherstonehaugh@example.com',
              'note': 'Knows every shortcut south of Market Street',
            },
          },
        },
        more: [
          accelProvider.overrideWith((_) => Stream.value((x: .3, y: -.2, z: 9.7))),
          spinProvider.overrideWith((_) => Stream.value((x: .1, y: .4, z: 0))),
          magnetProvider.overrideWith((_) => Stream.value((x: -20.0, y: 20.0, z: -35.0))),
          pressureProvider.overrideWith((_) => Stream.value(1009.2)),
        ],
      );
      for (final a in catalogue.where((a) => !a.preinstalled)) {
        await p.game.perform(Draft(Ev.moduleInstalled, {'app': a.id}));
      }
      final bad = <String>[];
      var at = '';
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        // The first line says what, the line with a file says where.
        final where = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch('$d')?[0] ?? '';
        bad.add('$at: ${'${d.exception}'.split('\n').first} $where');
      };
      for (final r in _routes) {
        at = r;
        await p.open(r);
        if (size.width < 400 &&
            [
              '/',
              '/app/deck/now',
              '/app/ops',
              '/app/atlas',
              '/app/cam',
              '/app/ops/awards',
              '/app/driver',
              '/app/crew',
            ].contains(r)) {
          await p.shot('small_${r.split('/').last}');
        }
      }
      await p.open('/');
      FlutterError.onError = old;
      expect(bad, isEmpty, reason: bad.join('\n'));
    });
  }
}
