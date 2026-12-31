import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'lens_strip.dart';

/// Changes to a photo. The original file is never touched, so every one of
/// them can be taken back later.
@immutable
class Edit {
  const Edit({
    this.light = 0,
    this.contrast = 0,
    this.colour = 0,
    this.warmth = 0,
    this.fade = 0,
    this.edge = 0,
    this.strength = 1,
    this.turn = 0,
    this.flip = false,
    this.tilt = 0,
    this.crop = const Rect.fromLTWH(0, 0, 1, 1),
  });

  factory Edit.fromJson(Object? json) {
    if (json is! Map) return none;
    double n(String k, [double or = 0]) => (json[k] as num?)?.toDouble() ?? or;
    final c = json['crop'];
    return Edit(
      light: n('light'),
      contrast: n('contrast'),
      colour: n('colour'),
      warmth: n('warmth'),
      fade: n('fade'),
      edge: n('edge'),
      strength: n('strength', 1),
      turn: n('turn').toInt(),
      flip: json['flip'] == true,
      tilt: n('tilt'),
      crop: c is List && c.length == 4
          ? Rect.fromLTRB(
              (c[0] as num).toDouble(),
              (c[1] as num).toDouble(),
              (c[2] as num).toDouble(),
              (c[3] as num).toDouble(),
            )
          : const Rect.fromLTWH(0, 0, 1, 1),
    );
  }

  static const none = Edit();

  /// From -1 to 1, 0 is unchanged.
  final double light, contrast, colour, warmth;

  /// From 0 to 1.
  final double fade, edge, strength;

  /// Quarter turns to the right, then a mirror, then [tilt] in radians, then
  /// the [crop] as shares of the turned picture.
  final int turn;
  final bool flip;
  final double tilt;
  final Rect crop;

  Edit copy({
    double? light,
    double? contrast,
    double? colour,
    double? warmth,
    double? fade,
    double? edge,
    double? strength,
    int? turn,
    bool? flip,
    double? tilt,
    Rect? crop,
  }) => Edit(
    light: light ?? this.light,
    contrast: contrast ?? this.contrast,
    colour: colour ?? this.colour,
    warmth: warmth ?? this.warmth,
    fade: fade ?? this.fade,
    edge: edge ?? this.edge,
    strength: strength ?? this.strength,
    turn: turn ?? this.turn,
    flip: flip ?? this.flip,
    tilt: tilt ?? this.tilt,
    crop: crop ?? this.crop,
  );

  bool get sameShape => turn == 0 && !flip && tilt == 0 && crop == const Rect.fromLTWH(0, 0, 1, 1);
  bool get sameTone =>
      light == 0 && contrast == 0 && colour == 0 && warmth == 0 && fade == 0 && edge == 0 && strength == 1;
  bool get plain => sameShape && sameTone;

  Map<String, Object?> toJson() => {
    if (light != 0) 'light': light,
    if (contrast != 0) 'contrast': contrast,
    if (colour != 0) 'colour': colour,
    if (warmth != 0) 'warmth': warmth,
    if (fade != 0) 'fade': fade,
    if (edge != 0) 'edge': edge,
    if (strength != 1) 'strength': strength,
    if (turn != 0) 'turn': turn,
    if (flip) 'flip': true,
    if (tilt != 0) 'tilt': tilt,
    if (crop != const Rect.fromLTWH(0, 0, 1, 1)) 'crop': [crop.left, crop.top, crop.right, crop.bottom],
  };

  @override
  bool operator ==(Object other) => other is Edit && '${other.toJson()}' == '${toJson()}';
  @override
  int get hashCode => '${toJson()}'.hashCode;

  /// All tones in one step.
  List<double> get matrix {
    const r = .2126, g = .7152, b = .0722;
    final s = 1 + colour * (colour > 0 ? .9 : 1);
    final gain = 1 + light * .55, k = 1 + contrast * .6;
    final lift = fade * .16, keep = 1 - fade * .28;
    List<double> row(double a, double c, double d, double warm) {
      final m = gain * k * keep * (1 + warm);
      return [a * m, c * m, d * m, 0, ((.5 - .5 * k) * keep + lift) * 255];
    }

    return [
      ...row(r + (1 - r) * s, g - g * s, b - b * s, warmth * .16),
      ...row(r - r * s, g + (1 - g) * s, b - b * s, warmth * .02),
      ...row(r - r * s, g - g * s, b + (1 - b) * s, -warmth * .20),
      0, 0, 0, 1, 0, //
    ];
  }
}

/// The picture turned, mirrored, straightened and cropped. No colours change.
Future<ui.Image> reshape(ui.Image src, Edit e) async {
  if (e.sameShape) return src;
  final odd = e.turn.isOdd;
  final w = (odd ? src.height : src.width).toDouble(), h = (odd ? src.width : src.height).toDouble();
  final wide = math.max(1, (w * e.crop.width).round()), tall = math.max(1, (h * e.crop.height).round());
  final rec = ui.PictureRecorder(), c = Canvas(rec);
  c
    ..translate(-w * e.crop.left, -h * e.crop.top)
    ..translate(w / 2, h / 2)
    ..rotate(e.tilt)
    ..scale(tiltScale(e.tilt, w / h));
  if (e.flip) c.scale(-1, 1);
  c
    ..rotate(e.turn * math.pi / 2)
    ..drawImage(src, Offset(-src.width / 2, -src.height / 2), Paint()..filterQuality = FilterQuality.medium);
  final pic = rec.endRecording();
  final image = await pic.toImage(wide, tall);
  pic.dispose();
  return image;
}

/// How much larger a tilted picture has to be to leave no empty corner.
double tiltScale(double tilt, double aspect) {
  final t = tilt.abs();
  return math.cos(t) + math.sin(t) * math.max(aspect, 1 / aspect);
}

Paint edgePaint(double edge, Rect box) => Paint()
  ..shader = ui.Gradient.radial(
    box.center,
    box.longestSide * .68,
    [const Color(0x00000000), const Color(0x00000000), Color.fromRGBO(0, 0, 0, .78 * edge)],
    const [0, .42, 1],
  );

/// Everything applied to a still picture, for saving.
Future<ui.Image> develop(ui.Image src, Lens lens, Inks inks, Edit e) async {
  final shaped = await reshape(src, e);
  if (lens == Lens.none && e.sameTone) return shaped;
  final printed = lens == Lens.none ? shaped : await lens.apply(shaped, inks);
  final box = Rect.fromLTWH(0, 0, shaped.width.toDouble(), shaped.height.toDouble());
  final rec = ui.PictureRecorder(), c = Canvas(rec);
  c.saveLayer(box, Paint()..colorFilter = ColorFilter.matrix(e.matrix));
  c.drawImage(shaped, Offset.zero, Paint());
  if (!identical(printed, shaped)) {
    c.drawImage(printed, Offset.zero, Paint()..color = Color.fromRGBO(0, 0, 0, e.strength));
  }
  c.restore();
  if (e.edge > 0) c.drawRect(box, edgePaint(e.edge, box));
  final pic = rec.endRecording(), out = await pic.toImage(shaped.width, shaped.height);
  pic.dispose();
  if (!identical(printed, shaped)) printed.dispose();
  if (!identical(shaped, src)) shaped.dispose();
  return out;
}

/// The same tones, live, on any widget. The shape has to be applied before.
class Developed extends StatelessWidget {
  const Developed(this.lens, this.inks, this.edit, {super.key, required this.child});
  final Lens lens;
  final Inks inks;
  final Edit edit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget w = child;
    if (lens != Lens.none && edit.strength > 0) {
      final printed = Filtered(lens, inks, child: child);
      w = edit.strength >= 1
          ? printed
          : Stack(
              fit: StackFit.passthrough,
              children: [
                child,
                Opacity(opacity: edit.strength, child: printed),
              ],
            );
    }
    if (!edit.copy(strength: 1, edge: 0).sameTone) {
      w = ColorFiltered(colorFilter: ColorFilter.matrix(edit.matrix), child: w);
    }
    return edit.edge > 0 ? CustomPaint(foregroundPainter: _EdgePainter(edit.edge), child: w) : w;
  }
}

class _EdgePainter extends CustomPainter {
  _EdgePainter(this.edge);
  final double edge;
  @override
  void paint(Canvas c, Size s) => c.drawRect(Offset.zero & s, edgePaint(edge, Offset.zero & s));
  @override
  bool shouldRepaint(_EdgePainter o) => o.edge != edge;
}
