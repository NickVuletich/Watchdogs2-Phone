import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../design/art.dart';

enum Move {
  still('Still', Icons.crop_free_sharp),
  closer('Closer', Icons.zoom_in_sharp),
  away('Away', Icons.zoom_out_sharp),
  left('Left', Icons.arrow_back_sharp),
  right('Right', Icons.arrow_forward_sharp),
  up('Up', Icons.arrow_upward_sharp);

  const Move(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum Join {
  cut('Hard cut', 0),
  fade('Fade', .6),
  push('Push', .45),
  dots('Dots', .7);

  const Join(this.label, this.seconds);
  final String label;
  final double seconds;
}

enum Shape {
  tall('Tall', 1080, 1920),
  square('Square', 1080, 1080),
  wide('Wide', 1920, 1080);

  const Shape(this.label, this.width, this.height);
  final String label;
  final int width, height;
  double get aspect => width / height;
}

@immutable
class Shot {
  const Shot(this.photo, {this.seconds = 2.5, this.move = Move.closer, this.words = ''});
  Shot.of(Map<String, Object?> j)
    : this(
        j['photo']! as String,
        seconds: (j['seconds'] as num?)?.toDouble() ?? 2.5,
        move: Move.values.asNameMap()[j['move']] ?? Move.still,
        words: j['words'] as String? ?? '',
      );
  final String photo, words;
  final double seconds;
  final Move move;

  Shot copy({double? seconds, Move? move, String? words}) =>
      Shot(photo, seconds: seconds ?? this.seconds, move: move ?? this.move, words: words ?? this.words);

  Map<String, Object?> toJson() => {'photo': photo, 'seconds': seconds, 'move': move.name, 'words': words};
}

/// Everything a film is made of. The video can always be made again from it.
@immutable
class Film {
  const Film({
    required this.id,
    required this.at,
    required this.title,
    required this.shots,
    this.shape = Shape.tall,
    this.join = Join.fade,
    this.lens = Lens.none,
    this.music,
    this.credit = '',
    this.made = false,
  });

  factory Film.of(String id, Map<String, Object?> j) => Film(
    id: id,
    at: DateTime.fromMillisecondsSinceEpoch((j['at'] as num? ?? 0).toInt()),
    title: j['title'] as String? ?? '',
    shots: [for (final s in j['shots'] as List? ?? const []) Shot.of((s as Map).cast())],
    shape: Shape.values.asNameMap()[j['shape']] ?? Shape.tall,
    join: Join.values.asNameMap()[j['join']] ?? Join.fade,
    lens: Lens.values.asNameMap()[j['lens']] ?? Lens.none,
    music: j['music'] as String?,
    credit: j['credit'] as String? ?? '',
    made: j['made'] == true,
  );

  final String id, title, credit;
  final DateTime at;
  final List<Shot> shots;
  final Shape shape;
  final Join join;
  final Lens lens;

  /// A track of the app, by its id.
  final String? music;

  /// The video file is there and shows what the plan says.
  final bool made;

  Film copy({
    String? title,
    List<Shot>? shots,
    Shape? shape,
    Join? join,
    Lens? lens,
    String? Function()? music,
    String? credit,
    bool made = false,
  }) => Film(
    id: id,
    at: at,
    title: title ?? this.title,
    shots: shots ?? this.shots,
    shape: shape ?? this.shape,
    join: join ?? this.join,
    lens: lens ?? this.lens,
    music: music == null ? this.music : music(),
    credit: credit ?? this.credit,
    made: made,
  );

  Map<String, Object?> toJson() => {
    'at': at.millisecondsSinceEpoch,
    'title': title,
    'shots': [for (final s in shots) s.toJson()],
    'shape': shape.name,
    'join': join.name,
    'lens': lens.name,
    'music': music,
    'credit': credit,
    'made': made,
  };

  static const creditTime = 2.0;

  /// How long two shots share the screen. Never more than half of the shorter.
  double _shared(int i) => i <= 0 || i >= shots.length
      ? 0
      : math.min(join.seconds, math.min(shots[i - 1].seconds, shots[i].seconds) / 2);

  double startOf(int shot) {
    var t = 0.0;
    for (var i = 0; i < shot; i++) {
      t += shots[i].seconds - _shared(i + 1);
    }
    return t;
  }

  double get picturesTime => shots.isEmpty ? 0 : startOf(shots.length - 1) + shots.last.seconds;
  double get seconds => picturesTime + (credit.isEmpty ? 0 : creditTime);

  int shotAt(double t) {
    for (var i = shots.length - 1; i > 0; i--) {
      if (t >= startOf(i)) return i;
    }
    return 0;
  }

  /// What is on the screen at [t]: the shot, how far it is, and how much of it
  /// has come in over the one before.
  List<({int shot, double done, double inside})> on(double t) {
    final i = shotAt(t);
    ({int shot, double done, double inside}) of(int i) {
      final s = startOf(i), over = _shared(i);
      return (
        shot: i,
        done: ((t - s) / shots[i].seconds).clamp(0.0, 1.0),
        inside: over == 0 ? 1.0 : ((t - s) / over).clamp(0.0, 1.0),
      );
    }

    final now = of(i);
    return [if (now.inside < 1 && i > 0) of(i - 1), now];
  }
}

/// A way to cut, for people who would rather not think about it.
class Style {
  const Style(this.label, this.about, this.join, this.lens, this.music, this.seconds, this.moves);
  final String label, about, music;
  final Join join;
  final Lens lens;
  final double seconds;
  final List<Move> moves;

  Film on(Film f) => f.copy(
    join: join,
    lens: lens,
    music: () => music,
    shots: [for (final (i, s) in f.shots.indexed) s.copy(seconds: seconds, move: moves[i % moves.length])],
  );
}

const styles = <Style>[
  Style('Slow Sunday', 'Long shots that melt into each other', Join.fade, Lens.golden, 'last_ferry', 3.5, [
    Move.closer,
    Move.left,
    Move.away,
    Move.right,
  ]),
  Style('Street cut', 'Short, hard, on to the next', Join.cut, Lens.none, 'paper_tiger', 1.2, [
    Move.closer,
    Move.away,
    Move.right,
    Move.closer,
    Move.left,
  ]),
  Style('Press run', 'Printed dots all the way', Join.dots, Lens.halftone, 'night_print', 2.0, [
    Move.closer,
    Move.up,
    Move.away,
  ]),
  Style(
    'Night drive',
    'Neon, and the picture never stands still',
    Join.push,
    Lens.neon,
    'static_bloom',
    2.0,
    [Move.left, Move.right],
  ),
  Style('Case file', 'Black and white, as if somebody watched', Join.cut, Lens.noir, 'fog_signal', 2.5, [
    Move.still,
    Move.closer,
  ]),
];

/// The pictures of [f] at [t], without the filter.
void paintPictures(Canvas c, Size s, Film f, double t, ui.Image? Function(String photo) picture) {
  c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF000000));
  if (f.shots.isEmpty || t >= f.picturesTime) return;
  for (final n in f.on(t)) {
    final k = Curves.easeInOut.transform(n.inside);
    c.save();
    double alpha = 1;
    if (n.inside < 1) {
      switch (f.join) {
        case Join.cut:
          break;
        case Join.fade:
          alpha = k;
        case Join.push:
          c.translate(s.width * (1 - k), 0);
        case Join.dots:
          c.clipPath(_dots(s, n.inside));
      }
    } else if (f.join == Join.push && t < f.picturesTime) {
      // The one before leaves on the other side.
      final next = f.on(t).last;
      if (next.shot != n.shot) c.translate(-s.width * Curves.easeInOut.transform(next.inside), 0);
    }
    final shot = f.shots[n.shot], p = picture(shot.photo);
    c.clipRect(Offset.zero & s);
    if (p == null) {
      c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF1C1713));
    } else {
      _picture(c, s, p, shot.move, n.done, alpha);
    }
    c.restore();
  }
}

Path _dots(Size s, double k) {
  final step = s.shortestSide / 9, p = Path();
  final columns = (s.width / step).ceil() + 1, rows = (s.height / step).ceil() + 1;
  for (var y = 0; y <= rows; y++) {
    for (var x = 0; x <= columns; x++) {
      // They grow from the top left to the bottom right.
      final late = (x / columns + y / rows) / 2, grow = ((k * 1.6 - late * .6)).clamp(0.0, 1.0);
      if (grow <= 0) continue;
      p.addOval(
        Rect.fromCircle(center: Offset((x + (y.isOdd ? .5 : 0)) * step, y * step), radius: grow * step * .82),
      );
    }
  }
  return p;
}

void _picture(Canvas c, Size s, ui.Image p, Move move, double done, double alpha) {
  final cover = math.max(s.width / p.width, s.height / p.height);
  final zoom = switch (move) {
    Move.still => 1.0,
    Move.closer => 1 + .16 * done,
    Move.away => 1.16 - .16 * done,
    _ => 1.14,
  };
  final w = p.width * cover * zoom, h = p.height * cover * zoom;
  final along = done * 2 - 1, slackX = (w - s.width) / 2, slackY = (h - s.height) / 2;
  final reach = math.min(slackX, s.width * .16), rise = math.min(slackY, s.height * .12);
  final d = switch (move) {
    Move.left => Offset(along * reach, 0),
    Move.right => Offset(-along * reach, 0),
    Move.up => Offset(0, along * rise),
    _ => Offset.zero,
  };
  c.drawImageRect(
    p,
    Offset.zero & Size(p.width.toDouble(), p.height.toDouble()),
    Rect.fromCenter(center: s.center(d), width: w, height: h),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, alpha),
  );
}

const _red = Color(0xFFD8322A), _paper = Color(0xFFFFFBF2);

TextStyle _type(double size, Color color) => TextStyle(
  fontFamily: 'Archivo',
  fontVariations: const [FontVariation('wdth', 72), FontVariation('wght', 820)],
  fontSize: size,
  height: 1,
  color: color,
);

TextPainter _lay(String text, double size, Color color, double width, [TextAlign align = TextAlign.left]) =>
    TextPainter(
      text: TextSpan(text: text, style: _type(size, color)),
      textAlign: align,
      maxLines: 4,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);

/// Title, captions and the end card, over the filter so they stay clear.
void paintWords(Canvas c, Size s, Film f, double t) {
  final u = s.shortestSide, edge = u * .07;
  if (t >= f.picturesTime && f.credit.isNotEmpty) {
    final k = Curves.easeOut.transform(((t - f.picturesTime) / .5).clamp(0, 1));
    final a = _lay(
      'Directed by',
      u * .055,
      _paper.withValues(alpha: k * .7),
      s.width - 2 * edge,
      TextAlign.center,
    );
    final b = _lay(f.credit, u * .13, _paper.withValues(alpha: k), s.width - 2 * edge, TextAlign.center);
    final y = (s.height - a.height - b.height - u * .02) / 2;
    a.paint(c, Offset((s.width - a.width) / 2, y));
    b.paint(c, Offset((s.width - b.width) / 2, y + a.height + u * .02));
    return;
  }
  if (f.shots.isEmpty) return;
  // The title runs over the first shot, two and a half seconds at most.
  final long = math.min(2.5, f.shots.first.seconds);
  if (f.title.isNotEmpty && t < long) {
    final into = Curves.easeOutCubic.transform((t / .4).clamp(0, 1));
    final out = Curves.easeInCubic.transform(((t - long + .35) / .35).clamp(0, 1));
    final p = _lay(f.title, u * .17, _paper, s.width - 2 * edge - u * .1);
    final box = Rect.fromLTWH(
      0,
      s.height * .5 - p.height / 2 - u * .05,
      p.width + edge + u * .1,
      p.height + u * .1,
    );
    c
      ..save()
      ..translate(-box.width * (1 - into) - box.width * out, 0)
      ..drawRect(box, Paint()..color = _red);
    p.paint(c, Offset(edge, box.top + u * .05));
    c.restore();
    return;
  }
  for (final n in f.on(t)) {
    final words = f.shots[n.shot].words;
    if (words.isEmpty || n.inside < .5) continue;
    final sec = n.done * f.shots[n.shot].seconds, k = Curves.easeOut.transform((sec / .5).clamp(0, 1));
    final p = _lay(words, u * .085, _paper, s.width - 2 * edge - u * .06);
    final box = Rect.fromLTWH(
      edge,
      s.height - edge * 1.6 - p.height - u * .05,
      p.width + u * .06,
      p.height + u * .05,
    );
    c
      ..save()
      ..clipRect(Rect.fromLTWH(box.left, box.top, box.width * k, box.height))
      ..drawRect(box, Paint()..color = const Color(0xFF1C1713));
    p.paint(c, box.topLeft + Offset(u * .03, u * .025));
    c.restore();
  }
}

class PicturesPainter extends CustomPainter {
  PicturesPainter(this.f, this.t, this.picture);
  final Film f;
  final double t;
  final ui.Image? Function(String) picture;

  @override
  void paint(Canvas c, Size s) => paintPictures(c, s, f, t, picture);
  @override
  bool shouldRepaint(PicturesPainter o) => true;
}

class WordsPainter extends CustomPainter {
  WordsPainter(this.f, this.t);
  final Film f;
  final double t;

  @override
  void paint(Canvas c, Size s) => paintWords(c, s, f, t);
  @override
  bool shouldRepaint(WordsPainter o) => o.t != t || o.f != f;
}
