import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'course.dart';

const roadYellow = Color(0xFFFFCB1F), roadRed = Color(0xFFF2473B), roadTeal = Color(0xFF35E0CF);

/// The street from just behind the runner.
class StreetPainter extends CustomPainter {
  StreetPainter(this.run, this.t, {this.calm = false});
  final Run run;

  /// Seconds, for everything that moves by itself.
  final double t;
  final bool calm;

  static const _back = 15.0, _high = 9.0, _far = 420.0;

  @override
  bool shouldRepaint(StreetPainter o) => true;

  late double _sin, _cos, _cx, _horizon, _focal;
  late Pt _eye;

  /// To the right and ahead of the camera, in metres.
  Offset _turned(Pt p) {
    final x = p.x - _eye.x, y = p.y - _eye.y;
    return Offset(x * _cos - y * _sin, x * _sin + y * _cos);
  }

  Offset _screen(Offset v, [double up = 0]) =>
      Offset(_cx + v.dx * _focal / v.dy, _horizon + (_high - up) * _focal / v.dy);

  @override
  void paint(Canvas c, Size s) {
    final h = run.heading;
    _sin = math.sin(h);
    _cos = math.cos(h);
    _cx = s.width / 2;
    _horizon = s.height * .34;
    _focal = s.height * .62;
    final me = run.at;
    _eye = (x: me.x - _sin * _back, y: me.y - _cos * _back);
    _sky(c, s, h);
    c
      ..save()
      ..clipRect(Rect.fromLTRB(0, _horizon, s.width, s.height))
      ..drawRect(
        Rect.fromLTRB(0, _horizon, s.width, s.height),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF59425F), Color(0xFF2B2F45), Color(0xFF20242F)],
            stops: [0, .22, 1],
          ).createShader(Rect.fromLTRB(0, _horizon, s.width, s.height)),
      );
    final near = [
      for (final l in run.town.lanes)
        if (l.points.any(_ahead)) l,
    ];
    final edge = Paint()..color = const Color(0xFF8D93A3), road = Paint()..color = const Color(0xFF4B505D);
    for (final l in near) {
      _strip(c, l.points, _half(l) + .7, edge);
    }
    for (final l in near) {
      _strip(c, l.points, _half(l), road);
    }
    for (final l in near) {
      if (l.kind > 0) _dashes(c, l);
    }
    _guide(c);
    c.restore();

    // Everything that stands, from far to near.
    final up = <(double, void Function())>[];
    for (final l in near) {
      final h2 = _half(l) + 1.6;
      for (var m = 18.0, side = 1; m < l.length - 8; m += 34, side = -side) {
        final p = l.at(m), a = l.heading(m);
        final v = _turned((x: p.x + math.cos(a) * h2 * side, y: p.y - math.sin(a) * h2 * side));
        if (v.dy > 5 && v.dy < 260 && _inside(v, s)) up.add((v.dy, () => _lamp(c, v)));
      }
    }
    for (final d in run.drops) {
      if (d.taken) continue;
      final v = _turned(d.at);
      if (v.dy > 4 && v.dy < _far && _inside(v, s)) up.add((v.dy, () => _drop(c, v, d)));
    }
    up
      ..add((_back, () => _runner(c)))
      ..sort((a, b) => b.$1.compareTo(a.$1));
    for (final u in up) {
      u.$2();
    }
  }

  bool _inside(Offset v, Size s) => (v.dx * _focal / v.dy).abs() < s.width * .7;
  bool _ahead(Pt p) {
    final v = _turned(p);
    return v.dy > -120 && v.dy < _far && v.dx.abs() < 60 + v.dy.abs();
  }

  double _half(Lane l) => const [2.2, 4.4, 6.4, 7.0][l.kind];

  void _sky(Canvas c, Size s, double h) {
    final box = Rect.fromLTRB(0, 0, s.width, _horizon + 2);
    c.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF141B3C), Color(0xFF4B3568), Color(0xFFC95D6B), Color(0xFFFFAF5E)],
          stops: [0, .5, .85, 1],
        ).createShader(box),
    );
    // A skyline all the way round, that turns with the runner.
    final wide = s.width * 1.1, turn = h % (2 * math.pi) / (math.pi / 2) * wide;
    for (final (depth, color, seed, tall) in const [
      (.9, Color(0xFF7A4A72), 7, .20),
      (1.0, Color(0xFF3D3155), 3, .27),
    ]) {
      final r = math.Random(seed), p = Path()..moveTo(0, _horizon);
      final windows = <Rect>[];
      for (var x = 0.0; x < wide * 4;) {
        final w = 14 + r.nextInt(30).toDouble(), high = s.height * tall * math.pow(r.nextDouble(), 2.2) + 8;
        for (final shift in [-wide * 4, 0.0]) {
          final at = x - turn * depth + shift + s.width / 2;
          if (at < -50 || at > s.width + 10) continue;
          p.addRect(Rect.fromLTRB(at, _horizon - high, at + w, _horizon));
          if (depth == 1.0 && high > 30) {
            for (var y = _horizon - high + 6; y < _horizon - 6; y += 8) {
              for (var k = at + 4; k < at + w - 5; k += 7) {
                if ((k.round() - at.round() + y.round() * 3 + seed) % 5 == 0) {
                  windows.add(Rect.fromLTWH(k, y, 2.4, 3.2));
                }
              }
            }
          }
        }
        x += w;
      }
      c.drawPath(p, Paint()..color = color);
      final lit = Paint()..color = const Color(0xCCFFD98A);
      for (final w in windows) {
        c.drawRect(w, lit);
      }
    }
  }

  /// A band on the ground along [ps], [half] metres to either side.
  void _strip(Canvas c, List<Pt> ps, double half, Paint paint) {
    for (var i = 1; i < ps.length; i++) {
      var a = _turned(ps[i - 1]), b = _turned(ps[i]);
      if (a.dy < 2 && b.dy < 2) continue;
      if (a.dy < 2) a = Offset.lerp(a, b, (2 - a.dy) / (b.dy - a.dy))!;
      if (b.dy < 2) b = Offset.lerp(b, a, (2 - b.dy) / (a.dy - b.dy))!;
      final d = b - a, len = d.distance;
      if (len < .01) continue;
      // A little longer at both ends, so that corners close.
      final f = d / len * half * .55, n = Offset(-d.dy, d.dx) / len * half;
      final q = [a - f + n, b + f + n, b + f - n, a - f - n];
      if (q.any((v) => v.dy < .8)) {
        c.drawPath(
          Path()..addPolygon([
            for (final v in [a + n, b + n, b - n, a - n]) _screen(v.dy < .8 ? Offset(v.dx, .8) : v),
          ], true),
          paint,
        );
        continue;
      }
      c.drawPath(Path()..addPolygon([for (final v in q) _screen(v)], true), paint);
    }
  }

  void _dashes(Canvas c, Lane l) {
    final paint = Paint()..color = const Color(0x99FFFFFF);
    for (var m = 9.0; m < l.length - 9; m += 9) {
      final p = l.at(m), v = _turned(p);
      if (v.dy < 3 || v.dy > 150) continue;
      _strip(c, [p, l.at(math.min(l.length, m + 3.6))], .16, paint);
    }
  }

  /// Chevrons on the road, round the next corner.
  void _guide(Canvas c) {
    final paint = Paint()..color = roadYellow.withValues(alpha: .9);
    final next = run.choice, rest = run.lane.length - run.along;
    void mark(Lane l, bool forward, double from, double to) {
      for (var m = from; m < to; m += 7) {
        final w = forward ? m : l.length - m, p = l.at(w), a = l.heading(w) + (forward ? 0 : math.pi);
        Pt off(double f, double r) =>
            (x: p.x + math.sin(a) * f + math.cos(a) * r, y: p.y + math.cos(a) * f - math.sin(a) * r);
        final q = [off(1.4, 0), off(-.6, 1.5), off(-1.6, 1.5), off(.4, 0), off(-1.6, -1.5), off(-.6, -1.5)];
        final v = [for (final x in q) _turned(x)];
        if (v.any((x) => x.dy < 2.5) || v.first.dy > 170) continue;
        c.drawPath(Path()..addPolygon([for (final x in v) _screen(x)], true), paint);
      }
    }

    if (next == null) return;
    final l = run.town.lanes[next.lane], node = run.forward ? run.lane.b : run.lane.a;
    if (rest < 90) {
      mark(run.lane, run.forward, math.max(run.along + 6, run.lane.length - 24), run.lane.length - 2);
      mark(l, l.a == node, 6, math.min(l.length, 34));
    }
  }

  void _lamp(Canvas c, Offset v) {
    final foot = _screen(v), head = _screen(v, 6.4), w = _focal / v.dy;
    c
      ..drawLine(
        foot,
        head,
        Paint()
          ..color = const Color(0xFF171A24)
          ..strokeWidth = math.max(1, w * .22),
      )
      ..drawCircle(head, math.max(1.2, w * .5), Paint()..color = const Color(0xFFFFE2A0));
    if (v.dy < 90) {
      c.drawCircle(head, w * 1.7, Paint()..color = const Color(0x2EFFD680));
    }
  }

  void _drop(Canvas c, Offset v, Drop d) {
    final k = _focal / v.dy, m = _screen(v, d.kind == Loot.chip ? 1.9 : 2.6);
    final spin = calm ? 1.0 : math.cos(t * 3.2 + d.at.x + d.at.y).abs().clamp(.18, 1.0);
    c.drawOval(
      Rect.fromCenter(center: _screen(v), width: k * 2.2, height: k * .5),
      Paint()..color = const Color(0x55000000),
    );
    switch (d.kind) {
      case Loot.chip:
        final r = k * 1.05;
        c
          ..drawOval(
            Rect.fromCenter(center: m + Offset(k * .12, 0), width: r * 2 * spin, height: r * 2),
            Paint()..color = const Color(0xFFB9780A),
          )
          ..drawOval(
            Rect.fromCenter(center: m, width: r * 2 * spin, height: r * 2),
            Paint()..color = roadYellow,
          )
          ..drawOval(
            Rect.fromCenter(center: m, width: r * 1.2 * spin, height: r * 1.2),
            Paint()..color = const Color(0xFFFFE994),
          );
      case Loot.time:
        final r = k * 1.7;
        c
          ..drawCircle(m, r * 1.35, Paint()..color = roadTeal.withValues(alpha: .25))
          ..drawCircle(m, r, Paint()..color = roadTeal)
          ..drawCircle(m, r * .78, Paint()..color = const Color(0xFFFFFFFF));
        final hand = Paint()
          ..color = const Color(0xFF14313A)
          ..strokeWidth = r * .16
          ..strokeCap = StrokeCap.round;
        c
          ..drawLine(m, m - Offset(0, r * .5), hand)
          ..drawLine(m, m + Offset(r * .34, 0), hand);
      case Loot.bad:
        final r = math.Random(calm ? 4 : (t * 11).floor() + d.at.x.round());
        final p = Paint();
        for (var i = 0; i < 13; i++) {
          final w = k * (.5 + r.nextDouble() * 3), y = k * (r.nextDouble() * 5 - 2.2);
          p.color = i % 4 == 0 ? const Color(0xFFFFFFFF) : (i.isEven ? roadRed : const Color(0xFF8E1230));
          c.drawRect(
            Rect.fromCenter(center: m + Offset(k * (r.nextDouble() * 2 - 1), y), width: w, height: k * .36),
            p,
          );
        }
    }
  }

  /// Seen from behind, with arms and legs that follow the distance run.
  void _runner(Canvas c) {
    final k = _focal / _back, foot = _screen(const Offset(0, _back));
    final beat = run.metres * .62, a = math.sin(beat), b = math.sin(beat + math.pi);
    final hop = math.cos(beat * 2).abs() * .16, lean = turnFrom(run.heading, run.way).clamp(-1.0, 1.0) * .5;
    Offset at(double x, double y) => foot + Offset((x + lean * y * .35) * k, -(y + hop) * k);
    c.drawOval(
      Rect.fromCenter(center: foot, width: k * 1.9, height: k * .5),
      Paint()..color = const Color(0x66000000),
    );
    Paint pen(double w, Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * k;
    void limb(List<Offset> p, double w, Color color) => c.drawPath(
      Path()
        ..moveTo(p[0].dx, p[0].dy)
        ..lineTo(p[1].dx, p[1].dy)
        ..lineTo(p[2].dx, p[2].dy),
      pen(w, color),
    );
    const trousers = Color(0xFF151B2B), jacket = Color(0xFFFFC21A), dark = Color(0xFFD8940C);
    for (final (side, v) in [(-1.0, a), (1.0, b)]) {
      final lift = math.max(0.0, v) * .85;
      limb([at(side * .24, 1.55), at(side * .3, .85 + lift * .3), at(side * .27, .1 + lift)], .36, trousers);
      c.drawLine(
        at(side * .2, .1 + lift),
        at(side * .36, .1 + lift),
        pen(.3, lift > .25 ? const Color(0xFFFFFFFF) : roadRed),
      );
    }
    for (final (side, v) in [(-1.0, b), (1.0, a)]) {
      limb([at(side * .48, 2.6), at(side * .82, 2.05 + v * .2), at(side * .6, 1.75 + v * .5)], .25, dark);
    }
    c
      ..drawPath(
        Path()..addPolygon([at(-.52, 2.72), at(.52, 2.72), at(.38, 1.5), at(-.38, 1.5)], true),
        pen(.22, jacket),
      )
      ..drawPath(
        Path()..addPolygon([at(-.55, 2.75), at(.55, 2.75), at(.4, 1.48), at(-.4, 1.48)], true),
        Paint()..color = jacket,
      )
      // Two stripes that throw the light back.
      ..drawLine(at(-.42, 1.95), at(.42, 1.95), pen(.12, const Color(0xFFFFFFFF)))
      ..drawCircle(at(0, 3.22), k * .37, Paint()..color = const Color(0xFF7A4B34))
      ..drawArc(
        Rect.fromCircle(center: at(0, 3.27), radius: k * .39),
        math.pi * .94,
        math.pi * 1.12,
        true,
        Paint()..color = roadRed,
      );
  }
}

/// The streets from above, north or [turn] up.
class PlanPainter extends CustomPainter {
  PlanPainter(
    this.town, {
    this.run,
    this.reach = 420,
    this.road = const Color(0xFFFFFFFF),
    this.width = 1.6,
    this.tick = 0,
  });
  final Town town;
  final Run? run;
  final double reach, width, tick;
  final Color road;

  @override
  void paint(Canvas c, Size s) {
    final r = run, k = s.shortestSide / 2 / reach, home = town.nodes[town.home];
    final eye = r?.at ?? home, h = r?.heading ?? 0, sin = math.sin(h), cos = math.cos(h);
    final m = s.center(Offset.zero);
    Offset at(Pt p) {
      final x = p.x - eye.x, y = p.y - eye.y;
      return m + Offset(x * cos - y * sin, -(x * sin + y * cos)) * k;
    }

    final far = reach * 1.6;
    c
      ..save()
      ..clipRect(Offset.zero & s);
    for (final l in town.lanes) {
      if (l.points.every((p) => (p.x - eye.x).abs() > far || (p.y - eye.y).abs() > far)) continue;
      c.drawPath(
        Path()..addPolygon([for (final p in l.points) at(p)], false),
        Paint()
          ..color = l.kind == 0 ? road.withValues(alpha: .45) : road
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width * const [.6, 1, 1.7, 2][l.kind],
      );
    }
    if (r != null) {
      for (final d in r.drops) {
        if (d.taken) continue;
        c.drawCircle(
          at(d.at),
          d.kind == Loot.chip ? 1.6 : 3.4,
          Paint()
            ..color = switch (d.kind) {
              Loot.chip => roadYellow,
              Loot.time => roadTeal,
              Loot.bad => roadRed,
            },
        );
      }
    }
    c
      ..drawPath(
        Path()..addPolygon([
          m + const Offset(0, -8),
          m + const Offset(6, 6),
          m + const Offset(0, 3),
          m + const Offset(-6, 6),
        ], true),
        Paint()..color = r == null ? roadRed : const Color(0xFFFFFFFF),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PlanPainter o) => run != null || o.town != town;
}
