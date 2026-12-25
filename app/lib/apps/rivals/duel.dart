import 'dart:math' as math;

import '../../core/model/puzzle.dart';

/// One player's side: the same circuit as the other, and the surges earned.
class Side {
  Side(int seed, int size) : p = Puzzle.seeded(1, size, seed), _r = math.Random(seed ^ 0x5bd1);
  final Puzzle p;
  final math.Random _r;

  /// Quarter turns drawn so far, by tile.
  final turns = <int, int>{};

  /// Seconds since a surge hit it.
  double shock = 9;
  int surges = 0, _best = 0;
  late Set<int> live = p.powered;

  double get share => live.length / p.tiles.length;
  bool get closed => live.length == p.tiles.length;

  void tap(int i) {
    p.turn(i);
    turns[i] = (turns[i] ?? 0) + 1;
    _look();
  }

  void _look() {
    live = p.powered;
    // A surge for every quarter of the board, the first time it lights up.
    final quarter = math.min(3, live.length * 4 ~/ p.tiles.length);
    if (quarter > _best) {
      surges += quarter - _best;
      _best = quarter;
    }
  }

  /// Turns two tiles that already carried current.
  void struck() {
    shock = 0;
    final on = [
      for (final i in live)
        if (i != p.source) i,
    ]..shuffle(_r);
    for (final i in on.take(2)) {
      for (var k = 1 + _r.nextInt(3); k > 0; k--) {
        p.turn(i);
        turns[i] = (turns[i] ?? 0) + 1;
      }
    }
    _look();
  }

  /// What a player of the crew does: one wrong tile next to the current is
  /// put right. False when nothing is left to do.
  bool mend() {
    final seen = {p.source}, todo = [p.source];
    while (todo.isNotEmpty) {
      final at = todo.removeAt(0);
      if (p.tiles[at] != p.solution[at]) {
        while (p.tiles[at] != p.solution[at]) {
          tap(at);
        }
        return true;
      }
      for (final s in const [up, right, down, left]) {
        if (p.solution[at] & s == 0) continue;
        final n = p.next(at, s);
        if (n != null && seen.add(n)) todo.add(n);
      }
    }
    return false;
  }

  /// The tile as it was dealt. The turns are animated on top.
  int dealt(int i) {
    var t = p.tiles[i];
    for (var k = 0; k < (4 - (turns[i] ?? 0) % 4) % 4; k++) {
      t = turned(t);
    }
    return t;
  }
}

/// Best of three.
class Duel {
  Duel(this.seed) {
    deal();
  }
  final int seed;
  int round = 0;
  final wins = [0, 0];
  late Side blue, red;

  /// 0 blue, 1 red, null while the round is open.
  int? winner;

  static const sizes = [4, 5, 5, 6, 6];

  void deal() {
    final s = seed + round * 7919, size = sizes[math.min(round, sizes.length - 1)];
    blue = Side(s, size);
    red = Side(s, size);
    winner = null;
  }

  bool get over => wins.contains(2);

  void step(double dt) {
    blue.shock += dt;
    red.shock += dt;
  }

  /// Call after every move. True when it decided the round.
  bool check() {
    if (winner != null) return false;
    if (blue.closed) return win(0);
    if (red.closed) return win(1);
    return false;
  }

  bool win(int side) {
    if (winner != null) return false;
    winner = side;
    wins[side]++;
    return true;
  }

  void next() {
    round++;
    deal();
  }

  void surge({required bool fromBlue}) {
    final a = fromBlue ? blue : red, b = fromBlue ? red : blue;
    if (a.surges <= 0 || winner != null) return;
    a.surges--;
    b.struck();
  }
}

/// Someone of the crew at the table, and seconds for each tile.
class Bot {
  const Bot(this.id, this.pace, this.nerve, this.pay, this.word);
  final String id, word;
  final double pace;

  /// How soon a surge is used, 0 to 1.
  final double nerve;
  final int pay;
}

const bots = <Bot>[
  Bot('kern', 2.7, .2, 20, 'In no hurry. Drops a screw now and then.'),
  Bot('moth', 1.9, .5, 30, 'Quick eyes, shaky hands.'),
  Bot('gutter', 1.35, .5, 45, 'Has read the rules twice.'),
  Bot('pica', .95, .8, 70, 'Drew the board.'),
];
