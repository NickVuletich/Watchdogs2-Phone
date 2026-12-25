import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/audio.dart';
import '../../core/services/shelf.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';

const _albums = {'Marine Layer': 'marine_layer', 'Wet Ink': 'wet_ink', 'Screenburn': 'screenburn'};
const _artists = {'Overcast Radio': 'overcast_radio', 'The Gutters': 'the_gutters', 'm0th': 'm0th'};

/// The colour a page takes from what is playing or open.
const _tints = {
  'Marine Layer': Color(0xFFD9572F),
  'Wet Ink': Color(0xFFB3102F),
  'Screenburn': Color(0xFF4B2BD0),
};

int _seed(String s) {
  var h = 17;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

Color tintOf(Track? t) => t == null
    ? const Color(0xFF8C1848)
    : (t.bundled ? _tints[t.album] : null) ??
          HSLColor.fromAHSL(1, (_seed(t.album + t.artist) % 360).toDouble(), .62, .4).toColor();

/// The sleeve of a track: its album's, the one inside the audio file, or one
/// printed from its name.
class Sleeve extends ConsumerWidget {
  const Sleeve(this.t, {super.key, this.radius = 6});
  final Track t;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = _Printed(t.album.isEmpty ? t.title : t.album, t.artist, tintOf(t));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: switch (t) {
        Track(bundled: true) when _albums[t.album] != null => Pic(Art.cover(_albums[t.album]!)),
        Track(:final cover?) => Image.file(
          File(cover),
          fit: BoxFit.cover,
          cacheWidth: 1000,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => own,
        ),
        // The sleeve fades in over the printed one once it has been read.
        Track(:final shelf?) => Stack(
          fit: StackFit.expand,
          children: [
            own,
            if (ref.watch(shelfCoverProvider(shelf)).value case final bytes?)
              Image.memory(bytes, fit: BoxFit.cover, cacheWidth: 600, gaplessPlayback: true),
          ],
        ),
        _ => own,
      },
    );
  }
}

/// The artist, or their sleeve when there is no picture of them.
class ArtistFace extends StatelessWidget {
  const ArtistFace(this.t, {super.key, this.size = 92});
  final Track t;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipOval(
      child: t.bundled && _artists[t.artist] != null
          ? Pic(Art.cover(_artists[t.artist]!))
          : Sleeve(t, radius: 0),
    ),
  );
}

/// Up to four sleeves as one.
class Mosaic extends StatelessWidget {
  const Mosaic(this.tracks, {super.key, this.radius = 8});
  final List<Track> tracks;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), seen = <String>{};
    final four = [
      for (final t in tracks)
        if (seen.add(t.album.isEmpty ? t.id : t.album)) t,
    ].take(4).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: four.isEmpty
          ? ColoredBox(
              color: l.raised,
              child: Center(child: Icon(Icons.queue_music_sharp, color: l.mute)),
            )
          : four.length < 4
          ? Row(children: [for (final t in four) Expanded(child: Sleeve(t, radius: 0))])
          : Column(
              children: [
                for (final row in [four.sublist(0, 2), four.sublist(2)])
                  Expanded(
                    child: Row(children: [for (final t in row) Expanded(child: Sleeve(t, radius: 0))]),
                  ),
              ],
            ),
    );
  }
}

/// A sleeve for music that came without one: rings, bars or dots in the
/// colour of the album, with its name on it.
class _Printed extends StatelessWidget {
  const _Printed(this.name, this.by, this.color);
  final String name, by;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final s = box.biggest.shortestSide;
      return CustomPaint(
        painter: _PrintPainter(_seed(name + by), color),
        child: s < 90
            ? const SizedBox.expand()
            : Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.all(s * .07),
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: 'Archivo',
                      fontVariations: const [FontVariation('wdth', 68), FontVariation('wght', 860)],
                      fontSize: s * .13,
                      height: .95,
                      color: Hue.paper,
                    ),
                  ),
                ),
              ),
      );
    },
  );
}

class _PrintPainter extends CustomPainter {
  _PrintPainter(this.seed, this.color);
  final int seed;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final hsl = HSLColor.fromColor(color);
    final light = hsl.withHue((hsl.hue + 38) % 360).withLightness(.66).toColor();
    c
      ..save()
      ..clipRect(Offset.zero & s)
      ..drawRect(Offset.zero & s, Paint()..color = hsl.withLightness(.26).toColor());
    final w = s.width, p = Paint()..color = light;
    switch (seed % 3) {
      case 0:
        final m = Offset(w * (.35 + (seed >> 3) % 30 / 100), w * .4);
        for (var i = 1; i < 9; i++) {
          c.drawCircle(
            m,
            w * .075 * i,
            Paint()
              ..color = i.isOdd ? light : color
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * (.012 + ((seed >> i) & 3) * .009),
          );
        }
        c.drawCircle(m, w * .035, p);
      case 1:
        for (var i = 0; i < 12; i++) {
          final h = w * (.12 + ((seed >> i) & 7) / 7 * .5);
          c.drawRect(
            Rect.fromLTWH(w * (.06 + i * .075), w * .4 - h / 2, w * .042, h),
            Paint()..color = i % 4 == 0 ? light : color,
          );
        }
      default:
        const n = 11;
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            final d = (Offset(x + .5, y + .5) - Offset(n * .62, n * .36)).distance / n;
            final r = w / n * .56 * (1 - d * 1.25).clamp(.08, 1);
            c.drawCircle(
              Offset((x + .5 + (y.isOdd ? .5 : 0)) * w / n, (y + .5) * w / n),
              r,
              d < .28 ? p : (Paint()..color = color),
            );
          }
        }
    }
    c
      ..drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.center,
            end: Alignment.bottomCenter,
            colors: [Hue.ink.withValues(alpha: 0), Hue.ink.withValues(alpha: .6)],
          ).createShader(Offset.zero & s),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PrintPainter o) => o.seed != seed || o.color != color;
}

/// Three bars that show how loud the track is right now.
class Beat extends StatelessWidget {
  const Beat(this.t, this.at, this.color, {super.key});
  final Track t;
  final Duration at;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(18, 18), painter: _BeatPainter(t.wave, at, t.length, color));
}

class _BeatPainter extends CustomPainter {
  _BeatPainter(this.wave, this.at, this.all, this.color);
  final List<int>? wave;
  final Duration at;
  final Duration? all;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final w = wave, ms = all?.inMilliseconds ?? 0;
    for (var i = 0; i < 3; i++) {
      final v = w == null || ms == 0
          ? const [.6, 1.0, .45][i]
          : w[((at.inMilliseconds / ms * w.length).floor() + i).clamp(0, w.length - 1)] / 99;
      final h = math.max(4.0, v * s.height);
      c.drawRRect(
        RRect.fromLTRBR(i * 7.0, s.height - h, i * 7.0 + 4, s.height, const Radius.circular(1.5)),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_BeatPainter o) => o.at != at || o.wave != wave;
}
