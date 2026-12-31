import 'package:material_ui/material_ui.dart';

import 'look.dart';
import 'tokens.dart';

/// The original artwork, made by tools/render. docs/ASSET_INVENTORY.md lists
/// every file.
abstract final class Art {
  static AssetImage person(String id) => AssetImage('assets/art/people/$id.webp');
  static AssetImage place(String id) => AssetImage('assets/art/places/$id.webp');
  static AssetImage job(String id) => AssetImage('assets/art/jobs/$id.webp');
  static AssetImage cover(String id) => AssetImage('assets/art/covers/$id.webp');

  /// A screen of an app, for App Shop and Guide. [n] is 1 or 2,
  /// and 3 for `ops` and `settings`.
  static AssetImage screen(String app, int n) => AssetImage('assets/art/screens/${app}_$n.webp');
  static AssetImage guide(String id) => AssetImage('assets/art/guide/$id.webp');

  /// A vehicle seen from [angle]: 0 is from behind, 90 from the side with the
  /// nose to the right, 180 from the front. Every ten degrees.
  static AssetImage car(String id, [int angle = 130]) =>
      AssetImage('assets/art/cars/${id}_${angle.toString().padLeft(3, '0')}.webp');

  static const withFace = {
    'pica', 'kern', 'moth', 'gutter', 'meridian', 'baytide', 'overcast', //
    'odile', 'benno', 'suri', 'halvard', 'nettie', 'corvin', 'imke', 'tobiah', 'pilar', 'jasper',
    'wilhelmina', 'ravi', 'you', 'anselm', 'tomas', 'nadia', 'mira',
  };
}

/// A picture that fills its box and is only decoded as large as it is shown.
class Pic extends StatelessWidget {
  const Pic(this.image, {super.key, this.align = Alignment.center, this.fit = BoxFit.cover, this.label});
  final ImageProvider image;
  final Alignment align;
  final BoxFit fit;
  final String? label;

  @override
  Widget build(BuildContext context) => Image(
    image: image,
    fit: fit,
    alignment: align,
    width: double.infinity,
    height: double.infinity,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
    semanticLabel: label,
    excludeFromSemantics: label == null,
  );
}

/// Outline of a portrait.
enum Frame { round, square, diamond, card }

/// Someone's face on their colour. People without a portrait, such as the
/// user's own contacts, get a pattern made from their name.
class Portrait extends StatelessWidget {
  const Portrait(
    this.name,
    this.color, {
    super.key,
    this.id,
    this.size = 48,
    this.frame = Frame.round,
    this.photo,
  });
  final String name;
  final String? id;
  final Color color;
  final double size;
  final Frame frame;
  final ImageProvider? photo;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), face = id != null && Art.withFace.contains(id);
    final shape = switch (frame) {
      Frame.round => const CircleBorder(),
      Frame.square => RoundedRectangleBorder(borderRadius: BorderRadius.circular(size * .22)),
      Frame.diamond => BeveledRectangleBorder(borderRadius: BorderRadius.circular(size / 2)),
      Frame.card => RoundedRectangleBorder(borderRadius: BorderRadius.circular(l.radius)),
    };
    // A diamond shows only the middle, so the head has to be smaller.
    final inset = frame == Frame.diamond ? size * .12 : 0.0;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: ShapeDecoration(color: color, shape: shape),
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: shape),
            child: photo != null
                ? Image(
                    image: photo!,
                    fit: BoxFit.cover,
                    width: size,
                    height: size,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => ColoredBox(color: color),
                  )
                : face
                ? Padding(
                    padding: EdgeInsets.fromLTRB(inset, inset * 1.3, inset, 0),
                    child: Pic(Art.person(id!), align: Alignment.bottomCenter),
                  )
                : CustomPaint(
                    painter: _NamePattern(name, color),
                    child: Center(
                      child: Text(
                        initials(name),
                        textScaler: TextScaler.noScaling,
                        style: Type.display(size * .36, Look.on(color)),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// "Ada Lovelace" becomes "AL".
String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return [parts.first, if (parts.length > 1) parts.last].map((p) => p.characters.first.toUpperCase()).join();
}

/// Rows of dots whose sizes come from the letters of the name.
class _NamePattern extends CustomPainter {
  _NamePattern(this.name, this.color);
  final String name;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    var h = 17;
    for (final c in name.codeUnits) {
      h = (h * 31 + c) & 0x3fffffff;
    }
    final p = Paint()..color = (Look.on(color) == Hue.ink ? Hue.ink : Hue.paper).withValues(alpha: .17);
    const n = 6;
    final s = size.width / n;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final v = ((h >> ((x * 5 + y * 3) % 23)) & 7) / 7;
        canvas.drawCircle(Offset((x + .5) * s, (y + .5) * s), s * (.10 + .40 * v), p);
      }
    }
  }

  @override
  bool shouldRepaint(_NamePattern o) => o.name != name || o.color != color;
}

/// Fades the foot of a picture into [color], so text on it can be read.
class Fade extends StatelessWidget {
  const Fade({super.key, required this.color, this.from = .4, this.strength = .92, this.up = false});
  final Color color;
  final double from, strength;

  /// Darkens the top instead.
  final bool up;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: up ? Alignment.bottomCenter : Alignment.topCenter,
          end: up ? Alignment.topCenter : Alignment.bottomCenter,
          stops: [from, 1],
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: strength),
          ],
        ),
      ),
      child: const SizedBox.expand(),
    ),
  );
}
