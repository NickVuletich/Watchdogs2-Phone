import 'dart:math';

/// Sides of a tile as bits: up, right, down, left.
const up = 1, right = 2, down = 4, left = 8;

const _step = {up: (0, -1), right: (1, 0), down: (0, 1), left: (-1, 0)};

int opposite(int side) => ((side << 2) | (side >> 2)) & 15;
int turned(int tile) => ((tile << 1) | (tile >> 3)) & 15;

/// A circuit made from a random tree, then scrambled. It can always be solved.
class Puzzle {
  Puzzle(int level) : this.seeded(level, (4 + (level - 1) ~/ 3).clamp(4, 8), level * 7919);

  /// The same [seed] gives the same board on every phone.
  Puzzle.seeded(this.level, this.size, int seed) {
    final r = Random(seed);
    final cells = size * size;
    source = (size ~/ 2) * size + size ~/ 2;
    solution = List.filled(cells, 0);
    final seen = {source}, open = [source];
    while (open.isNotEmpty) {
      // Mostly depth first, which gives long winding paths.
      final at = r.nextInt(4) == 0 ? open[r.nextInt(open.length)] : open.last;
      final ways = [
        for (final s in _step.keys)
          if (next(at, s) case final n? when !seen.contains(n)) (s, n),
      ];
      if (ways.isEmpty) {
        open.remove(at);
        continue;
      }
      final (s, n) = ways[r.nextInt(ways.length)];
      solution[at] |= s;
      solution[n] |= opposite(s);
      seen.add(n);
      open.add(n);
    }
    tiles = [...solution];
    do {
      for (var i = 0; i < cells; i++) {
        for (var k = r.nextInt(4); k > 0; k--) {
          tiles[i] = turned(tiles[i]);
        }
      }
    } while (solved);
  }

  final int level, size;
  late final int source;
  late final List<int> solution;
  late List<int> tiles;

  int? next(int at, int side) {
    final (dx, dy) = _step[side]!;
    final x = at % size + dx, y = at ~/ size + dy;
    return x < 0 || y < 0 || x >= size || y >= size ? null : y * size + x;
  }

  /// Tiles that carry current now.
  Set<int> get powered {
    final on = {source}, todo = [source];
    while (todo.isNotEmpty) {
      final at = todo.removeLast();
      for (final s in _step.keys) {
        if (tiles[at] & s == 0) continue;
        final n = next(at, s);
        if (n != null && tiles[n] & opposite(s) != 0 && on.add(n)) todo.add(n);
      }
    }
    return on;
  }

  /// Every tile has current. The lamps are the ends.
  bool get solved => powered.length == size * size;

  bool isLamp(int i) => i != source && const {up, right, down, left}.contains(tiles[i]);

  void turn(int i) => tiles[i] = turned(tiles[i]);

  /// Turns one wrong tile the right way. Returns it, or null if all are right.
  int? hint() {
    for (var i = 0; i < tiles.length; i++) {
      final at = (i + source) % tiles.length;
      if (tiles[at] != solution[at]) {
        tiles[at] = solution[at];
        return at;
      }
    }
    return null;
  }

  /// Seconds before bonuses.
  int get seconds => 25 + size * size * 2;
}

/// Three stars need more than half the time left and no hints.
int starsFor(double left, int hints) => hints == 0 && left > .5
    ? 3
    : left > .2 && hints <= 1
    ? 2
    : 1;
