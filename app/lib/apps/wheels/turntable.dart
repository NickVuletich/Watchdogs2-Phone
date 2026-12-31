import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/vehicles.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';

/// A vehicle on its stand. Drag it to turn it all the way round.
class Turntable extends ConsumerStatefulWidget {
  const Turntable(this.v, {super.key, this.grey = false});
  final Vehicle v;
  final bool grey;
  @override
  ConsumerState<Turntable> createState() => _TurntableState();
}

class _TurntableState extends ConsumerState<Turntable> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController.unbounded(vsync: this, value: 60)
    ..addListener(_step);
  int _shown = 60;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) _spin.value = 130;
    // All views are decoded before the first turn, so none of them flickers.
    Future.wait([for (var a = 0; a <= 180; a += 10) precacheImage(Art.car(widget.v.id, a), context)])
        .then((_) {
          if (!mounted || still) return;
          _spin.animateTo(130, duration: const Duration(milliseconds: 1100), curve: Curves.easeOutCubic);
        });
  }

  void _step() {
    final to = ((_spin.value / 10).round() * 10) % 360;
    if (to == _shown) return;
    setState(() => _shown = to);
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _by(double degrees) {
    ref.tick();
    final to = ((_spin.value / 10).round() * 10 + degrees);
    MediaQuery.disableAnimationsOf(context)
        ? _spin.value = to
        : _spin.animateTo(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), mirror = _shown > 180;
    Widget car = Pic(
      Art.car(widget.v.id, mirror ? 360 - _shown : _shown),
      fit: BoxFit.contain,
      align: Alignment.bottomCenter,
    );
    if (mirror) car = Transform.flip(flipX: true, child: car);
    if (widget.grey) car = ColorFiltered(colorFilter: greyPaint, child: car);
    return Semantics(
      container: true,
      label: '${widget.v.name}, ${widget.v.maker}. Turn it with a swipe',
      onIncrease: () => _by(30),
      onDecrease: () => _by(-30),
      value: '$_shown degrees',
      increasedValue: '${(_shown + 30) % 360} degrees',
      decreasedValue: '${(_shown - 30) % 360} degrees',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _spin.stop(),
        onHorizontalDragUpdate: (d) => _spin.value -= d.delta.dx * .62,
        onHorizontalDragEnd: (d) {
          final glide = (-d.velocity.pixelsPerSecond.dx * .12).clamp(-150.0, 150.0);
          _by(glide);
        },
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _StandPainter(_shown, widget.v.color, l))),
            Positioned(left: -14, right: -14, top: 0, bottom: 22, child: car),
          ],
        ),
      ),
    );
  }
}

const greyPaint = ColorFilter.matrix([
  .20, .50, .12, 0, 12, //
  .20, .50, .12, 0, 14, //
  .20, .50, .12, 0, 20, //
  0, 0, 0, 1, 0,
]);

/// Floor light and the ring of the turntable, whose marks move with it.
class _StandPainter extends CustomPainter {
  _StandPainter(this.angle, this.color, this.l);
  final int angle;
  final Color color;
  final Look l;

  @override
  void paint(Canvas c, Size s) {
    final mid = Offset(s.width / 2, s.height - 62), rx = s.width * .45, ry = 40.0;
    final glow = Rect.fromCenter(center: mid, width: s.width * 1.3, height: s.height * 1.25);
    c.drawOval(
      glow,
      Paint()
        ..shader = RadialGradient(colors: [color.withValues(alpha: .30), color.withValues(alpha: 0)])
            .createShader(glow),
    );
    c.drawOval(
      Rect.fromCenter(center: mid, width: rx * 2, height: ry * 2),
      Paint()
        ..color = l.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final on = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 36; i++) {
      final a = (i * 10 - angle) * math.pi / 180, big = i % 9 == 0;
      final front = math.sin(a) > 0;
      final at = Offset(math.cos(a), math.sin(a));
      c.drawLine(
        mid + Offset(at.dx * rx, at.dy * ry),
        mid + Offset(at.dx * rx * (big ? 1.06 : 1.03), at.dy * ry * (big ? 1.16 : 1.08)),
        on
          ..color = (big ? l.accent : l.mute).withValues(alpha: front ? 1 : .35)
          ..strokeWidth = big ? 3 : 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_StandPainter o) => o.angle != angle || o.color != color;
}
