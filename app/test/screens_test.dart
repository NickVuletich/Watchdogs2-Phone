import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/scope/scope.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

const _routes = [
  '/', '/app/ops', '/app/ops/op_wake', '/app/atlas', '/app/atlas?place=ferry', '/app/research',
  '/app/trace', '/app/swarm', '/app/crew', '/app/crew/pica', '/app/chorus', '/app/chorus/new',
  '/app/chorus/moth', '/app/cam', '/app/roll', '/app/wheels', '/app/wheels/gnat', '/app/scout',
  '/app/breaker', '/app/deck', '/app/deck/now', '/app/earshot', '/app/scope', '/app/mirror',
  '/app/relay', '/app/records', '/app/guide', '/app/guide/heat', '/app/guide/start', '/app/depot',
  '/app/depot/deck', '/app/settings', '/app/settings/you', '/app/settings/look', '/app/settings/alerts',
  '/app/settings/privacy', '/app/settings/storage', '/app/settings/about', '/app/settings/reset', //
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
            ['/', '/app/deck/now', '/app/ops', '/app/atlas', '/app/cam', '/app/records'].contains(r)) {
          await p.shot('small_${r.split('/').last}');
        }
      }
      await p.open('/');
      FlutterError.onError = old;
      expect(bad, isEmpty, reason: bad.join('\n'));
    });
  }
}
