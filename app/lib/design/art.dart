import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// Two colours for the photo filters. The user picks a pair in Settings.
class Inks {
  const Inks(this.name, this.a, this.b);
  final String name;
  final Color a, b;

  static const all = [
    Inks('Dockside', Hue.flare, Hue.tide),
    Inks('Late show', Hue.amber, Hue.dusk),
    Inks('Taxi', Hue.brass, Hue.flare),
    Inks('Canopy', Hue.leaf, Hue.tide),
    Inks('Newsprint', Hue.paper, Hue.mute),
  ];
}

/// The photo filter program, loaded once at launch. Pictures stay plain if a
/// phone cannot compile it.
abstract final class Shaders {
  static ui.FragmentProgram? lens;

  static Future<void> load() async {
    try {
      lens = await ui.FragmentProgram.fromAsset('shaders/lens.frag');
    } on Object catch (e) {
      debugPrint('Shaders unavailable, filters are off: $e');
    }
  }
}

/// The clock behind moving drawings, in seconds. It can stop and start as often
/// as the motion setting changes, and carries on where it was.
class ArtClock extends ValueNotifier<double> {
  ArtClock(TickerProvider vsync, {double start = 0}) : super(start) {
    // These drawings move slowly, so 30 updates a second look the same as 120.
    _ticker = vsync.createTicker((d) {
      final t = _base + d.inMicroseconds / 1e6;
      if (t - value >= 1 / 30) value = t;
    });
  }
  late final Ticker _ticker;
  double _base = 0;

  set running(bool on) {
    if (on == _ticker.isActive) return;
    if (on) {
      _base = value;
      unawaited(_ticker.start());
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// The camera and photo filters.
enum Lens {
  none('Plain', 0),
  golden('Golden', 7),
  fog('Fog', 8),
  noir('Noir', 6),
  neon('Neon', 9),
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
