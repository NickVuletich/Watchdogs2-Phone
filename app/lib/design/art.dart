import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// A pair of printing inks. The user picks one in Settings.
class Inks {
  const Inks(this.name, this.a, this.b);
  final String name;
  final Color a, b;

  static const all = [
    Inks('Dockside', Hue.flare, Hue.tide),
    Inks('Late show', Hue.rose, Hue.dusk),
    Inks('Taxi', Hue.brass, Hue.flare),
    Inks('Canopy', Hue.leaf, Hue.tide),
    Inks('Newsprint', Hue.paper, Hue.mute),
  ];
}

const sceneNames = ['Fog', 'Skyline', 'Signal', 'Tide', 'Blocks', 'Ridge'];

/// Shader programs, loaded once at launch. Art falls back to flat colour
/// if a phone cannot compile them.
abstract final class Shaders {
  static ui.FragmentProgram? poster, lens;

  static Future<void> load() async {
    try {
      poster = await ui.FragmentProgram.fromAsset('shaders/poster.frag');
      lens = await ui.FragmentProgram.fromAsset('shaders/lens.frag');
    } on Object catch (e) {
      debugPrint('Shaders unavailable, using flat art: $e');
    }
  }
}

/// Original two-ink artwork, drawn from a [seed].
class Poster extends StatefulWidget {
  const Poster({
    super.key,
    required this.seed,
    this.inks = const Inks('', Hue.flare, Hue.tide),
    this.scene,
    this.cell = 5,
    this.shade = 0,
    this.animate = false,
    this.child,
  });
  final int seed;
  final Inks inks;
  final int? scene;
  final double cell, shade;
  final bool animate;
  final Widget? child;

  @override
  State<Poster> createState() => _PosterState();
}

class _PosterState extends State<Poster> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  Ticker? _ticker;
  final _shader = Shaders.poster?.fragmentShader();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(Poster old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.animate && _shader != null) {
      // Artwork moves slowly, so 30 updates a second look the same as 120.
      final base = _time.value;
      _ticker ??= createTicker((d) {
        final t = base + d.inMilliseconds / 1000;
        if (t - _time.value >= 1 / 30) _time.value = t;
      })..start();
    } else {
      _ticker?.dispose();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _shader?.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _PosterPainter(_shader, _time, widget),
      child: widget.child ?? const SizedBox.expand(),
    ),
  );
}

class _PosterPainter extends CustomPainter {
  _PosterPainter(this.shader, this.time, this.w) : super(repaint: time);
  final ui.FragmentShader? shader;
  final ValueNotifier<double> time;
  final Poster w;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s = shader;
    if (s == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Color.lerp(Hue.ink, w.inks.a, .25)!);
      return;
    }
    final scene = w.scene ?? w.seed % 6;
    var i = 0;
    void f(double v) => s.setFloat(i++, v);
    void c(Color v) {
      f(v.r);
      f(v.g);
      f(v.b);
    }

    f(size.width);
    f(size.height);
    f(time.value + w.seed * 3.0);
    f(w.cell);
    f(scene.toDouble());
    f((w.seed % 97).toDouble());
    f(w.shade);
    c(Hue.ink);
    c(w.inks.a);
    c(w.inks.b);
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(_PosterPainter o) =>
      o.w.seed != w.seed ||
      o.w.scene != w.scene ||
      o.w.inks != w.inks ||
      o.w.shade != w.shade ||
      o.w.cell != w.cell;
}

/// The camera and photo filters.
enum Lens {
  none('Plain', 0),
  halftone('Halftone', 1),
  xerox('Xerox', 2),
  duotone('Duotone', 3),
  misprint('Misprint', 4),
  blueprint('Blueprint', 5);

  const Lens(this.label, this.mode);
  final String label;
  final int mode;

  /// Shader set up for a picture [width] pixels wide. Null for [none].
  ui.FragmentShader? shader(Inks inks, double width) {
    final p = Shaders.lens;
    if (this == none || p == null) return null;
    final s = p.fragmentShader();
    s
      ..setFloat(2, width / 72)
      ..setFloat(3, mode.toDouble())
      ..setFloat(4, inks.a.r)
      ..setFloat(5, inks.a.g)
      ..setFloat(6, inks.a.b)
      ..setFloat(7, inks.b.r)
      ..setFloat(8, inks.b.g)
      ..setFloat(9, inks.b.b);
    return s;
  }

  /// Applies the filter to a still picture.
  Future<ui.Image> apply(ui.Image src, Inks inks) async {
    final size = Size(src.width.toDouble(), src.height.toDouble());
    final s = shader(inks, size.width);
    if (s == null) return src;
    s
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setImageSampler(0, src);
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(Offset.zero & size, Paint()..shader = s);
    final pic = rec.endRecording();
    final out = await pic.toImage(src.width, src.height);
    pic.dispose();
    s.dispose();
    return out;
  }
}
