import 'package:flutter/widgets.dart';

import '../../core/content/vehicles.dart';
import '../../design/tokens.dart';

/// Side views, drawn on a 200 x 96 sheet. No real model was used.
class VehicleArt extends StatelessWidget {
  const VehicleArt(this.v, {super.key, this.dim = false});
  final Vehicle v;
  final bool dim;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 200 / 96,
    child: CustomPaint(painter: _ArtPainter(v.body, dim ? Hue.line : v.color, dim)),
  );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.body, this.color, this.dim);
  final Body body;
  final Color color;
  final bool dim;

  static Path _p(List<double> v) {
    final p = Path()..moveTo(v[0], v[1]);
    for (var i = 2; i < v.length; i += 2) {
      p.lineTo(v[i], v[i + 1]);
    }
    return p..close();
  }

  /// Body, windows, wheels as (x, radius).
  (Path, List<Path>, List<(double, double)>) get _shape => switch (body) {
    Body.sedan => (
      _p([10, 70, 12, 52, 48, 46, 72, 26, 122, 25, 148, 45, 186, 50, 191, 70]),
      [
        _p([58, 46, 76, 31, 96, 31, 96, 46]),
        _p([101, 31, 119, 31, 137, 46, 101, 46]),
      ],
      [(46, 16), (154, 16)],
    ),
    Body.coupe => (
      _p([6, 70, 10, 55, 50, 49, 84, 29, 116, 28, 158, 46, 192, 50, 195, 62, 190, 70]),
      [
        _p([68, 48, 88, 34, 106, 33, 106, 48]),
        _p([111, 33, 117, 33, 141, 47, 111, 48]),
      ],
      [(44, 17), (156, 17)],
    ),
    Body.hatch => (
      _p([26, 70, 26, 48, 38, 24, 104, 22, 134, 44, 168, 50, 172, 70]),
      [
        _p([37, 44, 45, 29, 72, 28, 72, 45]),
        _p([77, 28, 101, 27, 121, 45, 77, 45]),
      ],
      [(54, 15), (144, 15)],
    ),
    Body.van => (
      _p([14, 72, 14, 14, 128, 12, 160, 40, 188, 48, 190, 72]),
      [
        _p([112, 20, 125, 20, 148, 42, 112, 42]),
      ],
      [(48, 16), (156, 16)],
    ),
    Body.truck => (
      _p([8, 70, 8, 44, 94, 44, 96, 20, 140, 18, 158, 42, 190, 46, 192, 70]),
      [
        _p([104, 40, 104, 26, 136, 25, 148, 41]),
      ],
      [(42, 19), (158, 19)],
    ),
    Body.buggy => (
      _p([22, 64, 30, 46, 74, 46, 86, 20, 128, 20, 134, 26, 94, 28, 88, 48, 150, 46, 180, 56, 176, 66]),
      [],
      [(44, 21), (158, 21)],
    ),
    Body.scooter => (
      _p([48, 70, 46, 50, 90, 46, 96, 62, 124, 62, 134, 18, 122, 18, 122, 12, 142, 12, 154, 62, 142, 72]),
      [],
      [(58, 14), (150, 14)],
    ),
    Body.bike => (
      _p([
        36,
        44,
        84,
        42,
        98,
        30,
        130,
        32,
        134,
        14,
        146,
        16,
        142,
        30,
        156,
        66,
        146,
        68,
        134,
        50,
        118,
        66,
        82,
        66,
        66,
        54,
        44,
        52,
      ]),
      [],
      [(50, 21), (154, 21)],
    ),
  };

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 200);
    final (body, windows, wheels) = _shape;
    final second = dim ? Hue.ink3 : (color == Hue.flare || color == Hue.brass ? Hue.tide : Hue.flare);
    c.drawPath(body.shift(const Offset(4, 3)), Paint()..color = second);
    c.drawPath(body, Paint()..color = color);
    c.save();
    c.clipPath(body);
    final p = Paint()..color = Hue.ink.withValues(alpha: .42);
    for (var y = 0, row = 0; y < 96; y += 4, row++) {
      for (var x = 0; x < 200; x += 4) {
        final r = ((y - 34) / 42 + (x - 100) / 700) * 2.1;
        if (r > .25) c.drawCircle(Offset(x + (row.isOdd ? 2.0 : 0), y.toDouble()), r.clamp(0, 2.5), p);
      }
    }
    c.restore();
    for (final w in windows) {
      c.drawPath(w, Paint()..color = Hue.ink);
      c.save();
      c.clipPath(w);
      c.drawPath(_p([0, 0, 60, 0, 200, 96, 170, 96]), Paint()..color = Hue.paper.withValues(alpha: .16));
      c.restore();
    }
    if (this.body == Body.bike) _bikeParts(c, second);
    for (final (x, r) in wheels) {
      final o = Offset(x, 90 - r);
      c.drawCircle(o, r + 3, Paint()..color = Hue.ink);
      c.drawCircle(o, r, Paint()..color = dim ? Hue.ink3 : const Color(0xFF3A3D46));
      c.drawCircle(o, r * .56, Paint()..color = dim ? Hue.line : Hue.paper);
      c.drawCircle(o, r * .22, Paint()..color = Hue.ink);
    }
  }

  /// Fork, swingarm, seat, handlebar and headlight.
  void _bikeParts(Canvas c, Color second) {
    final metal = Paint()
      ..color = dim ? Hue.line : Hue.paper
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(139, 24), const Offset(154, 69), metal);
    c.drawLine(const Offset(86, 60), const Offset(50, 69), metal);
    c.drawLine(const Offset(139, 16), const Offset(126, 10), metal..strokeWidth = 4.5);
    c.drawPath(_p([40, 38, 86, 35, 98, 26, 101, 31, 90, 43, 42, 44]), Paint()..color = Hue.ink);
    c.drawPath(_p([42, 36, 86, 33, 97, 25, 99, 29, 88, 39, 43, 40]), Paint()..color = second);
    c.drawCircle(const Offset(147, 23), 6, Paint()..color = Hue.ink);
    c.drawCircle(const Offset(147, 23), 4, Paint()..color = dim ? Hue.line : Hue.paper);
  }

  @override
  bool shouldRepaint(_ArtPainter o) => o.body != body || o.color != color || o.dim != dim;
}
