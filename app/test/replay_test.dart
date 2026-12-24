import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/game.dart';

/// Launch replays every event. This keeps an eye on how long that takes.
void main() {
  test('ten thousand events replay quickly', () {
    final at = DateTime(2026);
    final events = [
      GameEvent(
        Ev.gameStarted,
        const {
          'reward': {'points': 1, 'scrip': 300},
        },
        id: 'start',
        at: at,
      ),
      for (var i = 0; i < 10000; i++)
        GameEvent(
          const [Ev.traceAction, Ev.photoTaken, Ev.trackPlayed, Ev.liked][i % 4],
          {
            'entity': 'kiosk12',
            'action': i % 8 == 0 ? 'scan' : 'distract',
            'cost': 1,
            'heat': 1,
            'photo': 'p$i',
            'post': 'p${i % 9}',
            'on': i.isEven,
            'reward': const {'signal': 1},
          },
          id: 'e$i',
          at: at.add(Duration(minutes: i)),
        ),
    ];
    final w = Stopwatch()..start();
    final world = Game.replay(events);
    // ignore: avoid_print
    print('replayed ${events.length} events in ${w.elapsedMilliseconds} ms');
    expect(world.signal, 10000);
    expect(w.elapsedMilliseconds, lessThan(1500));
  });
}
