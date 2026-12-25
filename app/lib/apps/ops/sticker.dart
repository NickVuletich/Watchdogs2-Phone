import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../design/tokens.dart';

/// The cuts a sticker comes in.
enum Cut { burst, shield, diamond, ticket, hexagon, round, arch, drop }

/// Printed vinyl with a white edge. Until it is earned it is an empty place on
/// the sheet with a cutting line, which fills with ink from below.
class Sticker extends StatelessWidget {
  const Sticker({
    super.key,
    required this.cut,
    required this.icon,
    required this.color,
    required this.second,
    required this.done,
    required this.size,
    this.turn = 0,
  });
  final Cut cut;
  final IconData icon;
  final Color color, second;

  /// 0 to 1. The sticker is there at 1.
  final double done, size, turn;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: done >= 1 ? turn : 0,
    child: CustomPaint(size: Size.square(size), painter: _StickerPainter(cut, icon, color, second, done)),
  );
}

Path cutPath(Cut cut, double r) {
  Path ring(int n, double Function(int i) at, {double from = -math.pi / 2}) => Path()
    ..addPolygon([
      for (var i = 0; i < n; i++)
        Offset(math.cos(from + i * 2 * math.pi / n), math.sin(from + i * 2 * math.pi / n)) * at(i),
    ], true);
  switch (cut) {
    case Cut.burst:
      return ring(28, (i) => i.isEven ? r : r * .84);
    case Cut.shield:
      return Path()
        ..moveTo(0, -r)
        ..cubicTo(r * .35, -r * .78, r * .62, -r * .74, r * .84, -r * .74)
        ..cubicTo(r * .9, r * .2, r * .5, r * .74, 0, r)
        ..cubicTo(-r * .5, r * .74, -r * .9, r * .2, -r * .84, -r * .74)
        ..cubicTo(-r * .62, -r * .74, -r * .35, -r * .78, 0, -r)
        ..close();
    case Cut.diamond:
      return ring(4, (_) => r * 1.04);
    case Cut.ticket:
      final body = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 1.42),
            Radius.circular(r * .1),
          ),
        );
      final holes = Path()
        ..addOval(Rect.fromCircle(center: Offset(-r, 0), radius: r * .2))
        ..addOval(Rect.fromCircle(center: Offset(r, 0), radius: r * .2));
      return Path.combine(PathOperation.difference, body, holes);
    case Cut.hexagon:
      return ring(6, (_) => r);
    case Cut.round:
      return Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r * .94));
    case Cut.arch:
      return Path()
        ..moveTo(-r * .78, r * .92)
        ..lineTo(-r * .78, -r * .16)
        ..arcToPoint(Offset(r * .78, -r * .16), radius: Radius.circular(r * .78))
        ..lineTo(r * .78, r * .92)
        ..close();
    case Cut.drop:
      return Path()
        ..moveTo(0, r)
        ..cubicTo(-r * .35, r * .5, -r * .86, r * .25, -r * .86, -r * .18)
        ..arcToPoint(Offset(r * .86, -r * .18), radius: Radius.circular(r * .86))
        ..cubicTo(r * .86, r * .25, r * .35, r * .5, 0, r)
        ..close();
  }
}

class _StickerPainter extends CustomPainter {
  _StickerPainter(this.cut, this.icon, this.color, this.second, this.done);
  final Cut cut;
  final IconData icon;
  final Color color, second;
  final double done;

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2, got = done >= 1, face = cutPath(cut, r * .8);
    c.translate(r, r);
    // The middle of a drop or an arch is not where its picture sits.
    final heart = switch (cut) {
      Cut.drop => Offset(0, -r * .14),
      Cut.arch => Offset(0, r * .02),
      Cut.shield => Offset(0, -r * .08),
      _ => Offset.zero,
    };
    if (got) {
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .2
        ..strokeJoin = StrokeJoin.round;
      c
        ..drawPath(face.shift(Offset(r * .03, r * .06)), edge..color = const Color(0x8C000000))
        ..drawPath(face, edge..color = const Color(0xFFFFFFFF));
    }
    c
      ..save()
      ..clipPath(face);
    void print() {
      final box = Rect.fromCircle(center: Offset.zero, radius: r);
      c.drawRect(box, Paint()..color = color);
      // The second ink comes as dots that grow towards the lower right.
      final step = r * .135, dots = Paint()..color = second;
      for (var y = -8; y <= 8; y++) {
        for (var x = -8; x <= 8; x++) {
          final p = Offset((x + (y.isOdd ? .5 : 0)) * step, y * step);
          final k = ((p.dx + p.dy) / r * .62 + .28).clamp(0.0, 1.0);
          if (k > .04) c.drawCircle(p, step * .78 * k, dots);
        }
      }
    }

    if (got) {
      print();
    } else {
      c.drawPaint(Paint()..color = const Color(0xFF1B1B1D));
      if (done > 0) {
        c
          ..save()
          ..clipRect(Rect.fromLTRB(-r, r * .8 - r * 1.6 * done, r, r));
        print();
        c
          ..drawColor(const Color(0x59000000), BlendMode.srcOver)
          ..restore();
      }
    }
    c.restore();
    _icon(c, heart, r * .86, got);
    if (!got) {
      // A cutting line.
      final line = Paint()
        ..color = const Color(0xFF6A6A70)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * .035;
      for (final m in face.computeMetrics()) {
        final n = (m.length / (r * .17)).round(), step = m.length / n;
        for (var i = 0; i < n; i++) {
          c.drawPath(m.extractPath(i * step, (i + .55) * step), line);
        }
      }
    } else {
      // Light along the upper edge, as on something glossy.
      c
        ..save()
        ..clipPath(face)
        ..drawPath(
          Path()..addPolygon([Offset(-r, -r), Offset(r * .3, -r), Offset(-r * .55, r), Offset(-r, r)], true),
          Paint()..color = const Color(0x24FFFFFF),
        )
        ..restore();
    }
  }

  void _icon(Canvas c, Offset at, double size, bool got) {
    TextPainter glyph(Color color) => TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          color: color,
        ),
      ),
    )..layout();
    final p = glyph(got ? const Color(0xFFFFFFFF) : const Color(0xFF8C8C93));
    final o = at - Offset(p.width / 2, p.height / 2);
    // Two plates that are not quite in register.
    if (got) glyph(Hue.ink).paint(c, o + Offset(size * .055, size * .055));
    p.paint(c, o);
  }

  @override
  bool shouldRepaint(_StickerPainter o) => o.done != done || o.color != color || o.cut != cut;
}
