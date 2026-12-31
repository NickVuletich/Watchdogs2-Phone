import 'dart:math' as math;

import '../../core/content/dailies.dart';
import '../../core/model/events.dart';
import '../../core/model/world.dart';

/// One list of the week. Everyone on it but the player is made up.
enum Board {
  duels('Duels won', 'rivals'),
  run('Street Run', 'dash'),
  hunt('Phantoms', 'ghosts');

  const Board(this.label, this.app);
  final String label, app;

  /// The most that anyone of the crew reaches by Sunday night.
  int get top => switch (this) {
    Board.duels => 14,
    Board.run => 3400,
    Board.hunt => 5200,
  };
}

class Standing {
  const Standing(this.id, this.name, this.score, {this.me = false});
  final String id, name;
  final int score;
  final bool me;
}

const _others = {
  'kern': 'Kern',
  'moth': 'Moth',
  'gutter': 'Gutter',
  'pica': 'Pica',
  'x1': 'Halfstep',
  'x2': 'Juno Wells',
  'x3': 'Ferry Late',
  'x4': 'Nine Volt',
  'x5': 'Old Tomas',
};

/// How far the week of [now] is, 0 to 1.
double weekDone(DateTime now) => (now.difference(weekOf(now)).inMinutes / (7 * 24 * 60)).clamp(0.0, 1.0);

/// What the player reached in the week of [now].
int mine(World w, Board b, DateTime now) {
  final from = weekOf(now);
  Iterable<GameEvent> week(List<GameEvent> of) => of.where((e) => !e.at.isBefore(from));
  int most(Iterable<GameEvent> of) => of.fold(0, (n, e) => math.max(n, e.integer('score')));
  return switch (b) {
    Board.duels => week(w.duels).where((e) => e.flag('won')).length,
    Board.run => most(week(w.runs)),
    Board.hunt => most(week(w.hunts)),
  };
}

/// The list as it stands. The crew plays on through the week, and every week
/// goes differently, but the same moment always gives the same list.
List<Standing> standing(World w, Board b, DateTime now, String name) {
  final week = weekKey(now), done = weekDone(now);
  final rows = [
    for (final e in _others.entries)
      () {
        // No String.hashCode here: it may differ from one start to the next.
        final seed = '$week${b.name}${e.key}'.codeUnits.fold(7, (n, c) => (n * 31 + c) & 0x3fffffff);
        final r = math.Random(seed);
        final end = b.top * (.12 + .88 * r.nextDouble() * r.nextDouble());
        // Everybody has days off: the way there goes in steps.
        final steps = 3 + r.nextInt(5), at = ((done * steps).floor() + 1) / (steps + 1);
        return Standing(e.key, e.value, (end * at).round());
      }(),
    Standing('me', name, mine(w, b, now), me: true),
  ]..sort((a, b) => b.score != a.score ? b.score.compareTo(a.score) : (a.me ? -1 : a.name.compareTo(b.name)));
  return rows;
}
