import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/services/weather.dart';

/// The sign for a weather code of the forecast service.
IconData skyIcon(int code, {required bool night}) => switch (Weather.skyOf(code)) {
  Sky.clear => night ? Icons.nightlight_sharp : Icons.wb_sunny_sharp,
  Sky.partly => night ? Icons.nights_stay_sharp : Icons.wb_cloudy_sharp,
  Sky.cloud => Icons.cloud_sharp,
  Sky.fog => Icons.foggy,
  Sky.rain => Icons.water_drop_sharp,
  Sky.snow => Icons.ac_unit_sharp,
  Sky.storm => Icons.thunderstorm_sharp,
};

/// The weather, drawn. Moves slowly while [moving]; a still picture otherwise.
class SkyView extends StatefulWidget {
  const SkyView(this.sky, {super.key, required this.night, this.moving = true});
  final Sky sky;
  final bool night, moving;

  /// The colours of this sky, top and bottom.
  static (Color, Color) colours(Sky s, bool night) => switch ((s, night)) {
    (Sky.clear, false) => (const Color(0xFF1C74D4), const Color(0xFF8FD0F5)),
    (Sky.clear, true) => (const Color(0xFF080B24), const Color(0xFF2B3A77)),
    (Sky.partly, false) => (const Color(0xFF2B79C9), const Color(0xFFA9D3EC)),
    (Sky.partly, true) => (const Color(0xFF0C1130), const Color(0xFF39477C)),
    (Sky.cloud, false) => (const Color(0xFF566B82), const Color(0xFFA3B1BD)),
    (Sky.cloud, true) => (const Color(0xFF171C28), const Color(0xFF414B5C)),
    (Sky.fog, false) => (const Color(0xFF7D8B93), const Color(0xFFC9CDC9)),
    (Sky.fog, true) => (const Color(0xFF23282F), const Color(0xFF596068)),
    (Sky.rain, false) => (const Color(0xFF34495E), const Color(0xFF6F8799)),
    (Sky.rain, true) => (const Color(0xFF0E1622), const Color(0xFF2F4152)),
    (Sky.snow, false) => (const Color(0xFF7E95AC), const Color(0xFFDCE6EE)),
    (Sky.snow, true) => (const Color(0xFF1D2738), const Color(0xFF5B6B83)),
    (Sky.storm, _) => (const Color(0xFF161226), const Color(0xFF4A3F63)),
  };

  @override
  State<SkyView> createState() => _SkyViewState();
}

class _SkyViewState extends State<SkyView> with SingleTickerProviderStateMixin {
  // One round takes a minute, and everything in it ends where it began.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(minutes: 1));

  void _run() {
    final go = widget.moving && !MediaQuery.disableAnimationsOf(context);
    if (go == _c.isAnimating) return;
    go ? _c.repeat() : _c.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(SkyView old) {
    super.didUpdateWidget(old);
    _run();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size.infinite, painter: _SkyPainter(widget.sky, widget.night, _c)),
  );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.sky, this.night, this.t) : super(repaint: t);
  final Sky sky;
  final bool night;
  final Animation<double> t;

  static double _rnd(int i, int k) {
    final v = math.sin(i * 127.1 + k * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas c, Size s) {
    final box = Offset.zero & s, v = t.value;
    final (top, low) = SkyView.colours(sky, night);
    c
      ..save()
      ..clipRect(box)
      ..drawRect(box, Paint()..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, [top, low]));
    if (night && sky != Sky.rain && sky != Sky.storm && sky != Sky.fog) _stars(c, s, v);
    if (sky == Sky.clear || sky == Sky.partly) _light(c, s, v);
    switch (sky) {
      case Sky.clear:
        break;
      case Sky.partly:
        _clouds(c, s, v, 4, .30, .9);
      case Sky.cloud:
        _clouds(c, s, v, 9, .10, .8);
      case Sky.fog:
        _clouds(c, s, v, 5, .04, .35);
        _fog(c, s, v);
      case Sky.rain:
        _clouds(c, s, v, 8, .02, .72);
        _rain(c, s, v, 120);
      case Sky.snow:
        _clouds(c, s, v, 7, .02, .6);
        _snow(c, s, v);
      case Sky.storm:
        _clouds(c, s, v, 9, .02, .7);
        _bolt(c, s, v);
        _rain(c, s, v, 160);
    }
    c.restore();
  }

  void _stars(Canvas c, Size s, double v) {
    for (var i = 0; i < 70; i++) {
      final wink = .55 + .45 * math.sin((v * (4 + i % 7) + _rnd(i, 3)) * 2 * math.pi);
      c.drawCircle(
        Offset(_rnd(i, 1) * s.width, _rnd(i, 2) * s.height * .85),
        .6 + _rnd(i, 4) * 1.1,
        Paint()..color = Color.fromRGBO(255, 255, 255, wink * .85),
      );
    }
  }

  void _light(Canvas c, Size s, double v) {
    final r = math.min(s.width, s.height) * .13, at = Offset(s.width * .78, s.height * .30);
    if (night) {
      // A crescent: one disc with another taken out of it.
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: at, radius: r)),
        Path()..addOval(Rect.fromCircle(center: at + Offset(-r * .45, -r * .2), radius: r * .92)),
      );
      c
        ..drawCircle(at, r * 2.6, _glow(at, r * 2.6, const Color(0x40CFDBFF)))
        ..drawPath(moon, Paint()..color = const Color(0xFFF6F2DC));
      return;
    }
    final beat = 1 + .05 * math.sin(v * 12 * math.pi);
    c
      ..drawCircle(at, r * 4 * beat, _glow(at, r * 4 * beat, const Color(0x99FFE59A)))
      ..drawCircle(at, r, Paint()..color = const Color(0xFFFFE27A));
  }

  Paint _glow(Offset at, double r, Color k) =>
      Paint()..shader = ui.Gradient.radial(at, r, [k, k.withValues(alpha: 0)]);

  void _clouds(Canvas c, Size s, double v, int n, double from, double strength) {
    for (var i = 0; i < n; i++) {
      final deep = _rnd(i, 7), w = s.width * (.42 + .45 * deep);
      // Whole rounds, so that the end meets the beginning.
      final span = s.width + w * 2, x = (_rnd(i, 5) + v * (1 + i % 2)) % 1 * span - w;
      final y = s.height * (from + .42 * _rnd(i, 6));
      final shade = night
          ? Color.lerp(const Color(0xFF2A3245), const Color(0xFF59647D), deep)!
          : Color.lerp(const Color(0xFFB9C5D0), const Color(0xFFFFFFFF), deep)!;
      final p = Paint()
        ..color = shade.withValues(alpha: strength * (.45 + .5 * deep))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .035);
      final cloud = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - w * .46, y - w * .04, w * .92, w * .17),
            Radius.circular(w * .085),
          ),
        );
      for (final (dx, dy, r) in const [(-.24, -.02, .13), (-.04, -.10, .19), (.18, -.04, .15)]) {
        cloud.addOval(Rect.fromCircle(center: Offset(x + dx * w, y + dy * w), radius: r * w));
      }
      c.drawPath(cloud, p);
    }
  }

  void _fog(Canvas c, Size s, double v) {
    for (var i = 0; i < 7; i++) {
      final y = s.height * (.18 + i * .13), sway = math.sin((v * (1 + i % 3) + i * .37) * 2 * math.pi);
      final r = Rect.fromCenter(
        center: Offset(s.width * (.5 + .16 * sway), y),
        width: s.width * 1.5,
        height: s.height * .13,
      );
      c.drawOval(
        r,
        Paint()
          ..color = Color.fromRGBO(235, 238, 236, night ? .10 : .30)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.height * .04),
      );
    }
  }

  void _rain(Canvas c, Size s, double v, int n) {
    for (var i = 0; i < n; i++) {
      final deep = _rnd(i, 1), rounds = 70 + (deep * 40).round(), long = 9 + 15 * deep;
      final f = (_rnd(i, 2) + v * rounds) % 1;
      final at = Offset(_rnd(i, 3) * (s.width + 40) - f * 26, f * (s.height + 40) - 30);
      c.drawLine(
        at,
        at + Offset(-long * .16, long),
        Paint()
          ..color = Color.fromRGBO(205, 226, 242, .18 + .38 * deep)
          ..strokeWidth = .8 + deep
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _snow(Canvas c, Size s, double v) {
    for (var i = 0; i < 90; i++) {
      final deep = _rnd(i, 1), f = (_rnd(i, 2) + v * (5 + (deep * 6).round())) % 1;
      final sway = math.sin((v * 9 + _rnd(i, 4)) * 2 * math.pi) * 9;
      c.drawCircle(
        Offset(_rnd(i, 3) * s.width + sway, f * (s.height + 16) - 8),
        1 + 2.2 * deep,
        Paint()..color = Color.fromRGBO(255, 255, 255, .45 + .5 * deep),
      );
    }
  }

  /// Lightning three times a minute. Two short flashes, never faster, so it is
  /// safe to look at.
  void _bolt(Canvas c, Size s, double v) {
    final f = (v * 3) % 1, still = !t.isAnimating;
    final light = still ? .5 : (f < .012 ? 1 - f / .012 : 0.0);
    if (light <= 0) return;
    final k = (v * 3).floor(), x = s.width * (.25 + .5 * _rnd(k, 8));
    final bolt = Path()..moveTo(x, s.height * .22);
    var at = Offset(x, s.height * .22);
    for (var i = 0; i < 6; i++) {
      at += Offset((_rnd(k * 9 + i, 9) - .5) * s.width * .16, s.height * .10);
      bolt.lineTo(at.dx, at.dy);
    }
    c
      ..drawRect(Offset.zero & s, Paint()..color = Color.fromRGBO(190, 180, 255, .14 * light))
      ..drawPath(
        bolt,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeJoin = StrokeJoin.bevel
          ..color = Color.fromRGBO(240, 236, 255, light),
      );
  }

  @override
  bool shouldRepaint(_SkyPainter o) => o.sky != sky || o.night != night;
}
