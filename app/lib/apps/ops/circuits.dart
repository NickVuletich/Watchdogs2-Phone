import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/model/modifiers.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../core/model/puzzle.dart';

const levels = 24;
const _amp = Color(0xFFFFC02B), _spark = Color(0xFFFFF0B8);

class CircuitsPage extends ConsumerStatefulWidget {
  const CircuitsPage({super.key});
  @override
  ConsumerState<CircuitsPage> createState() => _CircuitsPageState();
}

class _CircuitsPageState extends ConsumerState<CircuitsPage> {
  int? _level;

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider);
    final l = _level;
    if (l != null) {
      return _Play(
        l,
        key: ValueKey(l),
        onLeave: () => setState(() => _level = null),
        onNext: l < levels ? () => setState(() => _level = l + 1) : null,
      );
    }
    final reached = w.breakerStars.keys.fold(0, math.max) + 1;
    final stars = w.breakerStars.values.fold(0, (a, b) => a + b);
    return AppPage(
      title: 'Circuits',
      compact: true,
      sim: true,
      actions: [
        const Icon(Icons.star_sharp, size: 20, color: _amp),
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 12),
          child: Semantics(
            label: '$stars of ${levels * 3} stars',
            excludeSemantics: true,
            child: Text('$stars', style: Look.of(context).title(24)),
          ),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(
            'Tap a tile to turn it. Get current to every lamp before the time runs out.',
            style: Look.of(context).body(16),
          ),
          const SizedBox(height: 20),
          // One long wire that runs left, then right, past every circuit.
          LayoutBuilder(
            builder: (_, box) {
              const cols = 4, high = 110.0;
              final cell = box.maxWidth / cols, rows = (levels / cols).ceil();
              Offset at(int i) {
                final row = i ~/ cols, col = i % cols;
                return Offset(((row.isEven ? col : cols - 1 - col) + .5) * cell, row * high + 40);
              }

              return SizedBox(
                height: rows * high,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _WirePainter(
                          [for (var i = 0; i < levels; i++) at(i)],
                          reached - 1,
                          Look.of(context).raised,
                        ),
                      ),
                    ),
                    for (var i = 0; i < levels; i++)
                      Positioned.fromRect(
                        rect: Rect.fromLTWH(at(i).dx - 38, at(i).dy - 32, 76, 90),
                        child: _Chip(
                          i + 1,
                          stars: w.breakerStars[i + 1] ?? 0,
                          open: i < reached,
                          next: i == reached - 1,
                          onTap: i < reached
                              ? () {
                                  ref.tick();
                                  setState(() => _level = i + 1);
                                }
                              : () => say(context, 'Finish circuit $i first'),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WirePainter extends CustomPainter {
  _WirePainter(this.at, this.live, this.off);
  final List<Offset> at;
  final int live;
  final Color off;

  @override
  void paint(Canvas c, Size s) {
    Path upTo(int n) {
      final p = Path()..moveTo(at.first.dx, at.first.dy);
      for (var i = 1; i <= math.min(n, at.length - 1); i++) {
        final a = at[i - 1], b = at[i];
        if (a.dy != b.dy) {
          // Around the outside, down to the next row.
          final out = a.dx > s.width / 2 ? math.min(s.width, a.dx + 44) : math.max(0.0, a.dx - 44);
          p.cubicTo(out, a.dy, out, b.dy, b.dx, b.dy);
        } else {
          p.lineTo(b.dx, b.dy);
        }
      }
      return p;
    }

    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    c.drawPath(upTo(at.length), p..color = off);
    if (live > 0) c.drawPath(upTo(live), p..color = _amp);
  }

  @override
  bool shouldRepaint(_WirePainter o) => true;
}

class _Chip extends StatelessWidget {
  const _Chip(this.n, {required this.stars, required this.open, required this.next, required this.onTap});
  final int n, stars;
  final bool open, next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), won = stars > 0;
    return Semantics(
      container: true,
      button: true,
      enabled: open,
      label: 'Circuit $n, ${open ? '$stars stars' : 'locked'}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 0,
                child: Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: won ? _amp : (open ? l.text : l.surface),
                    border: Border.all(color: l.ground, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
                    boxShadow: next && open
                        ? [BoxShadow(color: _amp.withValues(alpha: .6), blurRadius: 18, spreadRadius: 2)]
                        : null,
                  ),
                  child: CustomPaint(painter: _MiniPainter(n, won, open ? Hue.ink : l.mute)),
                ),
              ),
              Positioned(
                bottom: 0,
                height: 24,
                child: ColoredBox(
                  color: l.ground,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$n',
                        textScaler: TextScaler.noScaling,
                        style: l.title(18, open ? l.text : l.mute),
                      ),
                      if (won) ...[
                        const SizedBox(width: 5),
                        _Stars(stars, size: 13, off: l.line),
                      ] else if (n % 5 == 0) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.key_sharp, size: 13, color: _amp),
                        Text('+1', textScaler: TextScaler.noScaling, style: l.strong(12, _amp)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The board itself, small: as it waits for you, or as you solved it.
class _MiniPainter extends CustomPainter {
  _MiniPainter(this.n, this.won, this.color);
  final int n;
  final bool won;
  final Color color;
  static final _boards = <int, Puzzle>{};

  @override
  void paint(Canvas c, Size s) {
    final p = _boards[n] ??= Puzzle(n), cell = s.width / p.size;
    final line = Paint()
      ..color = color
      ..strokeWidth = cell * .3
      ..strokeCap = StrokeCap.round;
    final tiles = won ? p.solution : p.tiles;
    for (var i = 0; i < tiles.length; i++) {
      final at = Offset((i % p.size + .5) * cell, (i ~/ p.size + .5) * cell);
      for (final (side, to) in const [
        (up, Offset(0, -.5)),
        (right, Offset(.5, 0)),
        (down, Offset(0, .5)),
        (left, Offset(-.5, 0)),
      ]) {
        if (tiles[i] & side != 0) c.drawLine(at, at + to * cell, line);
      }
    }
  }

  @override
  bool shouldRepaint(_MiniPainter o) => o.won != won || o.color != color;
}

class _Stars extends StatelessWidget {
  const _Stars(this.n, {this.size = 20, this.off = Hue.line});
  final int n;
  final double size;
  final Color off;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [for (var i = 0; i < 3; i++) Icon(Icons.star_sharp, size: size, color: i < n ? _amp : off)],
  );
}

class _Play extends ConsumerStatefulWidget {
  const _Play(this.level, {super.key, required this.onLeave, required this.onNext});
  final int level;
  final VoidCallback onLeave;
  final VoidCallback? onNext;
  @override
  ConsumerState<_Play> createState() => _PlayState();
}

class _PlayState extends ConsumerState<_Play> with SingleTickerProviderStateMixin {
  late Puzzle _p = Puzzle(widget.level);
  late final int _total;
  late final AnimationController _clock;
  final _turns = <int, int>{}; // quarter turns drawn so far
  int _hints = 0, _left = 0, _moves = 0;
  bool _done = false;
  int _stars = 0;
  Reward _reward = const Reward();

  @override
  void initState() {
    super.initState();
    final m = ref.read(worldProvider).mods;
    _left = m[Mod.breakerHints].round();
    _total = _p.seconds + m[Mod.breakerTime].round();
    // The countdown is play, not decoration, so it runs even with motion off.
    _clock =
        AnimationController(
            vsync: this,
            duration: Duration(seconds: _total),
            animationBehavior: AnimationBehavior.preserve,
          )
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed && !_done && mounted) {
              ref.slam();
              setState(() {});
            }
          })
          ..forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  bool get _over => _clock.isCompleted && !_done;

  void _check() {
    if (!_p.solved) return;
    _clock.stop();
    _done = true;
    _stars = starsFor(1 - _clock.value, _hints);
    final first = !ref.read(worldProvider).breakerStars.containsKey(widget.level), l = widget.level;
    _reward = first
        ? Reward(signal: 30 + l * 5, scrip: 40 + l * 12, keys: l % 5 == 0 ? 1 : 0)
        : const Reward(signal: 5, scrip: 10);
    ref.slam();
    unawaited(
      ref
          .read(worldProvider.notifier)
          .perform(Draft(Ev.breakerSolved, {'level': l, 'stars': _stars, 'reward': _reward.toJson()})),
    );
  }

  void _tap(int i) {
    if (_done || _over) return;
    ref.tick();
    setState(() {
      _p.turn(i);
      _turns[i] = (_turns[i] ?? 0) + 1;
      _moves++;
      _check();
    });
  }

  void _hint() {
    if (_left <= 0 || _done || _over) return;
    ref.thud();
    setState(() {
      _left--;
      _hints++;
      final before = [..._p.tiles], at = _p.hint();
      if (at != null) {
        for (var t = before[at]; t != _p.tiles[at]; t = turned(t)) {
          _turns[at] = (_turns[at] ?? 0) + 1;
        }
      }
      _check();
    });
  }

  @override
  Widget build(BuildContext context) {
    final on = _p.powered;
    return AppPage(
      title: 'Circuit ${widget.level}',
      sim: true,
      compact: true,
      actions: [IconTap(Icons.close_sharp, 'Leave the circuit', onTap: widget.onLeave)],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AnimatedBuilder(
              animation: _clock,
              builder: (_, _) {
                final left = 1 - _clock.value, l = Look.of(context), hurry = left < .2;
                return Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${(left * _total).ceil()}', style: l.title(64, hurry ? Hue.alert : l.text)),
                        Padding(
                          padding: const EdgeInsets.only(left: 6, bottom: 9),
                          child: Text('seconds', style: l.small(14)),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('${on.length} of ${_p.tiles.length} live', style: l.strong(14, _amp)),
                              Text(_moves == 1 ? '1 turn' : '$_moves turns', style: l.small(13.5)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // A fuse that burns down.
                    CustomPaint(
                      size: const Size(double.infinity, 14),
                      painter: _FusePainter(left, hurry ? Hue.alert : _amp, l.raised),
                    ),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    children: [
                      GridView.count(
                        crossAxisCount: _p.size,
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          for (var i = 0; i < _p.tiles.length; i++)
                            Semantics(
                              container: true,
                              button: true,
                              label:
                                  'Tile ${i ~/ _p.size + 1}, ${i % _p.size + 1}${on.contains(i) ? ', live' : ''}',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _tap(i),
                                child: _Tile(_p, i, live: on.contains(i), turns: _turns[i] ?? 0, won: _done),
                              ),
                            ),
                        ],
                      ),
                      if (_done || _over)
                        Positioned.fill(
                          child: ColoredBox(
                            // A closed circuit keeps glowing behind the result.
                            color: Hue.ink.withValues(alpha: _done ? .78 : .86),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: _done
                                  ? [
                                      const PageTitle('Circuit closed', size: 46),
                                      const SizedBox(height: 12),
                                      _Stars(_stars, size: 44),
                                      const SizedBox(height: 10),
                                      Text(
                                        _reward.label.replaceAll(' · ', ', '),
                                        style: Look.of(context).strong(15, _amp),
                                      ),
                                      const SizedBox(height: 20),
                                      InkButton(
                                        widget.onNext == null ? 'All circuits' : 'Next circuit',
                                        color: _amp,
                                        onTap: widget.onNext ?? widget.onLeave,
                                      ),
                                    ]
                                  : [
                                      const PageTitle('Out of time', size: 46),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Same circuit, same solution.',
                                        style: Look.of(context).body(15, Look.of(context).mute),
                                      ),
                                      const SizedBox(height: 20),
                                      InkButton(
                                        'Try again',
                                        color: _amp,
                                        onTap: () => setState(() {
                                          _p = Puzzle(widget.level);
                                          _turns.clear();
                                          _hints = _moves = 0;
                                          _left = ref.read(worldProvider).mods[Mod.breakerHints].round();
                                          _clock.forward(from: 0);
                                        }),
                                      ),
                                    ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: InkButton(
              _left > 0 ? 'Hint ($_left)' : 'Hints come from the Bench branch',
              icon: Icons.tips_and_updates_sharp,
              quiet: true,
              wide: true,
              onTap: _left > 0 && !_done && !_over ? _hint : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.p, this.i, {required this.live, required this.turns, required this.won});
  final Puzzle p;
  final int i, turns;
  final bool live, won;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(1.5),
    child: DecoratedBox(
      decoration: BoxDecoration(color: Look.of(context).surface, borderRadius: BorderRadius.circular(5)),
      child: AnimatedRotation(
        turns: turns / 4,
        duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 130),
        // The painter draws the tile as it was at the start; rotation does the rest.
        child: CustomPaint(painter: _TilePainter(_original, i == p.source, live, won)),
      ),
    ),
  );

  int get _original {
    var t = p.tiles[i];
    for (var k = 0; k < (4 - turns % 4) % 4; k++) {
      t = turned(t);
    }
    return t;
  }
}

class _TilePainter extends CustomPainter {
  _TilePainter(this.t, this.source, this.live, this.won);
  final int t;
  final bool source, live, won;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), w = s.width * .17;
    final wire = Path();
    for (final (bit, to) in [
      (up, Offset(m.dx, -2)),
      (right, Offset(s.width + 2, m.dy)),
      (down, Offset(m.dx, s.height + 2)),
      (left, Offset(-2, m.dy)),
    ]) {
      if (t & bit != 0) {
        wire
          ..moveTo(m.dx, m.dy)
          ..lineTo(to.dx, to.dy);
      }
    }
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    if (live) {
      c.drawPath(
        wire,
        p
          ..color = _amp.withValues(alpha: won ? .5 : .28)
          ..strokeWidth = w * 2.3
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .7),
      );
      p.maskFilter = null;
    }
    c.drawPath(
      wire,
      p
        ..color = live ? _amp : const Color(0xFF55555E)
        ..strokeWidth = w,
    );
    if (live) {
      c.drawPath(
        wire,
        p
          ..color = _spark
          ..strokeWidth = w * .3,
      );
    }
    final fill = Paint();
    if (source) {
      final box = RRect.fromRectAndRadius(
        Rect.fromCircle(center: m, radius: w * 1.7),
        Radius.circular(w * .5),
      );
      c.drawRRect(box, fill..color = Hue.paper);
      final z = w * 1.15;
      c.drawPath(
        Path()
          ..moveTo(m.dx + z * .25, m.dy - z)
          ..lineTo(m.dx - z * .65, m.dy + z * .15)
          ..lineTo(m.dx, m.dy + z * .15)
          ..lineTo(m.dx - z * .25, m.dy + z)
          ..lineTo(m.dx + z * .65, m.dy - z * .15)
          ..lineTo(m.dx, m.dy - z * .15)
          ..close(),
        fill..color = Hue.ink,
      );
    } else if (const {up, right, down, left}.contains(t)) {
      if (live) {
        c.drawCircle(
          m,
          w * 2.5,
          Paint()
            ..color = _amp.withValues(alpha: .45)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, w),
        );
      }
      c
        ..drawCircle(m, w * 1.55, fill..color = live ? _amp : const Color(0xFF55555E))
        ..drawCircle(m, w * 1.05, fill..color = live ? _spark : const Color(0xFF26262A));
    } else {
      c.drawCircle(m, w * .5, fill..color = live ? _amp : const Color(0xFF55555E));
    }
  }

  @override
  bool shouldRepaint(_TilePainter o) => o.live != live || o.t != t || o.won != won;
}

class _FusePainter extends CustomPainter {
  _FusePainter(this.v, this.color, this.off);
  final double v;
  final Color color, off;

  @override
  void paint(Canvas c, Size s) {
    final y = s.height / 2, x = 7 + (s.width - 14) * v;
    final p = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    c
      ..drawLine(Offset(3, y), Offset(s.width - 3, y), p..color = off)
      ..drawLine(Offset(3, y), Offset(x, y), p..color = color)
      ..drawCircle(Offset(x, y), 7, Paint()..color = _spark);
  }

  @override
  bool shouldRepaint(_FusePainter o) => o.v != v;
}
