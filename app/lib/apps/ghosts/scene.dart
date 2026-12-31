import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'hunt.dart';

const teal = Color(0xFF1FE0CB),
    pink = Color(0xFFFF3D7F),
    violet = Color(0xFF9B7BFF),
    amber = Color(0xFFFFB02E);
const _dark = Color(0xFF0B2A33), _white = Color(0xFFFFFFFF);

Color colorOf(Kind k) => switch (k) {
  Kind.drifter => teal,
  Kind.darter => pink,
  Kind.shell => violet,
  Kind.howler => amber,
};

/// Turns directions into places on the screen, like a lens.
class Gaze {
  Gaze(this.size, this.yaw, this.pitch, this.roll) : focal = size.height / 2 / math.tan(.62);
  final Size size;
  final double yaw, pitch, roll, focal;

  /// Null behind the player.
  Offset? place(double y, double p) {
    final a = turnBetween(yaw, y);
    final x = math.cos(p) * math.sin(a), up = math.sin(p), z = math.cos(p) * math.cos(a);
    final depth = z * math.cos(pitch) + up * math.sin(pitch),
        high = up * math.cos(pitch) - z * math.sin(pitch);
    if (depth < .12) return null;
    final v = Offset(x / depth * focal, -high / depth * focal);
    final c = math.cos(roll), s = math.sin(roll);
    return size.center(Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c));
  }

  /// The direction behind a point on the screen.
  (double, double) aim(Offset at) {
    final d = at - size.center(Offset.zero), c = math.cos(-roll), s = math.sin(-roll);
    final x = (d.dx * c - d.dy * s) / focal, y = -(d.dx * s + d.dy * c) / focal;
    final up = y * math.cos(pitch) + math.sin(pitch), z = math.cos(pitch) - y * math.sin(pitch);
    return (yaw + math.atan2(x, z), math.atan2(up, math.sqrt(x * x + z * z)));
  }
}

/// A room of light for phones without a camera.
class RoomPainter extends CustomPainter {
  RoomPainter(this.v, this.t);
  final Gaze v;
  final double t;

  @override
  void paint(Canvas c, Size s) {
    final far = v.place(v.yaw, 0) ?? s.center(Offset.zero);
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0xFF051B26),
            Color(0xFF0B4250),
            Color(0xFF1A6A70),
            Color(0xFF07242B),
            Color(0xFF04161A),
          ],
          stops: [
            0,
            (far.dy / s.height - .14).clamp(.01, .9),
            (far.dy / s.height).clamp(.02, .95),
            (far.dy / s.height + .06).clamp(.03, .98),
            1,
          ],
        ).createShader(Offset.zero & s),
    );
    // Houses all the way round.
    final r = math.Random(5), wall = Paint(), lit = Paint();
    for (var a = 0.0; a < 2 * math.pi;) {
      final w = .05 + r.nextDouble() * .1, h = .05 + math.pow(r.nextDouble(), 2) * .42, tone = r.nextInt(3);
      final p = [v.place(a, 0), v.place(a, h), v.place(a + w, h), v.place(a + w, 0)];
      final rows = (h / .045).floor(), pick = r.nextInt(1000);
      if (p.every((q) => q != null)) {
        final box = [for (final q in p) q!];
        if (box.any((q) => q.dx > -40 && q.dx < s.width + 40)) {
          c.drawPath(
            Path()..addPolygon(box, true),
            wall..color = const [Color(0xFF0A3440), Color(0xFF0D3C49), Color(0xFF082B36)][tone],
          );
          for (var y = 0; y < rows; y++) {
            for (var x = 0; x < 3; x++) {
              if ((pick + y * 7 + x * 13) % 4 != 0) continue;
              final q = v.place(a + w * (.22 + x * .28), .02 + y * .045);
              if (q == null) continue;
              c.drawRect(
                Rect.fromCenter(center: q, width: w * v.focal * .13, height: v.focal * .017),
                lit..color = (pick + x) % 5 == 0 ? const Color(0xB3FF6C9C) : const Color(0x99FFE3A1),
              );
            }
          }
        }
      }
      a += w + (r.nextInt(4) == 0 ? .04 : 0);
    }
    // The floor, one and a half metres down.
    final line = Paint()
      ..color = const Color(0x552CC9BC)
      ..strokeWidth = 1.2;
    void floor(double x1, double z1, double x2, double z2) {
      const n = 16;
      Offset? last;
      for (var i = 0; i <= n; i++) {
        final x = x1 + (x2 - x1) * i / n, z = z1 + (z2 - z1) * i / n, d = math.sqrt(x * x + z * z);
        final q = v.place(math.atan2(x, z), -math.atan2(1.5, d));
        if (q != null && last != null && (q - last).distance < 900) c.drawLine(last, q, line);
        last = q;
      }
    }

    for (var i = -8; i <= 8; i++) {
      floor(i * 2.0, -16, i * 2.0, 16);
      floor(-16, i * 2.0, 16, i * 2.0);
    }
  }

  @override
  bool shouldRepaint(RoomPainter o) => true;
}

/// The phantoms, the net and the damage.
class HuntPainter extends CustomPainter {
  HuntPainter(this.h, this.v, {required this.throws, this.calm = false});
  final Hunt h;
  final Gaze v;
  final bool calm;

  /// Nets on their way: where on the screen, and since when.
  final List<({Offset at, double since, bool hit})> throws;

  @override
  void paint(Canvas c, Size s) {
    final all = [...h.phantoms]..sort((a, b) => b.far.compareTo(a.far));
    for (final p in all) {
      if (p.gone > 1) continue;
      final at = v.place(p.yaw, p.pitch);
      if (at == null) continue;
      final size = p.kind.size / math.max(1.2, p.far) * v.focal;
      if (at.dx < -size || at.dx > s.width + size) continue;
      // It fades in from the far end.
      final show = (p.age * 1.6).clamp(0.0, 1.0);
      c
        ..save()
        ..translate(at.dx, at.dy);
      if (p.caught) {
        _burst(c, size, p);
      } else {
        paintPhantom(
          c,
          size,
          p.kind,
          t: calm ? 0 : p.age,
          life: p.life,
          flash: p.hit < .14,
          look: Offset(-(at.dx - s.width / 2) / s.width, -(at.dy - s.height / 2) / s.height),
          alpha: show,
          seed: p.seed,
        );
      }
      c.restore();
    }
    for (final n in throws) {
      final k = (h.time - n.since) / .24;
      if (k > 1 || k < 0) continue;
      final from = Offset(s.width / 2, s.height + 30),
          at = Offset.lerp(from, n.at, Curves.easeOut.transform(k))!;
      final r = 70 * (1 - k) + 20,
          p = Paint()
            ..color = (n.hit ? teal : _white).withValues(alpha: 1 - k * .6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6;
      c.drawCircle(at, r, p);
      for (var i = 0; i < 3; i++) {
        final a = i * math.pi / 3 + k * 3, d = Offset(math.cos(a), math.sin(a)) * r;
        c.drawLine(at - d, at + d, p);
      }
    }
    if (h.hurt < .5) {
      final a = 1 - h.hurt / .5;
      c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(
            radius: 1,
            colors: [
              pink.withValues(alpha: 0),
              pink.withValues(alpha: .8 * a),
            ],
            stops: const [.35, 1],
          ).createShader(Offset.zero & s),
      );
    }
  }

  void _burst(Canvas c, double size, Phantom p) {
    final k = p.gone / .7, r = math.Random(p.seed), color = colorOf(p.kind);
    final paint = Paint()..color = color.withValues(alpha: 1 - k);
    for (var i = 0; i < 26; i++) {
      final a = r.nextDouble() * 2 * math.pi, d = size * (.15 + r.nextDouble() * .7) * (.4 + k);
      final w = size * (.04 + r.nextDouble() * .1) * (1 - k * .7);
      c.drawRect(
        Rect.fromCenter(center: Offset(math.cos(a), math.sin(a) - k * .3) * d, width: w, height: w),
        paint,
      );
    }
    c.drawCircle(
      Offset.zero,
      size * (.3 + k * .7),
      Paint()
        ..color = _white.withValues(alpha: (1 - k) * .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * .06 * (1 - k),
    );
  }

  @override
  bool shouldRepaint(HuntPainter o) => true;
}

/// One creature, [size] across, round the origin.
void paintPhantom(
  Canvas c,
  double size,
  Kind kind, {
  double t = 0,
  int? life,
  bool flash = false,
  Offset look = Offset.zero,
  double alpha = 1,
  int seed = 1,
}) {
  final r = size / 2, base = colorOf(kind), body = flash ? _white : base;
  final hsl = HSLColor.fromColor(base), deep = hsl.withLightness(hsl.lightness * .62).toColor();
  final wave = t * 5;
  if (alpha < 1) {
    c.saveLayer(
      Rect.fromCircle(center: Offset.zero, radius: size * 1.4),
      Paint()..color = _white.withValues(alpha: alpha),
    );
  }
  // Its light on the air.
  c.drawCircle(
    Offset.zero,
    r * 1.5,
    Paint()
      ..shader = RadialGradient(colors: [base.withValues(alpha: .34), base.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: Offset.zero, radius: r * 1.5)),
  );
  Path shape(double k) {
    final p = Path()
      ..moveTo(-r * .8 * k, r * .72)
      ..lineTo(-r * .8 * k, -r * .1)
      ..cubicTo(-r * .8 * k, -r * 1.25 * k, r * .8 * k, -r * 1.25 * k, r * .8 * k, -r * .1)
      ..lineTo(r * .8 * k, r * .72);
    // A hem that never stands still.
    const n = 5;
    for (var i = 0; i < n; i++) {
      final x1 = r * k * (.8 - 1.6 * (i + .5) / n), x2 = r * k * (.8 - 1.6 * (i + 1) / n);
      final d = r * (.24 + .1 * math.sin(wave + i * 1.7));
      p
        ..quadraticBezierTo(x1 + r * .16 * k, r * .72 + d, x1, r * .72 + d)
        ..quadraticBezierTo(x1 - r * .16 * k, r * .72 + d, x2, r * .72);
    }
    return p..close();
  }

  if (kind == Kind.darter) c.skew(math.sin(t * 9) * .12, 0);
  final whole = shape(1);
  c
    ..drawPath(whole, Paint()..color = body)
    ..save()
    ..clipPath(whole)
    ..drawPath(
      whole.shift(Offset(r * .34, 0)),
      Paint()..color = flash ? _white : Color.lerp(base, _white, .12)!,
    )
    ..drawRect(
      Rect.fromLTRB(-r, r * .3, r, r * 1.4),
      Paint()..color = deep.withValues(alpha: flash ? 0 : .45),
    )
    ..restore();
  // Bits that come off at one side.
  final bits = Paint()..color = body;
  for (var i = 0; i < 7; i++) {
    final k = (seed * (i + 3) * 37) % 100 / 100, flow = (t * .8 + k) % 1;
    final w = r * (.2 - flow * .14);
    c.drawRect(
      Rect.fromLTWH(r * (.74 + flow * .55), r * (-.5 + (i * .19)) - flow * r * .12, w, w),
      bits..color = body.withValues(alpha: 1 - flow),
    );
  }
  if (kind == Kind.shell) {
    final p = Paint()
      ..color = _white
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .07;
    for (var i = 1; i < (life ?? 3); i++) {
      c.drawArc(
        Rect.fromCircle(center: Offset(0, -r * .02), radius: r * (1.02 + i * .2)),
        t * (i.isOdd ? 1.6 : -1.3),
        math.pi * 1.45,
        false,
        p,
      );
    }
  }
  final eye = Offset(look.dx * r * .3 - r * .06, -r * .22 + look.dy * r * .2);
  if (kind == Kind.howler) {
    // Three eyes and a mouth.
    for (final (x, y, k) in [(-.36, -.34, .2), (.32, -.38, .24), (-.02, -.66, .15)]) {
      _eye(c, Offset(x * r, y * r) + look * r * .12, r * k, look, pink);
    }
    final open = .16 + .13 * math.sin(t * 3).abs();
    c.drawOval(
      Rect.fromCenter(center: Offset(0, r * .22), width: r * .8, height: r * open * 2),
      Paint()..color = _dark,
    );
    for (var i = 0; i < 5; i++) {
      final x = r * (-.26 + i * .13);
      c.drawPath(
        Path()..addPolygon([
          Offset(x - r * .055, r * (.22 - open * .8)),
          Offset(x + r * .055, r * (.22 - open * .8)),
          Offset(x, r * (.3 - open * .5)),
        ], true),
        Paint()..color = _white,
      );
    }
  } else {
    final blink = (t + 1.1) % 3.4 < .12 ? .12 : 1.0;
    c
      ..save()
      ..translate(eye.dx, eye.dy)
      ..scale(1, blink);
    _eye(c, Offset.zero, r * .42, look, kind == Kind.darter ? amber : pink);
    c.restore();
  }
  if (alpha < 1) c.restore();
}

void _eye(Canvas c, Offset at, double r, Offset look, Color iris) {
  final in_ = at + look * r * .5;
  c
    ..drawCircle(at, r, Paint()..color = _dark)
    ..drawCircle(at, r * .76, Paint()..color = _white)
    ..drawCircle(in_, r * .5, Paint()..color = iris)
    ..drawCircle(in_, r * .24, Paint()..color = _dark)
    ..drawCircle(in_ - Offset(r * .18, r * .2), r * .13, Paint()..color = _white);
}

/// One creature standing still in a list, or floating.
class PhantomPicture extends StatelessWidget {
  const PhantomPicture(this.kind, {super.key, required this.size, this.t = .4});
  final Kind kind;
  final double size, t;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _PicturePainter(kind, t));
}

class _PicturePainter extends CustomPainter {
  _PicturePainter(this.kind, this.t);
  final Kind kind;
  final double t;

  @override
  void paint(Canvas c, Size s) {
    c.translate(s.width / 2, s.height / 2);
    paintPhantom(c, s.width * .62, kind, t: t, seed: 7 + kind.index);
  }

  @override
  bool shouldRepaint(_PicturePainter o) => o.t != t || o.kind != kind;
}
