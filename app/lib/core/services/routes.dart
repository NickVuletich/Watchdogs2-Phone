import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'actions.dart';

typedef Spot = ({double lat, double lon});

/// A way along real streets.
class StreetRoute {
  StreetRoute(this.points) {
    var d = 0.0;
    _at.add(0);
    for (var i = 1; i < points.length; i++) {
      d += metresBetween(points[i - 1].lat, points[i - 1].lon, points[i].lat, points[i].lon);
      _at.add(d);
    }
  }
  final List<Spot> points;
  final _at = <double>[];

  double get metres => _at.last;

  /// The point [share] of the way along, 0 to 1.
  Spot along(double share) {
    if (points.length < 2) return points.first;
    final m = share.clamp(0.0, 1.0) * metres;
    var i = 1;
    while (i < points.length - 1 && _at[i] < m) {
      i++;
    }
    final len = _at[i] - _at[i - 1], t = len == 0 ? 0.0 : (m - _at[i - 1]) / len;
    final a = points[i - 1], b = points[i];
    return (lat: a.lat + (b.lat - a.lat) * t, lon: a.lon + (b.lon - a.lon) * t);
  }

  /// The stretch between two shares of the way.
  List<Spot> between(double a, double b) => [
    along(a),
    for (var i = 0; i < points.length; i++)
      if (_at[i] > a * metres && _at[i] < b * metres) points[i],
    along(b),
  ];

  /// The part still ahead.
  List<Spot> after(double share) {
    final m = share.clamp(0.0, 1.0) * metres;
    return [
      along(share),
      for (var i = 0; i < points.length; i++)
        if (_at[i] > m) points[i],
    ];
  }
}

/// The street graph made by tools/make_roads.py. Works without a connection.
/// It has no one-way rules, so it suits walking, and vehicles that do not exist.
class Streets {
  Streets(ByteData d) {
    assert(d.getUint32(0) == 0x52445331, 'not a street file');
    final nodes = d.getUint32(4, Endian.little), count = d.getUint32(8, Endian.little);
    var o = 12;
    double deg() {
      final v = d.getInt32(o, Endian.little) / 1e6;
      o += 4;
      return v;
    }

    for (var i = 0; i < nodes; i++) {
      final lon = deg();
      _nodes.add((lat: deg(), lon: lon));
      _out.add([]);
    }
    for (var i = 0; i < count; i++) {
      final a = d.getUint32(o, Endian.little), b = d.getUint32(o + 4, Endian.little);
      final kind = d.getUint8(o + 8), n = d.getUint8(o + 9);
      o += 10;
      final mid = <Spot>[];
      for (var k = 0; k < n; k++) {
        final lon = deg();
        mid.add((lat: deg(), lon: lon));
      }
      final pts = [_nodes[a], ...mid, _nodes[b]];
      var len = 0.0;
      for (var k = 1; k < pts.length; k++) {
        len += metresBetween(pts[k - 1].lat, pts[k - 1].lon, pts[k].lat, pts[k].lon);
      }
      final e = (a: a, b: b, kind: kind, mid: mid, len: len);
      lines.add((kind: kind, points: pts));
      _out[a].add(e);
      _out[b].add(e);
    }
  }

  final _nodes = <Spot>[];
  final _out = <List<({int a, int b, int kind, List<Spot> mid, double len})>>[];

  int get size => _nodes.length;

  /// Every street, for the plain map. Kind 0 is a path, 3 a highway.
  final lines = <({int kind, List<Spot> points})>[];

  int _nearest(Spot s) {
    var best = 0, d = double.infinity;
    final k = math.cos(s.lat * math.pi / 180);
    for (var i = 0; i < _nodes.length; i++) {
      final n = _nodes[i], x = (n.lon - s.lon) * k, y = n.lat - s.lat, q = x * x + y * y;
      if (q < d) {
        d = q;
        best = i;
      }
    }
    return best;
  }

  /// The corner closest to [s], or null when none is within [within] metres.
  Spot? cornerNear(Spot s, {double within = 200}) {
    final n = _nodes[_nearest(s)];
    return metresBetween(s.lat, s.lon, n.lat, n.lon) <= within ? n : null;
  }

  /// Shortest way, or null when either end is far from every known street.
  /// [drive] prefers bigger roads and avoids paths.
  StreetRoute? find(Spot from, Spot to, {bool drive = false}) {
    final s = _nearest(from), g = _nearest(to);
    double gap(Spot a, int n) => metresBetween(a.lat, a.lon, _nodes[n].lat, _nodes[n].lon);
    if (gap(from, s) > 900 || gap(to, g) > 900) return null;
    double cost(int kind, double len) =>
        !drive ? len * (kind == 3 ? 3 : 1) : len * const [6.0, 1.35, 1.0, .75][kind];
    final least = drive ? .75 : 1.0;
    final goal = _nodes[g];
    final best = <int, double>{s: 0};
    final via = <int, ({int a, int b, int kind, List<Spot> mid, double len})>{};
    final done = <int>{};
    final open = _Heap()..add(s, 0);
    while (open.isNotEmpty) {
      final at = open.pop();
      if (at == g) break;
      if (!done.add(at)) continue;
      for (final e in _out[at]) {
        final n = e.a == at ? e.b : e.a, c = best[at]! + cost(e.kind, e.len);
        if (c < (best[n] ?? double.infinity)) {
          best[n] = c;
          via[n] = e;
          open.add(n, c + least * metresBetween(_nodes[n].lat, _nodes[n].lon, goal.lat, goal.lon));
        }
      }
    }
    if (s != g && !via.containsKey(g)) return null;
    final back = <Spot>[to, _nodes[g]];
    for (var at = g; at != s;) {
      final e = via[at]!;
      final forward = e.b == at;
      back.addAll(forward ? e.mid.reversed : e.mid);
      at = forward ? e.a : e.b;
      back.add(_nodes[at]);
    }
    return StreetRoute([from, ...back.reversed]);
  }
}

/// A small binary heap.
class _Heap {
  final _n = <int>[];
  final _c = <double>[];
  bool get isNotEmpty => _n.isNotEmpty;

  void add(int n, double c) {
    _n.add(n);
    _c.add(c);
    var i = _n.length - 1;
    while (i > 0 && _c[i] < _c[(i - 1) >> 1]) {
      _swap(i, (i - 1) >> 1);
      i = (i - 1) >> 1;
    }
  }

  int pop() {
    final top = _n.first;
    _swap(0, _n.length - 1);
    _n.removeLast();
    _c.removeLast();
    for (var i = 0; ;) {
      var m = i;
      for (final k in [2 * i + 1, 2 * i + 2]) {
        if (k < _n.length && _c[k] < _c[m]) m = k;
      }
      if (m == i) return top;
      _swap(i, m);
      i = m;
    }
  }

  void _swap(int a, int b) {
    final n = _n[a], c = _c[a];
    _n[a] = _n[b];
    _c[a] = _c[b];
    _n[b] = n;
    _c[b] = c;
  }
}

final streetsProvider = FutureProvider<Streets?>((_) async {
  try {
    return Streets(await rootBundle.load('assets/map/roads.bin'));
  } on Object {
    return null; // Routes become straight lines.
  }
});

/// Remembers routes, since the same one is drawn on several screens.
final routeProvider = Provider.family<StreetRoute?, ({Spot from, Spot to, bool drive})>((ref, q) {
  final streets = ref.watch(streetsProvider);
  if (streets.isLoading) return null;
  return streets.value?.find(q.from, q.to, drive: q.drive) ?? StreetRoute([q.from, q.to]);
});
