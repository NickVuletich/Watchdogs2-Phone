import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/scout/feed.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/content/lessons.dart';
import 'package:halftone/core/content/people.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

void main() {
  testWidgets('answer a message and get one back', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/crew');
    await p.shot('crew');
    await p.tap('Pica');
    await p.tap('Who is this?');
    await p.wait(const Duration(seconds: 2));
    expect(p.world.replies['pica1'], 0);
    expect(find.text(threads['pica']!.first.answers.first), findsOneWidget);
    await p.shot('crew_pica');
    final before = p.world.signal;
    await p.game.perform(const Draft(Ev.messageReplied, {'message': 'pica1', 'choice': 1}, 'reply:pica1'));
    expect(p.world.replies['pica1'], 0, reason: 'one answer for each message');
    expect(p.world.signal, before);
  });

  testWidgets('post, collect likes and comments, like and follow', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/scout/feed');
    await p.shot('feed');
    await p.open('/app/scout/feed/new');
    await t.enterText(find.byType(TextField), 'The kiosks say hello.');
    await p.settle();
    await p.shot('feed_new');
    await p.tap('Post');
    await p.settle();
    final post = p.world.userPosts.single;
    expect(post.reach, greaterThan(0));
    expect(find.text('The kiosks say hello.'), findsOneWidget);
    expect(commentsOn(post, p.game.now), isEmpty);
    await p.wait(const Duration(minutes: 20));
    expect(commentsOn(post, p.game.now), isNotEmpty);
    expect(feed(p.world, p.game.now).any((e) => e.id == 'e_post'), isTrue, reason: 'others react');
    await p.open('/app/scout/feed/${post.id}');
    await p.shot('feed_one');
    await p.open('/app/scout/feed/kern');
    await p.tap('Follow');
    expect(p.world.following, contains('kern'));
    await p.shot('feed_kern');
    await p.tap(find.bySemanticsLabel('Like').first);
    expect(p.world.liked, hasLength(1));
  });

  testWidgets('install, pause, remove and reinstall an app', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/deck');
    expect(find.text('Install for §80'), findsOneWidget, reason: 'a missing app opens its App Shop page');
    await p.tap('Install for §80');
    await p.wait(const Duration(seconds: 2));
    expect(p.world.canOpen('deck'), isTrue);
    expect(p.world.scrip, 220);
    await p.shot('depot_one');
    await p.open('/');
    expect(find.text('Music'), findsOneWidget);
    await p.open('/app/depot/deck');
    await p.tap(find.byType(InkSwitch));
    expect(p.world.canOpen('deck'), isFalse);
    await p.tap('Resume');
    await p.hold(find.byType(HoldButton));
    expect(p.world.isInstalled('deck'), isFalse);
    expect(p.game.installBlock(appById['deck']!), isNull);
    await p.tap('Install');
    await p.wait(const Duration(seconds: 2));
    expect(p.world.scrip, 220, reason: 'paid once');
    await p.open('/app/depot');
    await p.shot('depot');
  });

  testWidgets('finish a lesson, wrong answers do not pass', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/guide');
    await p.shot('guide');
    final l = lessonById['heat']!;
    await p.open('/app/guide/heat');
    for (final _ in l.pages) {
      await p.tap('Next');
    }
    for (final (i, q) in l.quiz.indexed) {
      await p.tap(q.options.firstWhere((o) => o != q.options[q.right]));
      expect(find.text('Next'), findsNothing);
      if (i == 0) await p.shot('guide_quiz');
      await p.tap(q.options[q.right]);
      await p.tap(i + 1 == l.quiz.length ? 'Finish' : 'Next');
    }
    expect(p.world.lessons, {'heat'});
    await p.open('/app/guide/start');
    await p.game.perform(const Draft(Ev.photoTaken, {'photo': 'x'}));
    // Enough for a few of the awards.
    for (var i = 0; i < 5; i++) {
      await p.game.perform(Draft(Ev.runDone, {'course': 'mission', 'score': 1500 + i * 900, 'metres': 4900}));
      await p.game.perform(const Draft(Ev.huntDone, {'score': 2400, 'wave': 6, 'hits': 50, 'shots': 70}));
      await p.game.perform(const Draft(Ev.duelDone, {'rival': 'kern', 'kind': 'crew', 'won': true}));
      await p.game.perform(Draft(Ev.filmMade, {'film': 'x$i', 'seconds': 9}));
    }
    expect(p.world.earned, containsAll(['r_run', 'r_hunt', 'r_duel', 'r_film']));
    await p.open('/app/ops/awards');
    await p.settle(3000);
    await p.shot('awards');
    await p.tap(find.bySemanticsLabel(RegExp('^Nothing There')));
    await p.shot('awards_one');
    await t.tapAt(const Offset(200, 300));
    await p.settle();
    await p.tap('Numbers');
    await p.shot('awards_numbers');
  });
}
