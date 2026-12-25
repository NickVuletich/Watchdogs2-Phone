import 'dart:ui';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/game.dart';

import 'phone.dart';

/// What a screen reader needs: every named control can be used, and says its
/// name once.
void main() {
  testWidgets('every labelled button and switch can be activated', (t) async {
    final p = await Phone.start(t, size: const Size(440, 1600));
    await p.game.perform(
      const Draft(Ev.testGrant, {
        'reward': {'scrip': 90000, 'signal': 9000, 'points': 9},
      }),
    );
    await p.settle();
    final bad = <String>{};
    void check(String where) {
      void visit(SemanticsNode n) {
        final d = n.getSemanticsData(), f = d.flagsCollection;
        final off = f.isEnabled == Tristate.isFalse || f.isHidden;
        final control = f.isButton || f.isToggled != Tristate.none;
        if (control && !off && !d.hasAction(SemanticsAction.tap)) bad.add('$where: "${d.label}" has no tap');
        final lines = d.label.split('\n');
        // A tap without a role is announced as plain text.
        final role = control || f.isTextField || f.isLink || f.isSelected != Tristate.none;
        if (d.hasAction(SemanticsAction.tap) && !role && d.label.isNotEmpty)
          bad.add('$where: "${d.label}" has no role');
        if (control && lines.skip(1).any((l) => l.length > 3 && lines[0].startsWith(l)))
          bad.add('$where: "${d.label}" is read twice');
        // A button that swallowed the text around it.
        if (control && lines.length > 5) bad.add('$where: "${d.label}" reads out the page');
        n.visitChildren((c) {
          visit(c);
          return true;
        });
      }

      // ignore: deprecated_member_use
      visit(t.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
    }

    check('/');
    for (final a in catalogue) {
      if (!p.world.isInstalled(a.id)) expect(await p.game.install(a), isNull);
    }
    for (final a in catalogue) {
      await p.open('/app/${a.id}');
      check(a.id);
    }
    for (final s in ['look', 'alerts', 'privacy', 'check', 'sensors', 'home', 'storage']) {
      await p.open('/app/settings/$s');
      check('settings/$s');
    }
    await p.container.read(docsProvider('contacts').notifier).put('a1', {'name': 'Ada', 'phone': '555 0100'});
    for (final r in [
      'ops/targets', 'ops/circuits', 'ops/awards', 'research/botnet', 'scout/feed', 'scout/feed/moth', //
      'deck/find', 'crew/a1', 'crew/new', 'crew/pica', 'driver/history',
      'clock/timer',
      'clock/watch',
      'clock/world',
      'rivals/boards',
      'rivals/log',
      'rivals/same',
      'rivals/kern', //
      'dash/mission', 'dash/walk', 'dash/log', 'ghosts/hunt', 'guide/film',
    ]) {
      await p.open('/app/$r');
      check(r);
    }
    for (final (app, tab) in [
      ('rivals', 'Boards'), ('rivals', 'Played'), ('dash', 'On foot'), ('roll', 'Albums'), //
    ]) {
      await p.open('/app/$app');
      await p.tap(tab);
      check('$app, $tab');
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
