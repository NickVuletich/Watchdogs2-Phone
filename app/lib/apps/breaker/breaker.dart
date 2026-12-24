import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/model/modifiers.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'puzzle.dart';

const levels = 24;

class BreakerApp extends ConsumerStatefulWidget {
  const BreakerApp({super.key});
  @override
  ConsumerState<BreakerApp> createState() => _BreakerAppState();
}

class _BreakerAppState extends ConsumerState<BreakerApp> {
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
      title: 'Breaker',
      color: Hue.rose,
      sim: true,
      actions: [
        Tag('$stars/${levels * 3} STARS', color: Hue.brass),
        const SizedBox(width: 6),
      ],
      child: ListView(
        padding: Gap.page,
        children: [
          Text(
            'Tap a tile to turn it. Get current to every lamp before the breaker trips.',
            style: Type.body(16),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: levels,
            itemBuilder: (_, i) {
              final n = i + 1, s = w.breakerStars[n] ?? 0, open = n <= reached;
              return Semantics(
                container: true,
                button: true,
                enabled: open,
                label: 'Circuit $n, ${open ? '$s stars' : 'locked'}',
                child: GestureDetector(
                  onTap: open
                      ? () {
                          ref.tick();
                          setState(() => _level = n);
                        }
                      : () => say(context, 'Finish circuit ${n - 1} first'),
                  child: ExcludeSemantics(
                    child: Container(
                      color: !open
                          ? Hue.ink2
                          : s > 0
                          ? Hue.rose
                          : Hue.paper,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (open)
                            Text('$n', style: Type.display(28, Hue.ink))
                          else
                            const Icon(Icons.lock_sharp, color: Hue.line),
                          if (open) _Stars(s, size: 15, off: Hue.ink.withValues(alpha: .25), on: Hue.ink),
                          if (n % 5 == 0 && s == 0)
                            Text('+1 key', style: Type.state(11, open ? Hue.ink : Hue.mute)),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars(this.n, {this.size = 20, this.on = Hue.brass, this.off = Hue.line});
  final int n;
  final double size;
  final Color on, off;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [for (var i = 0; i < 3; i++) Icon(Icons.star_sharp, size: size, color: i < n ? on : off)],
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
      color: Hue.rose,
      sim: true,
      compact: true,
      actions: [IconTap(Icons.close_sharp, 'Leave the circuit', onTap: widget.onLeave)],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedBuilder(
              animation: _clock,
              builder: (_, _) {
                final left = 1 - _clock.value;
                return Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          '${(left * _total).ceil()} s',
                          style: Type.display(28, left < .2 ? Hue.alert : Hue.paper),
                        ),
                        const Spacer(),
                        Text(
                          '${on.length}/${_p.tiles.length} live, $_moves turns',
                          style: Type.state(13, Hue.mute),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 10,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: left,
                          child: ColoredBox(
                            color: left < .2 ? Hue.alert : Hue.rose,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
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
                                      const Misprint('Circuit closed', size: 32, a: Hue.rose),
                                      const SizedBox(height: 12),
                                      _Stars(_stars, size: 44),
                                      const SizedBox(height: 10),
                                      Text(_reward.label, style: Type.state(13, Hue.brass)),
                                      const SizedBox(height: 20),
                                      InkButton(
                                        widget.onNext == null ? 'All circuits' : 'Next circuit',
                                        color: Hue.rose,
                                        onTap: widget.onNext ?? widget.onLeave,
                                      ),
                                    ]
                                  : [
                                      const Misprint('Breaker tripped', size: 32, a: Hue.alert),
                                      const SizedBox(height: 8),
                                      Text('Same circuit, same solution.', style: Type.body(15, Hue.mute)),
                                      const SizedBox(height: 20),
                                      InkButton(
                                        'Try again',
                                        color: Hue.rose,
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
              color: Hue.rose,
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
    child: ColoredBox(
      color: Hue.ink2,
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
    final m = s.center(Offset.zero), w = s.width * .2;
    final col = live ? (won ? Hue.brass : Hue.rose) : Hue.line;
    final p = Paint()
      ..color = col
      ..strokeWidth = w;
    if (t & up != 0) c.drawLine(m, Offset(m.dx, -2), p);
    if (t & right != 0) c.drawLine(m, Offset(s.width + 2, m.dy), p);
    if (t & down != 0) c.drawLine(m, Offset(m.dx, s.height + 2), p);
    if (t & left != 0) c.drawLine(m, Offset(-2, m.dy), p);
    if (source) {
      c.drawRect(Rect.fromCircle(center: m, radius: w * 1.5), Paint()..color = Hue.paper);
      c.drawCircle(m, w * .7, Paint()..color = Hue.ink);
    } else if (const {up, right, down, left}.contains(t)) {
      c.drawCircle(m, w * 1.45, Paint()..color = live ? Hue.brass : Hue.line);
      c.drawCircle(m, w * .8, Paint()..color = live ? Hue.paper : Hue.ink2);
    } else {
      c.drawRect(Rect.fromCircle(center: m, radius: w / 2), Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(_TilePainter o) => o.live != live || o.t != t || o.won != won;
}
