import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/content/catalogue.dart';
import 'tokens.dart';

/// Original app icons, drawn in code. Each has its own silhouette and a second
/// plate printed slightly out of place.
class AppIcon extends StatelessWidget {
  const AppIcon(this.id, {super.key, this.size = 56, this.dim = false});
  final String id;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Opacity(
      opacity: dim ? .4 : 1,
      child: CustomPaint(size: Size.square(size), painter: _IconPainter(id, appById[id]?.color ?? Hue.mute)),
    ),
  );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.id, this.color);
  final String id;
  final Color color;

  static Color plateFor(Color c) => switch (c) {
    Hue.flare => Hue.tide,
    Hue.tide => Hue.flare,
    Hue.dusk => Hue.brass,
    Hue.brass => Hue.rose,
    Hue.leaf => Hue.dusk,
    Hue.rose => Hue.tide,
    _ => Hue.flare,
  };

  Path _poly(double cx, double cy, double r, int n, [double turn = 0]) {
    final p = Path();
    for (var i = 0; i < n; i++) {
      final a = turn + i * 2 * math.pi / n - math.pi / 2;
      final o = Offset(cx + r * math.cos(a), cy + r * math.sin(a));
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  Path _rr(double l, double t, double w, double h, double r) =>
      Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)));

  Path _circle(double x, double y, double r) =>
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  /// Outer shapes on a 48-unit grid.
  Path _shape() => switch (id) {
    'ops' => _poly(24, 24, 21, 4),
    'atlas' =>
      Path()
        ..moveTo(24, 45)
        ..cubicTo(14, 33, 7, 27, 7, 18)
        ..arcToPoint(const Offset(41, 18), radius: const Radius.circular(17))
        ..cubicTo(41, 27, 34, 33, 24, 45)
        ..close(),
    'research' => _poly(24, 24, 21, 6),
    'trace' => _circle(24, 24, 20),
    'swarm' => _poly(24, 24, 21, 8, math.pi / 8),
    'crew' =>
      Path()
        ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4, 7, 40, 28), const Radius.circular(5)))
        ..moveTo(12, 34)
        ..lineTo(12, 44)
        ..lineTo(23, 34)
        ..close(),
    'chorus' => _circle(24, 24, 20),
    'cam' => _rr(4, 11, 40, 28, 4),
    'roll' => _rr(8, 4, 32, 40, 2),
    'wheels' => _rr(4, 9, 40, 30, 15),
    'scout' =>
      Path()
        ..moveTo(8, 5)
        ..lineTo(40, 5)
        ..lineTo(40, 44)
        ..lineTo(24, 34)
        ..lineTo(8, 44)
        ..close(),
    'breaker' => _rr(5, 5, 38, 38, 3),
    'deck' => _circle(24, 24, 20),
    'earshot' =>
      Path()
        ..moveTo(4, 24)
        ..quadraticBezierTo(24, -4, 44, 24)
        ..quadraticBezierTo(24, 52, 4, 24)
        ..close(),
    'scope' => _circle(24, 24, 20),
    'mirror' => Path()..addOval(const Rect.fromLTWH(9, 3, 30, 42)),
    'relay' =>
      Path()
        ..moveTo(24, 4)
        ..lineTo(44, 21)
        ..lineTo(39, 21)
        ..lineTo(39, 43)
        ..lineTo(9, 43)
        ..lineTo(9, 21)
        ..lineTo(4, 21)
        ..close(),
    'records' => _poly(24, 25, 22, 5),
    'guide' => _rr(9, 4, 30, 40, 2),
    'depot' =>
      Path()
        ..moveTo(5, 43)
        ..lineTo(5, 14)
        ..lineTo(14, 14)
        ..lineTo(14, 5)
        ..lineTo(34, 5)
        ..lineTo(34, 14)
        ..lineTo(43, 14)
        ..lineTo(43, 43)
        ..close(),
    _ => _poly(24, 24, 20, 12),
  };

  void _glyph(Canvas c, Paint fill, Paint line, Paint light) {
    void l(double a, double b, double x, double y, [Paint? p]) =>
        c.drawLine(Offset(a, b), Offset(x, y), p ?? line);
    void dot(double x, double y, double r, [Paint? p]) => c.drawCircle(Offset(x, y), r, p ?? fill);
    switch (id) {
      case 'ops':
        c.drawPath(
          Path()
            ..moveTo(26, 11)
            ..lineTo(16, 26)
            ..lineTo(23, 26)
            ..lineTo(21, 37)
            ..lineTo(32, 21)
            ..lineTo(25, 21)
            ..close(),
          fill,
        );
      case 'atlas':
        dot(24, 18, 9);
        dot(24, 18, 4, light);
      case 'research':
        l(24, 13, 15, 32);
        l(24, 13, 33, 32);
        l(24, 13, 24, 32);
        dot(24, 13, 4.5);
        dot(15, 32, 4);
        dot(33, 32, 4);
        dot(24, 32, 4);
      case 'trace':
        c.drawCircle(const Offset(24, 24), 11, line);
        l(24, 7, 24, 17);
        l(24, 31, 24, 41);
        l(7, 24, 17, 24);
        l(31, 24, 41, 24);
        dot(24, 24, 3.4);
      case 'swarm':
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          dot(24 + 11.5 * math.cos(a), 24 + 11.5 * math.sin(a), 3.4 + (i % 3) * .7);
        }
        dot(24, 24, 5);
      case 'crew':
        for (var i = 0; i < 3; i++) {
          dot(15 + i * 9, 21, 2.9);
        }
      case 'chorus':
        c.drawPath(
          Path()
            ..moveTo(12, 20)
            ..lineTo(20, 20)
            ..lineTo(31, 12)
            ..lineTo(31, 36)
            ..lineTo(20, 28)
            ..lineTo(12, 28)
            ..close(),
          fill,
        );
        c.drawArc(const Rect.fromLTWH(27, 17, 12, 14), -1.2, 2.4, false, line);
      case 'cam':
        dot(24, 25, 10);
        dot(24, 25, 6, light);
        dot(24, 25, 3);
        c.drawRect(const Rect.fromLTWH(34, 15, 5, 3), fill);
      case 'roll':
        for (var i = 0; i < 4; i++) {
          c.drawRect(Rect.fromLTWH(10.5, 8.0 + i * 9, 3, 5), fill);
          c.drawRect(Rect.fromLTWH(34.5, 8.0 + i * 9, 3, 5), fill);
        }
        c.drawRect(const Rect.fromLTWH(17, 8, 14, 14), fill);
        c.drawRect(const Rect.fromLTWH(17, 26, 14, 14), fill);
      case 'wheels':
        c.drawPath(
          Path()
            ..moveTo(9, 28)
            ..lineTo(12, 21)
            ..lineTo(18, 21)
            ..lineTo(22, 15)
            ..lineTo(32, 15)
            ..lineTo(36, 21)
            ..lineTo(39, 23)
            ..lineTo(39, 28)
            ..close(),
          fill,
        );
        dot(17, 29, 4.6);
        dot(32, 29, 4.6);
        dot(17, 29, 1.8, light);
        dot(32, 29, 1.8, light);
      case 'scout':
        c.drawPath(_poly(24, 19, 11, 5), fill);
        dot(24, 19.5, 3.6, light);
      case 'breaker':
        c.drawPath(
          Path()
            ..moveTo(5, 16)
            ..lineTo(18, 16)
            ..lineTo(18, 32)
            ..lineTo(31, 32)
            ..lineTo(31, 16)
            ..lineTo(43, 16),
          line,
        );
        dot(18, 24, 4);
        dot(31, 24, 4);
      case 'deck':
        dot(24, 24, 13.5);
        c.drawCircle(const Offset(24, 24), 9.5, light..style = PaintingStyle.stroke);
        light.style = PaintingStyle.fill;
        dot(24, 24, 4.5, light);
        dot(24, 24, 1.4);
      case 'earshot':
        const h = [6.0, 13.0, 20.0, 11.0, 16.0, 7.0];
        for (var i = 0; i < 6; i++) {
          l(12 + i * 4.8, 24 - h[i] / 2, 12 + i * 4.8, 24 + h[i] / 2);
        }
      case 'scope':
        c.drawPath(
          Path()
            ..moveTo(24, 7)
            ..lineTo(30, 24)
            ..lineTo(18, 24)
            ..close(),
          fill,
        );
        c.drawPath(
          Path()
            ..moveTo(24, 41)
            ..lineTo(30, 24)
            ..lineTo(18, 24)
            ..close(),
          line,
        );
      case 'mirror':
        c.drawArc(const Rect.fromLTWH(15, 9, 18, 30), 2.2, 1.9, false, line);
        dot(27, 19, 3.6);
        c.drawArc(const Rect.fromLTWH(20, 25, 14, 14), 3.3, 2.7, true, fill);
      case 'relay':
        dot(24, 24, 6.5);
        c.drawRect(const Rect.fromLTWH(21, 31, 6, 2.4), fill);
        c.drawRect(const Rect.fromLTWH(22, 35, 4, 2), fill);
        for (final a in const [-2.4, -1.57, -.74]) {
          l(24 + 9 * math.cos(a), 24 + 9 * math.sin(a), 24 + 12 * math.cos(a), 24 + 12 * math.sin(a));
        }
      case 'records':
        l(15, 34, 15, 27);
        l(21, 34, 21, 21);
        l(27, 34, 27, 24);
        l(33, 34, 33, 16);
      case 'guide':
        for (var i = 0; i < 4; i++) {
          l(15, 14 + i * 7, i.isOdd ? 27 : 33, 14 + i * 7);
        }
      case 'depot':
        c.drawRect(const Rect.fromLTWH(5, 19, 38, 2.6), fill);
        l(24, 25, 24, 38);
        l(24, 38, 18, 32);
        l(24, 38, 30, 32);
      default:
        for (var i = 0; i < 3; i++) {
          final y = 15.0 + i * 9;
          l(13, y, 35, y);
          dot([19.0, 30.0, 23.0][i], y, 4);
        }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final shape = _shape();
    canvas.drawPath(
      shape.shift(const Offset(2.2, 1.8)),
      Paint()..color = plateFor(color).withValues(alpha: .9),
    );
    canvas.drawPath(shape, Paint()..color = color);
    // A corner of halftone, so the flat colour reads as printed.
    canvas.save();
    canvas.clipPath(shape);
    final grain = Paint()..color = Hue.ink.withValues(alpha: .34);
    for (var y = 0; y < 13; y++) {
      for (var x = 0; x < 13; x++) {
        final px = x * 4.0 + (y.isOdd ? 2 : 0), py = y * 4.0;
        final r = ((px + py) / 96 - .52) * 4.4;
        if (r > .2) canvas.drawCircle(Offset(px, py), r, grain);
      }
    }
    canvas.restore();
    _glyph(
      canvas,
      Paint()..color = Hue.ink,
      Paint()
        ..color = Hue.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.square
        ..strokeJoin = StrokeJoin.miter,
      Paint()
        ..color = color
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(_IconPainter o) => o.id != id || o.color != color;
}
