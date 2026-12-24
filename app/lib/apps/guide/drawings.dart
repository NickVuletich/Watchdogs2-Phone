import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';

const _red = Color(0xFFE5362B), _white = Color(0xFFFFFFFF);

/// The drawing next to a page of a lesson. It draws itself once.
class LessonDrawing extends StatelessWidget {
  const LessonDrawing(this.lesson, this.page, {super.key});
  final String lesson;
  final int page;

  static const _about = {
    'heat0': 'One of many bars is under a magnifying glass',
    'heat1': 'A line runs level, then shoots up above the baseline',
    'heat2': 'Four gadgets around a router. One sends far more than the others',
    'identity0': 'Something you know, something you have, something you are',
    'identity1': 'A password and a code from a phone open the door together',
    'identity2': 'Code by text is weak, an app is better, a security key is strongest',
    'framing0': 'A tower placed a third of the way into the picture',
    'framing1': 'The edges of a stairway lead to the top',
    'framing2': 'A low sun makes long shadows, a high sun short ones',
    'circuits0': 'A lamp lights when the loop is closed',
    'circuits1': 'Three lamps on one path, and three lamps with a path each',
    'circuits2': 'Three points along a wire work, the fourth does not',
  };

  @override
  Widget build(BuildContext context) {
    final id = '$lesson$page', photo = {'framing0': 'coit', 'framing1': 'tiles'}[id];
    return Semantics(
      image: true,
      label: _about[id],
      child: Container(
        height: 236,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _white,
          border: Border.all(color: Hue.ink, width: 3),
        ),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(id),
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 1300),
          curve: Curves.easeInOutCubic,
          builder: (_, t, _) => Stack(
            fit: StackFit.expand,
            children: [
              if (photo != null)
                Pic(
                  Art.place(photo),
                  // Moves the tower off the centre.
                  align: Alignment(photo == 'coit' ? 0 : 0, photo == 'coit' ? -.4 : 0),
                ),
              CustomPaint(painter: _LessonPainter(id, t)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LessonPainter extends CustomPainter {
  _LessonPainter(this.id, this.t);
  final String id;
  final double t;
  late Canvas c;
  late Size s;

  Paint _line([Color color = Hue.ink, double w = 4]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = w;
  Paint _fill([Color color = Hue.ink]) => Paint()..color = color;

  void _word(String text, Offset at, {double size = 15, Color color = Hue.ink, double shown = 1}) {
    if (shown <= 0) return;
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: Type.strong(size, color.withValues(alpha: shown.clamp(0, 1))),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 160);
    p.paint(c, at - Offset(p.width / 2, p.height / 2));
    p.dispose();
  }

  void _icon(IconData icon, Offset at, double size, [Color color = Hue.ink]) {
    final p = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(c, at - Offset(p.width / 2, p.height / 2));
    p.dispose();
  }

  /// Part [i] of [n], each starting a little after the one before.
  double _step(int i, int n) => ((t * (n + 1) - i) / 1.6).clamp(0.0, 1.0);

  void _lamp(Offset at, double r, {required bool on}) {
    if (on) {
      for (var i = 0; i < 8; i++) {
        final d = Offset(math.cos(i * math.pi / 4), math.sin(i * math.pi / 4));
        c.drawLine(at + d * (r + 5), at + d * (r + 12), _line(Hue.ink, 3));
      }
    }
    c
      ..drawCircle(at, r, _fill(on ? Hue.brass : _white))
      ..drawCircle(at, r, _line())
      ..drawLine(at + Offset(-r * .6, -r * .6), at + Offset(r * .6, r * .6), _line(Hue.ink, 3))
      ..drawLine(at + Offset(r * .6, -r * .6), at + Offset(-r * .6, r * .6), _line(Hue.ink, 3));
  }

  /// A source of current across a wire that runs up and down.
  void _battery(Offset at) {
    c
      ..drawRect(Rect.fromCenter(center: at, width: 40, height: 12), _fill(_white))
      ..drawLine(at + const Offset(-18, -6), at + const Offset(18, -6), _line(Hue.ink, 5))
      ..drawLine(at + const Offset(-10, 6), at + const Offset(10, 6), _line(Hue.ink, 5));
  }

  @override
  void paint(Canvas canvas, Size size) {
    c = canvas;
    s = size;
    final w = s.width, h = s.height;
    switch (id) {
      case 'heat0':
        const levels = [.4, .5, .36, .46, .42, .52, .38, .45];
        final x0 = w * .09, step = (w * .82) / levels.length;
        for (final (i, v) in levels.indexed) {
          final top = h * .86 - h * v * _step(i, 8);
          c.drawRect(
            Rect.fromLTRB(x0 + i * step + 4, top, x0 + (i + 1) * step - 4, h * .86),
            _fill(i == 5 ? Hue.brass : Hue.ink),
          );
        }
        c.drawLine(Offset(w * .06, h * .86), Offset(w * .94, h * .86), _line());
        final m = Offset(x0 + (1.2 + 4.3 * t) * step, h * .47);
        c
          ..drawCircle(m, 40, _line(_red, 8))
          ..drawLine(m + const Offset(29, 29), m + const Offset(58, 58), _line(_red, 12));
      case 'heat1':
        final base = h * .68;
        for (var x = w * .06; x < w * .94; x += 14) {
          c.drawLine(Offset(x, base - 18), Offset(x + 7, base - 18), _line(const Color(0xFF8A8A8A), 2.5));
        }
        _word('baseline', Offset(w * .17, base + 26));
        final path = Path();
        const n = 80;
        for (var i = 0; i <= (n * t).round(); i++) {
          final u = i / n;
          final wave = math.sin(i * 1.3) * 6 + math.sin(i * .47) * 5;
          final peak = math.exp(-math.pow((u - .74) / .045, 2)) * h * .52;
          final p = Offset(w * (.06 + .88 * u), base + wave * (1 - peak / h) - peak);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        c.drawPath(path, _line(_red, 5));
        _word('noticed', Offset(w * .74, h * .09), color: _red, shown: (t - .8) * 5);
      case 'heat2':
        final m = Offset(w / 2, h / 2);
        const gadgets = [
          (Icons.tv_sharp, Offset(-.36, -.27)),
          (Icons.videocam_sharp, Offset(.36, -.27)),
          (Icons.speaker_sharp, Offset(-.36, .27)),
          (Icons.lightbulb_sharp, Offset(.36, .27)),
        ];
        for (final (i, (icon, d)) in gadgets.indexed) {
          final at = m + Offset(d.dx * w, d.dy * h), loud = i == 1;
          c.drawLine(at, m, _line(loud ? _red : Hue.ink, loud ? 3 + 11 * t : 3));
          for (var k = 0; k < (loud ? 7 : 2); k++) {
            final u = ((k / (loud ? 7 : 2)) + t * .9) % 1;
            c.drawCircle(Offset.lerp(at, m, u)!, loud ? 5 : 4, _fill(loud ? _white : Hue.ink));
          }
          c
            ..drawCircle(at, 29, _fill(loud ? _red : _white))
            ..drawCircle(at, 29, _line());
          _icon(icon, at, 32, loud ? _white : Hue.ink);
        }
        final box = Rect.fromCenter(center: m, width: 84, height: 50);
        c
          ..drawRect(box, _fill(Hue.brass))
          ..drawRect(box, _line());
        _icon(Icons.router_sharp, m, 36);
      case 'identity0':
        for (final (i, (icon, word)) in const [
          (Icons.password_sharp, 'know'),
          (Icons.smartphone_sharp, 'have'),
          (Icons.fingerprint_sharp, 'are'),
        ].indexed) {
          final v = Curves.easeOutBack.transform(_step(i, 3));
          final at = Offset(w * (.19 + .31 * i), h * .43);
          c
            ..drawCircle(at, 46 * v, _fill(Hue.brass))
            ..drawCircle(at, 46 * v, _line());
          if (v > .1) _icon(icon, at, 50 * v);
          _word(word, Offset(at.dx, h * .8), size: 19, shown: _step(i, 3));
        }
      case 'identity1':
        for (final (i, (icon, y)) in const [
          (Icons.password_sharp, .29),
          (Icons.smartphone_sharp, .71),
        ].indexed) {
          final at = Offset(w * .2, h * y), v = _step(i, 3);
          final box = Rect.fromCenter(center: at, width: 88, height: 70);
          c
            ..drawLine(
              at + const Offset(44, 0),
              Offset.lerp(at + const Offset(44, 0), Offset(w * .7, h * .5), v)!,
              _line(),
            )
            ..drawRect(box, _fill(_white))
            ..drawRect(box, _line());
          _icon(icon, at, 42);
          if (v > .9) {
            c.drawCircle(box.topRight, 14, _fill(const Color(0xFF1C9E58)));
            _icon(Icons.check_sharp, box.topRight, 20, _white);
          }
        }
        final open = _step(2, 3);
        final door = Rect.fromCenter(center: Offset(w * .78, h * .5), width: 92, height: 160);
        c
          ..drawRect(door, _fill(Hue.ink))
          ..drawRect(door, _line());
        // The door swings on its right side.
        final leaf = door.width * (1 - open * .62);
        final panel = Path()
          ..moveTo(door.right, door.top)
          ..lineTo(door.right - leaf, door.top + 14 * open)
          ..lineTo(door.right - leaf, door.bottom + 14 * open)
          ..lineTo(door.right, door.bottom)
          ..close();
        c
          ..drawPath(panel, _fill(Hue.brass))
          ..drawPath(panel, _line())
          ..drawCircle(Offset(door.right - leaf + 13, door.center.dy + 8 * open), 5, _fill());
      case 'identity2':
        for (final (i, (icon, word, v)) in const [
          (Icons.sms_sharp, 'text', .3),
          (Icons.phonelink_lock_sharp, 'app', .55),
          (Icons.key_sharp, 'key', .8),
        ].indexed) {
          final x = w * (.2 + .3 * i), top = h * .84 - h * v * .8 * _step(i, 3);
          final bar = Rect.fromLTRB(x - 40, top, x + 40, h * .84);
          c
            ..drawRect(bar, _fill(i == 2 ? Hue.brass : _white))
            ..drawRect(bar, _line());
          _icon(icon, Offset(x, top + 26), 34);
          _word(word, Offset(x, h * .92), size: 16);
        }
      case 'framing0':
        final p = _line(_white, 2.5);
        for (final f in const [1 / 3, 2 / 3]) {
          c
            ..drawLine(Offset(w * f, 0), Offset(w * f, h * t), p)
            ..drawLine(Offset(0, h * f), Offset(w * t, h * f), p);
        }
        c.drawCircle(Offset(w / 3, h / 3), 26 * t, _line(_red, 5));
      case 'framing1':
        final top = Offset(w * .5, h * .12);
        for (final x in const [.18, .82]) {
          final from = Offset(w * x, h);
          c.drawLine(from, Offset.lerp(from, top, t)!, _line(_red, 6));
        }
        if (t > .9) c.drawCircle(top, 18, _line(_red, 5));
      case 'framing2':
        for (final (i, (x, sunX, sunY, long)) in const [
          (.27, .08, .52, 92.0),
          (.75, .75, .15, 13.0),
        ].indexed) {
          final foot = Offset(w * x, h * .74), sun = Offset(w * sunX, h * sunY);
          c
            ..drawOval(
              Rect.fromLTRB(foot.dx - 8, foot.dy - 7, foot.dx + 12 + long * t, foot.dy + 7),
              _fill(const Color(0xFFB9B4A0)),
            )
            ..drawCircle(sun, 19, _fill(i == 0 ? const Color(0xFFFF8A1E) : Hue.brass))
            ..drawCircle(sun, 19, _line());
          _icon(Icons.accessibility_new_sharp, foot - const Offset(0, 34), 78);
        }
        c
          ..drawLine(Offset(0, h * .8), Offset(w, h * .8), _line())
          ..drawLine(Offset(w * .5, 0), Offset(w * .5, h), _line(Hue.ink, 3));
        _word('evening', Offset(w * .25, h * .9), size: 16);
        _word('noon', Offset(w * .75, h * .9), size: 16);
      case 'circuits0':
        final r = Rect.fromLTRB(w * .2, h * .22, w * .8, h * .78), closed = t > .75;
        final gap = Offset(w * .5, r.bottom);
        c
          ..drawPath(
            Path()
              ..moveTo(gap.dx - 26, gap.dy)
              ..lineTo(r.left, r.bottom)
              ..lineTo(r.left, r.top)
              ..lineTo(r.right, r.top)
              ..lineTo(r.right, r.bottom)
              ..lineTo(gap.dx + 26, gap.dy),
            _line(closed ? _red : Hue.ink, 6),
          )
          // A switch that falls shut.
          ..drawLine(
            gap - const Offset(26, 0),
            gap - const Offset(26, 0) + Offset.fromDirection(-(1 - (t / .75).clamp(0, 1)) * .8, 52),
            _line(closed ? _red : Hue.ink, 6),
          )
          ..drawCircle(gap - const Offset(26, 0), 6, _fill())
          ..drawCircle(gap + const Offset(26, 0), 6, _fill());
        _battery(Offset(r.left, h * .5));
        _lamp(Offset(w * .5, r.top), 23, on: closed);
      case 'circuits1':
        final broken = t > .6;
        // One path.
        final a = Rect.fromLTRB(w * .08, h * .2, w * .42, h * .74);
        c.drawRect(a, _line(Hue.ink, 5));
        _battery(Offset(a.left, a.center.dy));
        for (var i = 0; i < 3; i++) {
          _lamp(Offset(a.right, a.top + a.height * (i * .5)), 15, on: !broken);
        }
        if (broken) _icon(Icons.close_sharp, a.centerRight, 44, _red);
        _word('series', Offset(a.center.dx, h * .91), size: 16);
        // A path each.
        final b = Rect.fromLTRB(w * .57, h * .2, w * .92, h * .74);
        c
          ..drawLine(b.topLeft, b.bottomLeft, _line(Hue.ink, 5))
          ..drawLine(b.topRight, b.bottomRight, _line(Hue.ink, 5));
        for (var i = 0; i < 3; i++) {
          final y = b.top + b.height * i * .5;
          c.drawLine(Offset(b.left, y), Offset(b.right, y), _line(Hue.ink, 5));
          _lamp(Offset(b.center.dx, y), 15, on: !broken || i != 1);
          if (broken && i == 1) _icon(Icons.close_sharp, Offset(b.center.dx, y), 44, _red);
        }
        _word('parallel', Offset(b.center.dx, h * .91), size: 16);
      case 'circuits2':
        final y = h * .5, cut = w * .74;
        c
          ..drawLine(Offset(w * .1, y), Offset(cut - 12, y), _line(Hue.ink, 7))
          ..drawLine(Offset(cut + 12, y), Offset(w * .94, y), _line(const Color(0xFFB9B4A0), 7));
        for (final d in const [-9.0, 9.0]) {
          c.drawLine(Offset(cut + d - 6, y - 14), Offset(cut + d + 6, y + 14), _line(_red, 5));
        }
        final box = Rect.fromCenter(center: Offset(w * .1, y), width: 46, height: 46);
        c
          ..drawRect(box, _fill(Hue.brass))
          ..drawRect(box, _line());
        _icon(Icons.bolt_sharp, box.center, 34);
        for (final (i, x) in const [.28, .45, .62, .87].indexed) {
          final v = _step(i, 4), good = i < 3, at = Offset(w * x, y - 52);
          if (v <= 0) continue;
          c
            ..drawLine(Offset(w * x, y), at + const Offset(0, 18), _line(Hue.ink, 3))
            ..drawCircle(Offset(w * x, y), 7, _fill())
            ..drawCircle(at, 20 * v, _fill(good ? const Color(0xFF1C9E58) : _red));
          if (v > .6) _icon(good ? Icons.check_sharp : Icons.close_sharp, at, 27, _white);
        }
        _word('the break is here', Offset(cut, y + 48), color: _red, size: 16, shown: (t - .8) * 5);
    }
  }

  @override
  bool shouldRepaint(_LessonPainter o) => o.id != id || o.t != t;
}

/// The handbook's cover of a lesson or article.
class Plate extends StatelessWidget {
  const Plate(this.id, {super.key, this.align = Alignment.center});
  final String id;
  final Alignment align;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(border: Border.all(color: Look.of(context).line, width: 3)),
    child: Pic(Art.guide(id), align: align),
  );
}
