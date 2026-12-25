import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/rivals/boards.dart';
import 'package:halftone/apps/rivals/duel.dart';
import 'package:halftone/apps/rivals/play.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/services/actions.dart';

import '../test/phone.dart';

void main() {
  test('both sides get the same board, surges do harm, and it can be mended', () {
    for (var seed = 1; seed < 40; seed++) {
      final d = Duel(seed * 977);
      expect(d.blue.p.tiles, d.red.p.tiles);
      while (d.blue.surges == 0) {
        expect(d.blue.mend(), isTrue);
      }
      while (d.red.live.length < 5) {
        expect(d.red.mend(), isTrue);
      }
      final before = [...d.red.p.tiles];
      d.surge(fromBlue: true);
      expect(d.red.p.tiles, isNot(before));
      for (var i = 0; i < d.red.p.tiles.length; i++) {
        var t = d.red.dealt(i);
        for (var k = 0; k < (d.red.turns[i] ?? 0) % 4; k++) {
          t = ((t << 1) | (t >> 3)) & 15;
        }
        expect(t, d.red.p.tiles[i]);
      }
      while (!d.red.closed) {
        expect(d.red.mend(), isTrue);
      }
      expect((d.check(), d.winner, d.wins[1]), (true, 1, 1));
    }
  });

  testWidgets('a duel with Kern, and the boards', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['rivals']!);
    await p.open('/app/rivals');
    await p.shot('rivals');
    await p.tap('Kern');
    await p.shot('rivals_count');
    // Nobody touches blue, so Kern closes two boards.
    for (var i = 0; i < 6000 && p.world.duels.isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
      if (i == 340) await p.shot('rivals_play');
      if (find.text('Next round').evaluate().isNotEmpty) {
        await p.shot('rivals_round');
        await p.tap('Next round');
      }
      if (i % 40 == 0) await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    }
    await p.settle();
    final e = p.world.duels.single;
    expect((e.flag('won'), e.integer('red'), e.str('kind')), (false, 2, 'crew'));
    await p.shot('rivals_lost');
    await p.tap('Leave');
    await p.tap('Boards');
    await p.shot('rivals_boards');
    await p.tap('Played');
    await p.shot('rivals_played');
    expect(
      standing(p.world, Board.run, DateTime(2026, 6, 3, 9, 41), 'Me').map((r) => r.score),
      hasLength(10),
    );
  });

  testWidgets('two people on one phone', (t) async {
    final p = await Phone.start(t);
    await p.game.install(appById['rivals']!);
    await p.open('/app/rivals/same');
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final boards = find.byType(BoardView);
    expect(boards, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      final s = t.widget<BoardView>(boards.at(i)).s;
      // Taps by hand, in the order the crew would take.
      final twin = Side(0, 4)..p.tiles.setAll(0, s.p.solution);
      expect(twin.p.tiles, s.p.solution);
      final box = t.getRect(boards.at(i)), cell = box.width / 4;
      for (var k = 0; k < (i == 0 ? 9 : 16); k++) {
        while (s.p.tiles[k] != s.p.solution[k]) {
          var at = Offset(k % 4 + .5, k ~/ 4 + .5) * cell;
          // Red sits on the other side of the table.
          if (i == 0) at = Offset(box.width, box.height) - at;
          final was = s.p.tiles[k];
          await t.tapAt(box.topLeft + at);
          expect(s.p.tiles[k], isNot(was));
          await t.pump(const Duration(milliseconds: 40));
        }
      }
      if (i == 0) await p.shot('rivals_same');
    }
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Round 1 to blue'), findsOneWidget);
    await p.shot('rivals_same_won');
  });

  testWidgets('a phone nearby: the dealer decides who was first', (t) async {
    const channel = MethodChannel('halftone/nearby');
    final sent = <Map<String, Object?>>[];
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'send') sent.add((jsonDecode(c.arguments as String) as Map).cast());
      return null;
    });
    addTearDown(() => m.setMockMethodCallHandler(channel, null));
    Future<void> tell(String method, [Object? arg]) async {
      await m.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method, arg)),
        (_) {},
      );
      await t.pump(const Duration(milliseconds: 60));
    }

    final p = await Phone.start(t);
    await p.game.install(appById['rivals']!);
    await p.open('/app/rivals');
    await p.tap('A phone nearby');
    await p.shot('rivals_near');
    await tell('joined', {'name': 'Second phone'});
    expect(sent.last['t'], 'hi');
    // Nonsense from the other side is left alone.
    await tell('got', 'not json');
    await tell('got', '{"t":"deal","seed":"x"}');
    await tell('got', '{"t":"hi","n":-1}');
    expect(sent.last['t'], 'deal');
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await tell('got', '{"t":"live","v":0.6}');
    await t.pump(const Duration(milliseconds: 600));
    await p.shot('rivals_near_play');
    await tell('got', '{"t":"closed","round":3}');
    expect(find.text('Next round'), findsNothing);
    await tell('got', '{"t":"closed","round":0}');
    expect((sent.last['t'], sent.last['you']), ('won', true));
    expect(find.text('Round 1 to red'), findsOneWidget);
    await p.tap('Next round');
    expect(sent.last['t'], 'ready');
    await tell('got', '{"t":"ready"}');
    expect(find.text('Round 1 to red'), findsNothing);
    await tell('left');
    expect(find.text('Second phone has left'), findsOneWidget);
    await p.shot('rivals_near_left');
    await p.tap('Leave');
    expect(p.world.duels, isEmpty);
  });
}
