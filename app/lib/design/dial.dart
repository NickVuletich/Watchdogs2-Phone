import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The face of a clock. [mark] is a small wedge at a time of day, such as the
/// next alarm.
class ClockDial extends StatelessWidget {
  const ClockDial(
    this.time, {
    super.key,
    required this.size,
    this.face = const Color(0xFFFFFFFF),
    this.ink = const Color(0xFF1F3042),
    this.hand = const Color(0xFFEB3C3C),
    this.seconds = true,
    this.mark,
    this.numbers = false,
  });
  final DateTime time;
  final double size;
  final Color face, ink, hand;
  final bool seconds, numbers;
  final DateTime? mark;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _DialPainter(this, time, mark));
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.d, this.time, this.mark);
  final ClockDial d;
  final DateTime time;
  final DateTime? mark;

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2, m = Offset(r, r);
    Offset at(double turn, double dist) =>
        m + Offset(math.sin(turn * 2 * math.pi), -math.cos(turn * 2 * math.pi)) * (r * dist);
    c.drawCircle(m, r, Paint()..color = d.face);
    if (mark case final t?) {
      final turn = (t.hour % 12 + t.minute / 60) / 12;
      c.drawPath(
        Path()..addPolygon([at(turn, .84), at(turn - .014, .98), at(turn + .014, .98)], true),
        Paint()..color = d.hand,
      );
    }
    final fine = s.width > 90;
    for (var i = 0; i < (fine ? 60 : 12); i++) {
      final step = fine ? 60 : 12, big = fine ? i % 5 == 0 : true, quarter = i % (step ~/ 4) == 0;
      if (d.numbers && big) continue;
      c.drawLine(
        at(i / step, .93),
        at(i / step, quarter ? .77 : (big ? .82 : .89)),
        Paint()
          ..color = d.ink.withValues(alpha: big ? 1 : .35)
          ..strokeWidth = r * (quarter ? .05 : (big ? .032 : .012)),
      );
    }
    if (d.numbers) {
      for (var i = 1; i <= 12; i++) {
        final t = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: '$i',
            style: TextStyle(
              fontFamily: 'Archivo',
              fontVariations: const [FontVariation('wdth', 84), FontVariation('wght', 780)],
              fontSize: r * .22,
              color: d.ink,
            ),
          ),
        )..layout();
        t.paint(c, at(i / 12, .8) - Offset(t.width / 2, t.height / 2));
        t.dispose();
      }
    }
    void hand(double turn, double long, double wide, Color color, [double tail = 0]) => c.drawLine(
      at(turn + .5, tail),
      at(turn, long),
      Paint()
        ..color = color
        ..strokeWidth = r * wide
        ..strokeCap = StrokeCap.round,
    );
    final sec = time.second + time.millisecond / 1000, min = time.minute + sec / 60;
    hand((time.hour % 12 + min / 60) / 12, .46, .085, d.ink);
    hand(min / 60, d.numbers ? .62 : .7, .06, d.ink);
    if (d.seconds) hand(sec / 60, .8, .022, d.hand, .18);
    c
      ..drawCircle(m, r * .075, Paint()..color = d.seconds ? d.hand : d.ink)
      ..drawCircle(m, r * .025, Paint()..color = d.face);
  }

  @override
  bool shouldRepaint(_DialPainter o) => o.time != time || o.mark != mark || o.d.face != d.face;
}
