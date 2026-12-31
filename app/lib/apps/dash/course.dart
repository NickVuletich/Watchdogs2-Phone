import 'dart:math' as math;

import '../../core/services/routes.dart';

/// Where a run starts. The names are parts of the city.
class Course {
  const Course(this.id, this.name, this.lat, this.lon, this.about);
  final String id, name, about;
  final double lat, lon;
}

const courses = <Course>[
  Course('mission', 'Mission Grid', 37.7599, -122.4148, 'Long straight blocks. Good for a first run.'),
  Course('north', 'North Beach', 37.8003, -122.4090, 'Short blocks and a diagonal that saves time.'),
  Course('castro', 'Upper Castro', 37.7605, -122.4390, 'Bends. Look twice before you turn.'),
  Course('soma', 'South of Market', 37.7780, -122.4050, 'Wide streets with alleys between them.'),
  Course('haight', 'Haight and Panhandle', 37.7705, -122.4450, 'Two long lines with little ones across.'),
  Course('bernal', 'Bernal Hill', 37.7415, -122.4170, 'Streets that give up halfway. Turn round early.'),
];

/// What lies on the street.
enum Loot {
  /// Worth points.
  chip,

  /// Four seconds more.
  time,

  /// Static. Costs three seconds and the chain.
  bad,
}

typedef Pt = ({double x, double y});

class Drop {
  Drop(this.at, this.kind);
  final Pt at;
  final Loot kind;
  bool taken = false;
}

/// One street between two corners, in metres from the start.
class Lane {
  Lane(this.a, this.b, this.points, this.kind) {
    var d = 0.0;
    reach.add(0);
    for (var i = 1; i < points.length; i++) {
      d += _gap(points[i - 1], points[i]);
      reach.add(d);
    }
  }
  final int a, b, kind;
  final List<Pt> points;
  final reach = <double>[];
  double get length => reach.last;

  Pt at(double m) {
    var i = 1;
    while (i < points.length - 1 && reach[i] < m) {
      i++;
    }
    final len = reach[i] - reach[i - 1], t = len == 0 ? 0.0 : ((m - reach[i - 1]) / len).clamp(0.0, 1.0);
    final p = points[i - 1], q = points[i];
    return (x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t);
  }

  /// Direction at [m], in radians from north, clockwise.
  double heading(double m) {
    var i = 1;
    while (i < points.length - 1 && reach[i] < m) {
      i++;
    }
    return math.atan2(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y);
  }
}

double _gap(Pt a, Pt b) => math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

/// The smallest turn from [a] to [b], -pi to pi. Right is positive.
double turnFrom(double a, double b) {
  var d = (b - a) % (2 * math.pi);
  if (d > math.pi) d -= 2 * math.pi;
  return d;
}

/// The streets within reach of a start, flat and in metres.
class Town {
  Town(Streets s, Spot start, {double radius = 1500}) {
    final k = math.cos(start.lat * math.pi / 180) * 111320;
    Pt flat(Spot p) => (x: (p.lon - start.lon) * k, y: (p.lat - start.lat) * 110540);
    final ids = <String, int>{};
    int node(Pt p) => ids.putIfAbsent('${p.x.round()},${p.y.round()}', () {
      out.add([]);
      nodes.add(p);
      return nodes.length - 1;
    });
    for (final l in s.lines) {
      if (l.kind == 3) continue; // Nobody runs on a highway.
      final p = [for (final q in l.points) flat(q)];
      if (p.every((q) => q.x.abs() > radius || q.y.abs() > radius)) continue;
      final a = node(p.first), b = node(p.last);
      if (a == b) continue;
      final lane = Lane(a, b, p, l.kind);
      if (lane.length < 6) continue;
      out[a].add(lanes.length);
      out[b].add(lanes.length);
      lanes.add(lane);
    }
    // The nearest corner with a real choice of ways.
    var best = double.infinity;
    for (var i = 0; i < nodes.length; i++) {
      final d = _gap(nodes[i], (x: 0, y: 0));
      if (out[i].length < 3 || d >= best) continue;
      home = i;
      best = d;
    }
  }

  final nodes = <Pt>[];
  final out = <List<int>>[];
  final lanes = <Lane>[];
  int home = 0;
}

/// A run: the rules, without a clock or a screen of its own. [step] moves it.
class Run {
  Run(this.town, int seed) : _r = math.Random(seed) {
    lane = town.lanes[town.out[town.home].first];
    forward = lane.a == town.home;
    heading = way;
    _scatter();
  }

  final Town town;
  final math.Random _r;
  late Lane lane;

  /// Whether the runner goes from corner a to corner b.
  late bool forward;
  double along = 0;
  late double heading;
  final drops = <Drop>[];

  double left = 75, metres = 0, seconds = 0, speed = 24;
  int score = 0, chips = 0, chain = 0, bestChain = 0;
  double _sinceChip = 9;

  /// The wish for the next corner: -1 left, 1 right, 0 straight on.
  int wish = 0;
  double sprint = 1;
  bool sprinting = false;

  bool get over => left <= 0;
  double get _m => forward ? along : lane.length - along;
  Pt get at => lane.at(_m);

  /// Where the runner looks.
  double get way => lane.heading(_m) + (forward ? 0 : math.pi);

  /// How much a chip is worth now.
  int get factor => 1 + math.min(4, chain ~/ 6);

  /// Trails of chips lead away from the start and turn more often than not,
  /// so that running straight on leaves most of them behind.
  void _scatter() {
    final used = <int>{};
    void trail(int from, int count) {
      var at = from;
      double? dir;
      for (var i = 0; i < count; i++) {
        final ways = [
          for (final e in town.out[at])
            if (!used.contains(e)) e,
        ];
        if (ways.isEmpty) return;
        double turnOf(int e) {
          final l = town.lanes[e], h = l.a == at ? l.heading(0) : l.heading(l.length) + math.pi;
          return dir == null ? 0 : turnFrom(dir, h).abs();
        }

        ways.sort((a, b) => turnOf(a).compareTo(turnOf(b)));
        final e = ways[i == 0 || _r.nextInt(5) < 2 ? 0 : _r.nextInt(ways.length)], l = town.lanes[e];
        used.add(e);
        final back = l.a != at;
        for (var m = 14.0; m < l.length - 8; m += 13) {
          drops.add(Drop(l.at(back ? l.length - m : m), Loot.chip));
        }
        at = back ? l.a : l.b;
        dir = back ? l.heading(0) + math.pi : l.heading(l.length);
        if (i % 4 == 3) drops.add(Drop(town.nodes[at], Loot.time));
      }
    }

    for (final e in town.out[town.home]) {
      final l = town.lanes[e];
      trail(l.a == town.home ? l.a : l.b, 9);
    }
    final near = [
      for (var i = 0; i < town.nodes.length; i++)
        if (town.out[i].length >= 3 && _gap(town.nodes[i], town.nodes[town.home]) < 900) i,
    ]..shuffle(_r);
    for (final n in near.take(16)) {
      trail(n, 5);
    }
    // Static sits in the middle of streets that have something to fetch.
    for (final e in used.toList()..shuffle(_r)) {
      final l = town.lanes[e];
      if (l.length < 70 || l.a == town.home || l.b == town.home) continue;
      if (drops.where((d) => d.kind == Loot.bad).length >= used.length ~/ 6) break;
      drops.add(Drop(l.at(l.length / 2), Loot.bad));
    }
  }

  /// The ways out of the next corner, with how far each one turns.
  List<({int lane, double turn})> get exits {
    final node = forward ? lane.b : lane.a;
    final into = forward ? lane.heading(lane.length) : lane.heading(0) + math.pi;
    return [
      for (final e in town.out[node])
        if (town.lanes[e] != lane)
          (
            lane: e,
            turn: turnFrom(
              into,
              town.lanes[e].a == node
                  ? town.lanes[e].heading(0)
                  : town.lanes[e].heading(town.lanes[e].length) + math.pi,
            ),
          ),
    ]..sort((a, b) => a.turn.compareTo(b.turn));
  }

  /// The one the runner will take, or null at a dead end.
  ({int lane, double turn})? get choice {
    final all = exits;
    if (all.isEmpty) return null;
    if (wish == 0) return all.reduce((a, b) => a.turn.abs() <= b.turn.abs() ? a : b);
    final side = [
      for (final e in all)
        if (e.turn * wish > .35) e,
    ];
    if (side.isEmpty) return all.reduce((a, b) => a.turn.abs() <= b.turn.abs() ? a : b);
    // Of several on that side, the one closest to a right angle.
    return side.reduce(
      (a, b) => (a.turn.abs() - math.pi / 2).abs() <= (b.turn.abs() - math.pi / 2).abs() ? a : b,
    );
  }

  void turnBack() {
    along = lane.length - along;
    forward = !forward;
    wish = 0;
  }

  /// Moves on by [dt] seconds. Returns what was picked up.
  List<Loot> step(double dt) {
    if (over) return const [];
    seconds += dt;
    left = math.max(0, left - dt);
    _sinceChip += dt;
    if (_sinceChip > 3.2) chain = 0;
    final fast = sprinting && sprint > 0;
    sprint = (sprint + dt * (fast ? -.34 : .12)).clamp(0.0, 1.0);
    final goal = fast ? 38.0 : 24.0;
    speed += (goal - speed) * math.min(1, dt * 4);
    var go = speed * dt;
    metres += go;
    while (go > 0) {
      final rest = lane.length - along;
      if (go < rest) {
        along += go;
        break;
      }
      go -= rest;
      final next = choice, node = forward ? lane.b : lane.a;
      if (next == null) {
        turnBack();
        along = 0;
      } else {
        lane = town.lanes[next.lane];
        forward = lane.a == node;
        along = 0;
      }
      wish = 0;
    }
    heading += turnFrom(heading, way) * math.min(1, dt * 7);
    final here = at, got = <Loot>[];
    for (final d in drops) {
      if (d.taken || (d.at.x - here.x).abs() > 8 || (d.at.y - here.y).abs() > 8) continue;
      d.taken = true;
      got.add(d.kind);
      switch (d.kind) {
        case Loot.chip:
          chips++;
          chain++;
          bestChain = math.max(bestChain, chain);
          _sinceChip = 0;
          score += 10 * factor;
        case Loot.time:
          left += 4;
        case Loot.bad:
          left = math.max(0, left - 3);
          chain = 0;
      }
    }
    return got;
  }
}
